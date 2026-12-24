# AI Log — Chat Asisten Kampus

Dokumen ini mencatat prompt, output awal, verifikasi, dan keputusan
terima/tolak untuk fitur chat AI di `campus_notify`.

## 1. Prompt 5 slot

```
Peran: senior Flutter developer
Konteks: campus_notify (feature-first Clean Architecture,
  presentation -> domain <- data), flutter_riverpod ^3.3.2,
  go_router ^17.5.0, Dio + MockCampusApi, flutter_secure_storage ^11.2.0.
  API key tidak boleh masuk kode/URL/log.
Tugas: tambah fitur chat asisten kampus dengan streaming response,
  indikator loading, empty state, dan fallback error.
Batas: jangan ubah arsitektur; jangan tambah package baru; maksimal
  500 karakter per pertanyaan; riwayat maksimal 6 pesan; jangan kirim
  data pribadi ke AI.
Output: kode + system prompt + 3 test case + cara uji manual.
```

System prompt yang dipakai:

```
Kamu asisten kampus Campus Notify. Jawab dalam Bahasa Indonesia dengan
maksimal 3 kalimat. Jangan meminta NIM, password, token, atau data pribadi
pengguna. Untuk keputusan resmi (nilai, UKT, sanksi), arahkan pengguna ke
bagian akademik atau keuangan kampus.
```

Contoh user prompt: `Kapan jadwal ujian semester ganjil?`

Konteks yang ditempel (bukan seluruh repo): kontrak repository, entity
`ChatMessage`, `Failure`, dan versi package dari `pubspec.yaml`. Tidak ada
token/API key yang ditempel.

## 2. Output awal AI (ringkas)

Output pertama mengikuti contoh codelab:

```dart
final _storage = const FlutterSecureStorage();
final _apiUrl =
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-pro:generateContent';

Future<String> ask(String question) async {
  final apiKey = await _storage.read(key: 'ai_api_key');
  final response = await http.post(
    Uri.parse('$_apiUrl?key=$apiKey'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': question}
          ]
        }
      ]
    }),
  );
  final data = jsonDecode(response.body);
  return data['candidates'][0]['content']['parts'][0]['text'];
}
```

Usulan lain di output awal:

- menambah `http: ^1.2.0`, `riverpod: ^2.5.0`, `flutter_secure_storage: ^9.0.0`;
- menaruh seluruh logika AI di `lib/ai/ai_service.dart` tanpa kontrak domain;
- mengirim seluruh riwayat percakapan;
- retry otomatis saat gagal;
- menampilkan jawaban dengan `flutter_markdown`.

## 3. Verifikasi 6 langkah

| Langkah | Yang dilakukan | Hasil |
| --- | --- | --- |
| 1. Baca tiap baris | Cek alur key, request, parsing, error | Tandai key di URL, `candidates[0]` tanpa cek, tidak ada streaming |
| 2. Cek import | `grep` import package di `domain/` | 0 baris — domain bebas Flutter/Dio/secure storage |
| 3. Cek API | Cocokkan dengan `pubspec.yaml` dan kode nyata | Project sudah punya Dio 5.11, Riverpod 3.3.2, secure storage 11.2.0; `http` dan `riverpod ^2.5` tidak dipakai |
| 4. `flutter analyze` | Jalankan analisis | Bersih setelah perbaikan import/format |
| 5. Test | 4 test domain + 7 widget + 3 endpoint tiruan | Semua hijau — kecuali satu kegagalan nyata pada dialog key (lihat bawah) |
| 6. Uji manual | Emulator Android API 35 | Empty state, simpan key, tanya jadwal, fallback tanpa key — lihat README |

## 4. Temuan AI yang terbukti benar

### a. API key di query string

Output awal menaruh key di `?key=$apiKey`. URL tercatat di proxy, riwayat
request, dan log; key bisa ikut bocor tanpa perlu membuka body. Bukti di kode
final: tidak ada `?key=` sama sekali, dan key hanya dikirim lewat header:

```
grep -rnE "\?key=|AIza[0-9A-Za-z_-]{20,}" lib test
→ 0 baris

grep -rn "X-Api-Key" lib
→ lib/features/assistant/data/repositories/assistant_repository_impl.dart
```

Perbaikan: key dibaca dari secure storage lalu dikirim sebagai header
`X-Api-Key`; tidak pernah masuk URL atau log.

### b. Parsing `candidates[0]` bisa melempar exception

Output awal langsung mengindeks `data['candidates'][0]['content']['parts'][0]`.
Bila response error/berubah bentuk, aplikasi crash dengan `NoSuchMethodError`
atau `RangeError`, bukan pesan yang ramah. Perbaikan: response divalidasi
(`answer is! String || answer.trim().isEmpty`) lalu dipetakan menjadi
`UnknownFailure`; error Dio dipetakan lewat `mapToFailure`.

### c. Test menemukan bug lifecycle dialog

Widget test dialog API key gagal dengan:

```
A TextEditingController was used after being disposed.
```

Penyebabnya controller dibuat di fungsi `showAiKeyDialog` lalu di-dispose
segera setelah `showDialog` selesai, padahal animasi keluar masih merender
`TextField`. Perbaikan: dialog dijadikan `StatefulWidget` yang memiliki
controller dan men-dispose saat widget benar-benar dilepas. Test yang sama
kembali hijau — ini temuan yang dibuktikan oleh test, bukan asumsi.

## 5. Tabel usulan vs keputusan final

| # | Usulan AI | Keputusan | Alasan teknis |
| --- | --- | --- | --- |
| 1 | `http: ^1.2.0` untuk memanggil API | **Ditolak** | Project sudah memakai Dio 5.11 + `MockCampusApi`; menambah client kedua menambah dependensi, timeout, dan jalur error baru tanpa manfaat |
| 2 | `riverpod: ^2.5.0` | **Ditolak** | Project memakai `flutter_riverpod ^3.3.2` dengan `Notifier`/`AsyncNotifier`; menurunkan versi akan merusak kode Minggu 7–9 |
| 3 | API key di query string | **Ditolak, diperbaiki** | Key bocor lewat URL/log; diganti header + secure storage |
| 4 | Seluruh logika AI di satu service | **Ditolak + refactor** | Melanggar dependency rule; dipisah entity/domain contract/use case/data/UI |
| 5 | `FlutterSecureStorage` dipakai langsung di service/UI | **Ditolak** | Key hanya boleh disentuh `AiKeyStore` di lapisan data; presentation nol referensi key |
| 6 | Kirim seluruh riwayat percakapan | **Ditolak** | Biaya dan risiko privasi naik; dibatasi 6 pesan terakhir di use case |
| 7 | Retry otomatis saat gagal | **Ditolak** | Bisa menggandakan biaya saat rate limit; retry hanya lewat aksi pengguna (**Coba lagi**) |
| 8 | Tampilkan jawaban dengan `flutter_markdown` | **Ditolak** | Output AI tidak tepercaya; `Text` biasa lebih aman dan tidak menambah dependensi |
| 9 | Streaming response | **Diterima + refactor** | Repository memancarkan `delta`; UI menambahkan per kata. Mode demo memecah jawaban, produksi dapat memakai SSE |
| 10 | Indikator loading & fallback | **Diterima** | Diterjemahkan ke `AssistantChatState.sending` dan banner `Failure` + tombol retry/atur key |
| 11 | Endpoint `/ai/chat` di server tiruan | **Diterima** | Membuat demo dan test deterministik tanpa kuota/biaya; production tinggal mengganti `aiDioProvider` |
| 12 | (tidak disebut AI) | **Tambahan: `ValidationFailure`** | Input kosong/terlalu panjang adalah kegagalan aturan domain, bukan error jaringan |
| 13 | (tidak disebut AI) | **Tambahan: Dio AI terpisah** | Interceptor sesi kampus tidak boleh mencoba refresh token untuk 401 dari API AI |

## 6. AI Prompt Challenge — review sebagai senior dev

```
Review fitur chat AI Flutter ini sebagai senior dev.
Konteks: feature-first (presentation->domain<-data), Riverpod 3, Dio,
flutter_secure_storage. Fokus: kebenaran, keamanan, arsitektur, test.
Abaikan style. Beri 3 temuan + level blocker/saran + alasan.
```

| # | Temuan | Level | Keputusan | Bukti / alasan |
| --- | --- | --- | --- | --- |
| 1 | Dio AI memakai interceptor sesi kampus; 401 AI akan memicu refresh token kampus | **Blocker** | **Diterima, diperbaiki** | `aiDioProvider` dibuat tanpa interceptor; `grep -n "buildApiClient" lib/di/providers.dart` hanya muncul untuk `dioProvider` |
| 2 | API key disimpan di `SharedPreferences` agar lebih sederhana | **Saran** | **Ditolak** | `SharedPreferences` tidak terenkripsi; codelab dan risiko proyek mewajibkan secure storage. Key tetap di `AiKeyStore` |
| 3 | Tampilkan pesan mentah dari API agar mudah debug | **Saran** | **Ditolak** | Pesan mentah bisa memuat URL/response; UI hanya menerima `Failure` dengan pesan aman |

## 7. Refactoring Challenge

1. Output awal berupa satu service + satu layar. Dipecah menjadi entity
   `ChatMessage`, kontrak `AssistantRepository`, use case `AskAssistant`,
   implementasi data, key store, notifier, dan widget.
2. Streaming dipindah ke repository (data), akumulasi teks ke notifier, dan
   halaman hanya merender. `grep` menunjukkan halaman/widget tidak menyentuh
   Dio, secure storage, atau `X-Api-Key`.
3. System prompt dan batas 500/6 pesan hidup di domain (`ask_assistant.dart`),
   sehingga bisa diuji tanpa widget dan tanpa jaringan.

Checklist AI Verification:

- [x] 1 temuan AI terbukti benar dan diperbaiki — key di URL, parsing unchecked, lifecycle dialog.
- [x] 1 temuan ditolak dengan alasan teknis — `http`, Riverpod 2, SharedPreferences, markdown, retry otomatis.
- [x] Keputusan tiap file: terima, terima + refactor, tolak + tulis manual.
- [x] Bisa dijelaskan tanpa membuka AI — lihat `docs/refleksi.md`.

## 8. Bukti mesin

```
flutter analyze                             →  No issues found!
dart format --set-exit-if-changed lib test  →  0 changed
flutter test                                →  All tests passed! (56 test)
```

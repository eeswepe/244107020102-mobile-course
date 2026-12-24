# Week 10 — Integrasi Fitur AI

Menambah **chat asisten kampus** ke `campus_notify` (project Minggu 9). Asisten
menjawab pertanyaan tentang jadwal, beasiswa, UKT, dan pengumuman kampus.
Jawaban dikirim bertahap (streaming), API key disimpan di secure storage, dan
kegagalan layanan AI punya fallback yang jelas.

Project ini bukan project baru: auth, refresh token, pengumuman, pencarian,
dan notifikasi dari minggu sebelumnya tetap utuh.

## Tujuan

1. Mengintegrasikan satu fitur AI ke project yang sudah ada.
2. Merancang chat interface dengan streaming response dan indikator loading.
3. Menyimpan API key di `flutter_secure_storage`, bukan di kode sumber.
4. Menerapkan prompt design yang aman (batas panjang, larangan data pribadi).
5. Menyediakan fallback saat API key belum diatur atau layanan AI gagal.
6. Mendokumentasikan prompt, output awal AI, dan keputusan teknis.

## Fitur

| Isi | Detail |
| --- | --- |
| Chat asisten | Route `/asisten`, dibuka dari kartu **Tanya asisten kampus** di beranda |
| Streaming | Repository memancarkan `delta` per kata; bubble asisten bertambah bertahap |
| System prompt | Bahasa Indonesia, maksimal 3 kalimat, tidak meminta data pribadi |
| Batas input | Pertanyaan kosong ditolak; maksimal 500 karakter; riwayat maksimal 6 pesan |
| API key | Disimpan di `FlutterSecureStorage`, dikirim lewat header `X-Api-Key` |
| Error handling | `Failure` ramah pengguna + tombol **Coba lagi** dan **Atur API key** |
| Empty state | Contoh pertanyaan, catatan privasi, dan status API key |
| Menu | Hapus percakapan dan hapus API key dari secure storage |
| Mode demo | Endpoint `/ai/chat` dilayani `MockCampusApi` di dalam proses; key apa pun yang tidak kosong diterima |

## Arsitektur

```
AssistantPage (UI)
      │  membaca state / mengirim input
      ▼
AssistantChatNotifier (state, streaming)
      │  memanggil use case
      ▼
AskAssistant (domain: validasi, system prompt, batas riwayat)
      │
      ▼
AssistantRepository (kontrak domain)
      ▲
      │ implementasi
AssistantRepositoryImpl (data)
      │            │
      ▼            ▼
  Dio (/ai/chat)  AiKeyStore (flutter_secure_storage)
```

Aturan yang dipegang:

- `domain` tidak mengimpor Flutter, Dio, atau secure storage.
- API key hanya dibaca/ditulis di `data/repositories/ai_key_store.dart`.
- Widget tidak memanggil Dio dan tidak menyimpan key.
- Dio untuk AI terpisah dari Dio kampus: 401 AI berarti key salah, bukan sesi
  kampus kedaluwarsa.

## Struktur folder (yang berubah dari Minggu 9)

```
lib/
├── core/failures.dart                       # + ValidationFailure
├── core/routes.dart                         # + AppRoutes.assistant
├── app.dart                                 # + GoRoute '/asisten'
├── di/providers.dart                        # + aiDio, key store, repository, use case
├── features/assistant/
│   ├── domain/
│   │   ├── entities/chat_message.dart       # BARU
│   │   ├── repositories/assistant_repository.dart  # BARU
│   │   └── usecases/ask_assistant.dart      # BARU (system prompt + validasi)
│   ├── data/repositories/
│   │   ├── ai_key_store.dart                # BARU secure storage
│   │   └── assistant_repository_impl.dart   # BARU Dio + streaming demo
│   └── presentation/
│       ├── pages/assistant_page.dart        # BARU chat UI
│       ├── providers/assistant_providers.dart # BARU state + notifier
│       └── widgets/ai_key_dialog.dart       # BARU dialog key
├── features/profile/presentation/pages/home_page.dart # + kartu Asisten AI
└── shared/network/mock_campus_api.dart      # + endpoint POST /ai/chat

test/
├── assistant_use_case_test.dart             # BARU 4 test domain
├── assistant_page_test.dart                 # BARU 7 widget test
└── ai_mock_api_test.dart                    # BARU 3 test endpoint tiruan
```

## Prompt design

| Komponen | Isi |
| --- | --- |
| System prompt | `Kamu asisten kampus Campus Notify. Jawab dalam Bahasa Indonesia dengan maksimal 3 kalimat. Jangan meminta NIM, password, token, atau data pribadi pengguna. Untuk keputusan resmi (nilai, UKT, sanksi), arahkan pengguna ke bagian akademik atau keuangan kampus.` |
| User prompt | Pertanyaan pengguna setelah `trim()`, maksimal 500 karakter |
| Konteks | Maksimal 6 pesan terakhir (tanpa pesan kosong) |
| Batas | Tidak ada NIM/password/token di prompt; data pribadi tidak dikirim ke API |
| Output | Teks jawaban; UI menampilkan bertahap per kata |

## Stack teknologi

Tidak ada dependensi baru. Semua sudah ada sejak Minggu 7–9:

| Lapisan | Pilihan |
| --- | --- |
| State & DI | `flutter_riverpod ^3.3.2` (`AsyncNotifier`, `Notifier`) |
| Routing | `go_router ^17.5.0` |
| HTTP | `dio ^5.11.1` + `MockCampusApi` |
| Secure storage | `flutter_secure_storage ^11.2.0` |
| Test | `flutter_test` |

`http` dari contoh codelab **tidak** ditambahkan karena project sudah memakai
Dio; menambah client kedua hanya menambah permukaan error dan dependensi.

## Cara menjalankan

```bash
flutter pub get
flutter run
```

1. Login (`mahasiswa@polinema.ac.id`, kata sandi minimal 6 karakter).
2. Buka kartu **Tanya asisten kampus** di beranda.
3. Ketuk ikon kunci di AppBar, masukkan key **apa pun yang tidak kosong**
   (mode demo memakai server tiruan, mis. `demo-key-123`), lalu **Simpan**.
4. Pilih contoh pertanyaan atau ketik pertanyaan sendiri.

Pada backend nyata, ganti `dioProvider`/`aiDioProvider` ke endpoint penyedia
LLM, simpan key asli lewat dialog yang sama, dan sesuaikan bentuk response di
`AssistantRepositoryImpl`. Kontrak domain dan UI tidak berubah.

```bash
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
```

## Hasil yang dicapai

```
flutter analyze                             →  No issues found!
dart format --set-exit-if-changed lib test  →  0 changed
flutter test                                →  All tests passed! (56 test)
```

| Berkas test | Isi |
| --- | --- |
| `assistant_use_case_test.dart` | Trim + system prompt; pertanyaan kosong tidak memanggil repository; panjang > 500 ditolak; riwayat dipotong ke 6 pesan |
| `assistant_page_test.dart` | Empty state + saran + privasi; kirim pertanyaan; saran langsung mengirim; hint API key; fallback network; fallback API key; dialog key menyimpan ke repository |
| `ai_mock_api_test.dart` | Endpoint menjawab pertanyaan jadwal; tanpa key → 401; jawaban berbeda per kata kunci |
| 6 berkas Minggu 9 | Tetap hijau (search, announcement page, query reset, format, sesi, use case) |

### Bukti dependency rule

```
# 1. Domain assistant bebas framework/package
grep -rnE "import 'package:(flutter|dio|flutter_secure_storage|go_router)" \
  lib/features/assistant/domain
→ 0 baris

# 2. Halaman & widget tidak menyentuh Dio/secure storage/repository impl
grep -rnE "Dio\(|FlutterSecureStorage|AssistantRepositoryImpl|api_key|X-Api-Key" \
  lib/features/assistant/presentation
→ 0 baris

# 3. API key hanya di key store
grep -rn "ai_api_key" lib
→ 1 baris: lib/features/assistant/data/repositories/ai_key_store.dart

# 4. Tidak ada key yang ditulis di kode/URL
grep -rnE "\?key=|AIza[0-9A-Za-z_-]{20,}" lib test
→ 0 baris
```

### Uji manual di emulator Android

Perangkat: AVD Medium Phone, API 35, `sdk_gphone64_x86_64`, 1080×2400.

| # | Uji | Hasil | Screenshot |
| --- | --- | --- | --- |
| 1 | Beranda | Kartu **Tanya asisten kampus** di bagian Asisten AI | `01-home-with-assistant-card.png` |
| 2 | Buka asisten tanpa API key | Hint "API key AI belum diatur", contoh pertanyaan, catatan privasi | `02-assistant-empty-state.png` |
| 3 | Atur API key | Dialog key, input tersembunyi, tombol Simpan | `03-api-key-dialog.png` |
| 4 | Tanya jadwal | Jawaban streaming selesai; bubble user + asisten | `04-chat-schedule-answer.png` |
| 5 | Hapus API key lalu kirim | Banner `API key AI belum diatur…` + tombol **Coba lagi** / **Atur API key** | `05-api-key-fallback.png` |

## Risiko dan mitigasi

| Risiko | Mitigasi |
| --- | --- |
| API key bocor | Disimpan di `flutter_secure_storage`; dikirim lewat header, bukan query string; tidak dicatat di log; tidak ada key di repo |
| Data pribadi terkirim ke AI | System prompt melarang meminta NIM/password/token; UI mengingatkan pengguna; riwayat dibatasi 6 pesan |
| Biaya melonjak | Batas 500 karakter, riwayat 6 pesan, tidak ada retry otomatis tanpa aksi pengguna, jawaban demo deterministik |
| Rate limit / API down | `Failure` ramah + **Coba lagi**; mode demo tetap jalan tanpa jaringan; production dapat menambah cache lokal |
| Respons tidak relevan | Jawaban jatuh ke arahan "tanyakan jadwal/beasiswa/UKT"; keputusan resmi diarahkan ke kanal kampus |
| Prompt injection / output berbahaya | Output hanya ditampilkan sebagai teks (bukan HTML/eksekusi); batas panjang dan system prompt tetap berlaku |
| Kebocoran data di log | `Failure.message` tidak memuat key/URL/response; tidak ada `print` isi percakapan |

## Sebelum / sesudah (ukuran kode)

| | Minggu 9 | Minggu 10 |
| --- | --- | --- |
| Berkas `lib/` | 46 | 54 |
| Baris `lib/` | 2799 | 3888 |
| Berkas test | 6 | 9 |
| Baris test | 751 | 1067 |
| Test lulus | 42 | 56 |

## Dokumentasi

- [AI Log — prompt, output awal, verifikasi, keputusan](docs/ai-log.md)
- [Refleksi](docs/refleksi.md)

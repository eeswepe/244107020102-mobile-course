import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/features/announcements/domain/entities/announcement.dart';
import 'package:campus_notify/features/announcements/domain/entities/announcement_sort.dart';
import 'package:campus_notify/features/announcements/domain/usecases/search_announcements.dart';

Announcement _item(String id, String title, DateTime publishedAt) =>
    Announcement(
      id: id,
      title: title,
      body: 'isi $title',
      publishedAt: publishedAt,
    );

void main() {
  const search = SearchAnnouncements();

  final data = <Announcement>[
    _item('1', 'Jadwal kuliah berubah', DateTime(2026, 9, 27, 8)),
    _item('2', 'Pendaftaran KRS', DateTime(2026, 8, 25, 9)),
    _item('3', 'JADWAL ujian tengah semester', DateTime(2026, 10, 5, 8)),
    _item('4', 'Beasiswa berprestasi', DateTime(2026, 10, 18, 10)),
  ];

  group('pencarian judul', () {
    test('query kosong mengembalikan semua item', () {
      expect(search(data), hasLength(data.length));
    });

    test('query berisi spasi saja dianggap kosong', () {
      expect(search(data, query: '   '), hasLength(data.length));
    });

    test('huruf besar/kecil diabaikan', () {
      expect(search(data, query: 'jadwal'), hasLength(2));
      expect(search(data, query: 'JADWAL'), hasLength(2));
    });

    test('spasi di tepi query dibuang', () {
      expect(search(data, query: '  beasiswa '), hasLength(1));
    });

    test('query yang tidak cocok mengembalikan daftar kosong', () {
      expect(search(data, query: 'zzz-tak-ada'), isEmpty);
    });

    test('hanya judul yang dicari, isi pengumuman tidak ikut', () {
      // Semua item punya body 'isi <judul>', jadi kata 'isi' hanya ada di body.
      expect(search(data, query: 'isi'), isEmpty);
    });

    test('tidak mengubah daftar sumber', () {
      final source = List<Announcement>.of(data);
      search(source, query: 'jadwal', sort: AnnouncementSort.oldest);
      expect(source, orderedEquals(data));
    });
  });

  group('pengurutan', () {
    List<String> ids(List<Announcement> items) =>
        items.map((item) => item.id).toList();

    test('newest mengurutkan tanggal terbit terbaru lebih dulu', () {
      expect(ids(search(data)), ['4', '3', '1', '2']);
      expect(ids(search(data, sort: AnnouncementSort.newest)), [
        '4',
        '3',
        '1',
        '2',
      ]);
    });

    test('oldest mengurutkan tanggal terbit terlama lebih dulu', () {
      expect(ids(search(data, sort: AnnouncementSort.oldest)), [
        '2',
        '1',
        '3',
        '4',
      ]);
    });

    test('titleAsc mengurutkan judul A-Z tanpa membedakan kapitalisasi', () {
      // 'Jadwal kuliah berubah' (id 1) sebelum 'JADWAL ujian...' (id 3)
      // karena 'k' < 'u'; kapitalisasi tidak mempengaruhi urutan.
      expect(ids(search(data, sort: AnnouncementSort.titleAsc)), [
        '4',
        '1',
        '3',
        '2',
      ]);
    });

    test('tanggal sama dipecah dengan id agar urutan stabil', () {
      final sama = <Announcement>[
        _item('b', 'Sama', DateTime(2026, 9, 27)),
        _item('a', 'Sama', DateTime(2026, 9, 27)),
      ];
      expect(ids(search(sama)), ['a', 'b']);
      expect(ids(search(sama, sort: AnnouncementSort.oldest)), ['a', 'b']);
    });

    test('urutan berlaku juga untuk hasil pencarian', () {
      expect(
        ids(search(data, query: 'jadwal', sort: AnnouncementSort.oldest)),
        ['1', '3'],
      );
    });
  });
}

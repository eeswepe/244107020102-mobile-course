import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/format.dart';
import 'package:campus_notify/core/routes.dart';

void main() {
  group('routeFromMessage', () {
    test('payload kosong kembali ke halaman utama', () {
      expect(routeFromMessage(const {}), AppRoutes.home);
    });

    test('rute tanpa slash di depan tetap dinormalkan', () {
      expect(
        routeFromMessage(const {'route': 'pengumuman/3'}),
        '/pengumuman/3',
      );
    });

    test('rute dengan slash tidak digandakan', () {
      expect(
        routeFromMessage(const {'route': '/pengumuman/3'}),
        '/pengumuman/3',
      );
    });

    test('data payload membawa id pengumuman', () {
      const data = {'route': '/pengumuman/3', 'id': '3'};
      expect(data['id'], '3');
      expect(routeFromMessage(data), '/pengumuman/3');
    });

    test('rute asing ditolak demi keamanan deep link', () {
      expect(
        routeFromMessage(const {'route': 'https://situs-luar.test'}),
        AppRoutes.home,
      );
      expect(
        routeFromMessage(const {'route': '/admin/rahasia'}),
        AppRoutes.home,
      );
    });

    test('nilai route yang bukan String diabaikan', () {
      expect(routeFromMessage(const {'route': 3}), AppRoutes.home);
      expect(routeFromMessage(const {'route': '   '}), AppRoutes.home);
    });
  });

  group('maskToken', () {
    test('token utuh tidak pernah ditampilkan', () {
      const token = 'mock-refresh-for-mahasiswa@polinema.ac.id';
      final masked = maskToken(token);
      expect(masked, isNot(contains('polinema')));
      expect(masked, contains('${token.length} karakter'));
    });

    test('token null atau kosong ditandai jelas', () {
      expect(maskToken(null), '(kosong)');
      expect(maskToken(''), '(kosong)');
      expect(maskToken('abc'), '****');
    });

    test('awalan dapat disesuaikan tanpa mengubah bagian akhir', () {
      const token = 'abcdefghijklmnop';
      expect(maskToken(token, prefix: 6), 'abcdef…mnop (16 karakter)');
      expect(maskToken(token, prefix: 4), 'abcd…mnop (16 karakter)');
    });
  });

  group('formatTanggal', () {
    test('memakai nama bulan Indonesia', () {
      expect(formatTanggal(DateTime(2026, 9, 27)), '27 September 2026');
      expect(formatTanggal(DateTime(2026, 1, 1)), '1 Januari 2026');
      expect(formatTanggal(DateTime(2026, 12, 31)), '31 Desember 2026');
    });
  });
}

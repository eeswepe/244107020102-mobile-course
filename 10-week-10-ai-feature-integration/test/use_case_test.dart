import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/features/announcements/domain/entities/announcement.dart';
import 'package:campus_notify/features/announcements/domain/repositories/announcement_repository.dart';
import 'package:campus_notify/features/announcements/domain/usecases/get_announcement.dart';
import 'package:campus_notify/features/auth/domain/entities/session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/auth/domain/repositories/session_repository.dart';
import 'package:campus_notify/features/auth/domain/usecases/login.dart';
import 'package:campus_notify/features/auth/domain/usecases/logout.dart';
import 'package:campus_notify/features/auth/domain/usecases/restore_session.dart';

/// Repository palsu: mengimplementasikan kontrak domain, tanpa database,
/// tanpa jaringan, tanpa Firebase.
class FakeAnnouncementRepository implements AnnouncementRepository {
  FakeAnnouncementRepository({this.announcement, this.failure});

  final Announcement? announcement;
  final Failure? failure;

  /// Berapa kali repository benar-benar dipanggil, untuk membuktikan use case
  /// tidak memanggilnya saat id tidak valid.
  int callCount = 0;

  @override
  Future<({Announcement? announcement, Failure? failure})> fetchById(
    String id,
  ) async {
    callCount++;
    return (announcement: announcement, failure: failure);
  }

  @override
  Future<({List<Announcement>? announcements, Failure? failure})>
  fetchAll() async => (
    announcements: announcement == null ? null : [announcement!],
    failure: failure,
  );
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.session, this.failure});

  final Session? session;
  final Failure? failure;

  @override
  Future<({Session? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async => (session: session, failure: failure);

  @override
  Future<({String? access, Failure? failure})> refresh(String refreshToken) =>
      throw UnimplementedError();
}

class FakeSessionRepository implements SessionRepository {
  FakeSessionRepository({this.stored, this.saveThrows = false});

  Session? stored;
  final bool saveThrows;

  int saveCount = 0;
  int clearCount = 0;

  @override
  Future<Session?> read() async => stored;

  @override
  Future<void> save(Session session) async {
    saveCount++;
    if (saveThrows) throw const LocalFailure('secure storage penuh');
    stored = session;
  }

  @override
  Future<void> clear() async {
    clearCount++;
    stored = null;
  }
}

void main() {
  group('GetAnnouncement', () {
    final pengumuman = Announcement(
      id: '3',
      title: 'Jadwal kuliah berubah',
      body: 'Kelas Mobile pindah ke Ruang A2 jam 13.00.',
      publishedAt: DateTime(2026, 9, 27, 8),
    );

    test('meneruskan pengumuman dari repository', () async {
      final repo = FakeAnnouncementRepository(announcement: pengumuman);

      final result = await GetAnnouncement(repo).call('3');

      expect(result.failure, isNull);
      expect(result.announcement?.title, 'Jadwal kuliah berubah');
      expect(repo.callCount, 1);
    });

    test('meneruskan failure tanpa melempar', () async {
      final repo = FakeAnnouncementRepository(
        failure: const NotFoundFailure('Pengumuman tidak ditemukan.'),
      );

      final result = await GetAnnouncement(repo).call('999');

      expect(result.failure, isA<NotFoundFailure>());
      expect(result.announcement, isNull);
    });

    test('id kosong tidak memanggil repository sama sekali', () async {
      final repo = FakeAnnouncementRepository(announcement: pengumuman);

      final result = await GetAnnouncement(repo).call('   ');

      expect(result.failure, isA<NotFoundFailure>());
      expect(
        repo.callCount,
        0,
        reason:
            'id dari payload notifikasi bisa kosong, jangan sampai '
            'menghasilkan request jaringan',
      );
    });
  });

  group('Login', () {
    const sesi = Session(access: 'a', refresh: 'r');

    test('menyimpan sesi setelah kredensial benar', () async {
      final auth = FakeAuthRepository(session: sesi);
      final sessions = FakeSessionRepository();

      final result = await Login(
        auth,
        sessions,
      ).call(email: 'mahasiswa@polinema.ac.id', password: 'rahasia123');

      expect(result.failure, isNull);
      expect(result.session?.access, 'a');
      expect(sessions.stored?.refresh, 'r');
    });

    test('kredensial salah tidak menyentuh penyimpanan sesi', () async {
      final auth = FakeAuthRepository(
        failure: const AuthFailure('Email atau kata sandi tidak valid.'),
      );
      final sessions = FakeSessionRepository();

      final result = await Login(
        auth,
        sessions,
      ).call(email: 'bukan-email', password: '123');

      expect(result.failure, isA<AuthFailure>());
      expect(sessions.saveCount, 0);
    });

    test('kegagalan menyimpan sesi tidak dilaporkan sebagai sukses', () async {
      final auth = FakeAuthRepository(session: sesi);
      final sessions = FakeSessionRepository(saveThrows: true);

      final result = await Login(
        auth,
        sessions,
      ).call(email: 'mahasiswa@polinema.ac.id', password: 'rahasia123');

      expect(result.session, isNull);
      expect(result.failure, isA<LocalFailure>());
    });
  });

  group('RestoreSession', () {
    test('dianggap masuk hanya bila sesi lengkap tersimpan', () async {
      final kosong = FakeSessionRepository();
      expect(await RestoreSession(kosong).call(), isFalse);

      final ada = FakeSessionRepository(
        stored: const Session(access: 'a', refresh: 'r'),
      );
      expect(await RestoreSession(ada).call(), isTrue);
    });
  });

  group('Logout', () {
    test('menghapus sesi dan memberi tahu composition root', () async {
      final sessions = FakeSessionRepository(
        stored: const Session(access: 'a', refresh: 'r'),
      );
      var cleared = 0;

      await Logout(sessions, onCleared: () => cleared++).call();

      expect(sessions.stored, isNull);
      expect(cleared, 1);
    });
  });
}

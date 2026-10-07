import '../../domain/entities/session.dart';

/// Representasi sesi dalam bentuk penyimpanan, plus mapping ke entity.
///
/// Mapping (`toMap`/`fromMap`) **hanya** boleh hidup di lapisan data seperti
/// ini. Entity [Session] di domain tetap bersih dari detail serialisasi.
class SessionModel extends Session {
  const SessionModel({required super.access, required super.refresh});

  static const accessKey = 'access_token';
  static const refreshKey = 'refresh_token';

  Map<String, Object?> toMap() => {
        accessKey: access,
        refreshKey: refresh,
      };

  /// `null` bila salah satu token kosong/hilang — sesi setengah lengkap
  /// tidak boleh dianggap valid.
  static SessionModel? tryFromMap(Map<String, Object?> map) {
    final access = map[accessKey];
    final refresh = map[refreshKey];
    if (access is! String || access.isEmpty) return null;
    if (refresh is! String || refresh.isEmpty) return null;
    return SessionModel(access: access, refresh: refresh);
  }

  Session toEntity() => Session(access: access, refresh: refresh);
}

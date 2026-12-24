import '../../../../core/failures.dart';
import '../entities/profile.dart';

/// Kontrak profil yang dibutuhkan domain.
abstract class ProfileRepository {
  Future<({Profile? profile, Failure? failure})> fetch();
}

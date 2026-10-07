import '../../domain/entities/profile.dart';

/// Representasi profil dari JSON server, plus mapping ke entity.
///
/// Sebelum refactor, `Profile.fromJson` tinggal di dalam
/// `lib/providers/profile_provider.dart` — presentation melakukan parsing.
class ProfileModel extends Profile {
  const ProfileModel({
    required super.name,
    required super.email,
    required super.nim,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      nim: json['nim'] as String? ?? '',
    );
  }

  Profile toEntity() => Profile(name: name, email: email, nim: nim);
}

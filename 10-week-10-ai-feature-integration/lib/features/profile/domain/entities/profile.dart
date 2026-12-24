/// Profil mahasiswa yang sedang masuk.
///
/// Sebelum refactor kelas ini hidup di `lib/providers/profile_provider.dart`
/// **beserta** `Profile.fromJson`, sehingga parsing JSON ikut ke lapisan
/// presentation.
class Profile {
  const Profile({required this.name, required this.email, required this.nim});

  final String name;
  final String email;
  final String nim;
}

import '../../../../core/failures.dart';

/// Status push yang ditampilkan sebagai bukti di layar.
///
/// Sebelum refactor kelas ini hidup di `lib/providers/push_provider.dart`,
/// yaitu lapisan presentation. Ia sebenarnya menggambarkan **keadaan domain**
/// (izin, token, langganan topik), jadi tempatnya di sini.
class PushStatus {
  const PushStatus({
    this.permissionGranted = false,
    this.token,
    this.subscribed = false,
    this.registeredWithBackend = false,
    this.failure,
  });

  final bool permissionGranted;

  /// Token utuh. Tidak pernah ditampilkan apa adanya ke layar — presentation
  /// memakai `maskToken` dari `core/format.dart`.
  final String? token;

  final bool subscribed;
  final bool registeredWithBackend;
  final Failure? failure;

  PushStatus copyWith({
    bool? permissionGranted,
    String? token,
    bool? subscribed,
    bool? registeredWithBackend,
    Failure? failure,
  }) {
    return PushStatus(
      permissionGranted: permissionGranted ?? this.permissionGranted,
      token: token ?? this.token,
      subscribed: subscribed ?? this.subscribed,
      registeredWithBackend:
          registeredWithBackend ?? this.registeredWithBackend,
      failure: failure ?? this.failure,
    );
  }
}

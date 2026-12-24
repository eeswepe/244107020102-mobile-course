/// Peran pengirim dalam percakapan asisten.
enum ChatRole { user, assistant }

/// Satu pesan dalam percakapan asisten kampus.
///
/// Entity murni: tidak tahu Dio, secure storage, atau widget. [createdAt]
/// dipakai UI untuk mengurutkan pesan dan tidak pernah dikirim ke penyedia AI.
class ChatMessage {
  const ChatMessage({
    required this.role,
    required this.text,
    required this.createdAt,
  });

  final ChatRole role;
  final String text;
  final DateTime createdAt;

  bool get isUser => role == ChatRole.user;
  bool get isEmpty => text.trim().isEmpty;

  ChatMessage copyWith({String? text}) =>
      ChatMessage(role: role, text: text ?? this.text, createdAt: createdAt);
}

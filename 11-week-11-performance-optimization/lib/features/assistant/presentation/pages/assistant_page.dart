import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../domain/entities/chat_message.dart';
import '../providers/assistant_providers.dart';
import '../widgets/ai_key_dialog.dart';

/// Halaman chat asisten kampus.
///
/// Widget ini hanya merender state dari [assistantChatProvider] dan
/// meneruskan input ke notifier. Tidak ada API key, Dio, atau parsing respons
/// di lapisan ini.
///
/// Performa: halaman tidak mengawasi seluruh state chat. Setiap bagian punya
/// `select` sendiri, sehingga streaming satu kata hanya membangun ulang daftar
/// pesan — AppBar, hint API key, banner error, dan composer tidak ikut rebuild.
class AssistantPage extends ConsumerStatefulWidget {
  const AssistantPage({super.key});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send([String? suggested]) {
    final text = suggested ?? _inputController.text;
    if (text.trim().isEmpty) return;
    _inputController.clear();
    FocusScope.of(context).unfocus();
    ref.read(assistantChatProvider.notifier).send(text);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _clearConversation() async {
    await ref.read(assistantChatProvider.notifier).clearConversation();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Percakapan dihapus.')));
  }

  Future<void> _clearApiKey() async {
    await ref.read(assistantChatProvider.notifier).clearApiKey();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('API key dihapus dari secure storage.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Listener tidak membangun ulang halaman; ia hanya menggulir daftar pesan
    // ketika ada delta baru.
    ref.listen<AsyncValue<AssistantChatState>>(assistantChatProvider, (
      _,
      next,
    ) {
      if (next.hasValue) _scrollToBottom();
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten Kampus'),
        actions: [
          IconButton(
            tooltip: 'Atur API key',
            icon: const Icon(Icons.key_outlined),
            onPressed: () => showAiKeyDialog(context, ref),
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu asisten',
            onSelected: (value) {
              if (value == 'clear_chat') _clearConversation();
              if (value == 'clear_key') _clearApiKey();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'clear_chat',
                child: Text('Hapus percakapan'),
              ),
              PopupMenuItem(value: 'clear_key', child: Text('Hapus API key')),
            ],
          ),
        ],
      ),
      body: _AssistantBody(
        scrollController: _scrollController,
        inputController: _inputController,
        onSend: _send,
      ),
    );
  }
}

class _AssistantBody extends ConsumerWidget {
  const _AssistantBody({
    required this.scrollController,
    required this.inputController,
    required this.onSend,
  });

  final ScrollController scrollController;
  final TextEditingController inputController;
  final void Function([String? suggested]) onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(
      assistantChatProvider.select(
        (value) => (value.isLoading, value.hasError, value.error),
      ),
    );

    if (status.$1) {
      return const Center(child: CircularProgressIndicator());
    }
    if (status.$2) {
      return ErrorView(
        failure: asFailure(status.$3!),
        onRetry: () => ref.invalidate(assistantChatProvider),
      );
    }

    return Column(
      children: [
        const _KeyHintSlot(),
        Expanded(
          child: _ChatArea(
            scrollController: scrollController,
            onSuggestion: onSend,
          ),
        ),
        const _FailureSlot(),
        _ComposerSlot(controller: inputController, onSend: onSend),
      ],
    );
  }
}

class _KeyHintSlot extends ConsumerWidget {
  const _KeyHintSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show = ref.watch(
      assistantChatProvider.select(
        (value) =>
            !(value.value?.hasApiKey ?? true) && value.value?.failure == null,
      ),
    );
    if (!show) return const SizedBox.shrink();
    return _KeyHint(onPressed: () => showAiKeyDialog(context, ref));
  }
}

class _KeyHint extends StatelessWidget {
  const _KeyHint({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.key_off_outlined),
        title: const Text('API key AI belum diatur'),
        subtitle: const Text(
          'Build demo menerima key apa pun. Di produksi key disimpan di '
          'secure storage.',
        ),
        trailing: TextButton(onPressed: onPressed, child: const Text('Atur')),
      ),
    );
  }
}

class _ChatArea extends ConsumerWidget {
  const _ChatArea({required this.scrollController, required this.onSuggestion});

  final ScrollController scrollController;
  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(
      assistantChatProvider.select(
        (value) => value.value?.messages ?? const <ChatMessage>[],
      ),
    );

    if (messages.isEmpty) {
      return _EmptyChat(onSuggestion: onSuggestion);
    }
    return _MessageList(messages: messages, scrollController: scrollController);
  }
}

class _FailureSlot extends ConsumerWidget {
  const _FailureSlot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failureState = ref.watch(
      assistantChatProvider.select(
        (value) => (value.value?.failure, value.value?.lastQuestion),
      ),
    );
    final failure = failureState.$1;
    if (failure == null) return const SizedBox.shrink();

    final lastQuestion = failureState.$2;
    return _FailureBanner(
      failure: failure,
      onRetry: failure is AuthFailure || lastQuestion == null
          ? null
          : () => ref.read(assistantChatProvider.notifier).retry(),
      onSetKey: failure is AuthFailure
          ? () => showAiKeyDialog(context, ref)
          : null,
    );
  }
}

class _ComposerSlot extends ConsumerWidget {
  const _ComposerSlot({required this.controller, required this.onSend});

  final TextEditingController controller;
  final void Function([String? suggested]) onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sending = ref.watch(
      assistantChatProvider.select((value) => value.value?.sending ?? false),
    );
    return _Composer(controller: controller, sending: sending, onSend: onSend);
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.onSuggestion});

  final ValueChanged<String> onSuggestion;

  static const _suggestions = [
    'Kapan jadwal ujian semester ganjil?',
    'Beasiswa apa yang sedang dibuka?',
    'Bagaimana cara membayar UKT?',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Icon(
              Icons.auto_awesome,
              size: 56,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Tanya Asisten Kampus',
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Asisten menjawab pertanyaan tentang jadwal, beasiswa, UKT, dan '
            'pengumuman kampus.',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.shield_outlined, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Jangan kirim NIM, password, token, atau data pribadi. '
                      'Jawaban AI bisa salah; keputusan resmi tetap di '
                      'bagian akademik/keuangan.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('Contoh pertanyaan', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final suggestion in _suggestions)
                ActionChip(
                  label: Text(suggestion),
                  onPressed: () => onSuggestion(suggestion),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({required this.messages, required this.scrollController});

  final List<ChatMessage> messages;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    // Dihitung sekali per build daftar, bukan per bubble.
    final maxWidth = MediaQuery.sizeOf(context).width * 0.82;

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: messages.length,
      itemBuilder: (context, index) =>
          _MessageBubble(message: messages[index], maxWidth: maxWidth),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.maxWidth});

  final ChatMessage message;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;

    // RepaintBoundary mengisolasi rasterisasi bubble: menambah kata pada
    // bubble terakhir tidak memaksa bubble lain ikut digambar ulang.
    return RepaintBoundary(
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isUser
                ? theme.colorScheme.primaryContainer
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isUser ? 16 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 16),
            ),
          ),
          child: message.isEmpty
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text('Mengetik…', style: theme.textTheme.bodySmall),
                  ],
                )
              : Text(
                  message.text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isUser
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurface,
                  ),
                ),
        ),
      ),
    );
  }
}

class _FailureBanner extends StatelessWidget {
  const _FailureBanner({
    required this.failure,
    required this.onRetry,
    required this.onSetKey,
  });

  final Failure failure;
  final VoidCallback? onRetry;
  final VoidCallback? onSetKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      color: theme.colorScheme.errorContainer,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline,
                size: 20,
                color: theme.colorScheme.onErrorContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  failure.message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: Row(
              children: [
                if (onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Coba lagi'),
                  ),
                if (onSetKey != null)
                  TextButton(
                    onPressed: onSetKey,
                    child: const Text('Atur API key'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final void Function([String? suggested]) onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    decoration: const InputDecoration(
                      hintText: 'Tulis pertanyaan…',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Kirim',
                  onPressed: sending ? null : onSend,
                  icon: sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'AI bisa salah • jangan kirim data pribadi',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

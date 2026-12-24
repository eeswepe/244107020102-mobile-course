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
    final chat = ref.watch(assistantChatProvider);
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
      body: chat.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          failure: asFailure(error),
          onRetry: () => ref.invalidate(assistantChatProvider),
        ),
        data: (state) => Column(
          children: [
            // Saat ada failure, banner error sudah menawarkan "Atur API key";
            // hint di atas layar hanya akan menduplikasi pesan yang sama.
            if (!state.hasApiKey && state.failure == null)
              _KeyHint(onPressed: () => showAiKeyDialog(context, ref)),
            Expanded(
              child: state.isEmpty
                  ? _EmptyChat(onSuggestion: _send)
                  : _MessageList(
                      state: state,
                      scrollController: _scrollController,
                    ),
            ),
            if (state.failure != null)
              _FailureBanner(
                failure: state.failure!,
                onRetry:
                    state.failure is AuthFailure || state.lastQuestion == null
                    ? null
                    : () => ref.read(assistantChatProvider.notifier).retry(),
                onSetKey: state.failure is AuthFailure
                    ? () => showAiKeyDialog(context, ref)
                    : null,
              ),
            _Composer(
              controller: _inputController,
              sending: state.sending,
              onSend: _send,
            ),
          ],
        ),
      ),
    );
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
  const _MessageList({required this.state, required this.scrollController});

  final AssistantChatState state;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: state.messages.length,
      itemBuilder: (context, index) =>
          _MessageBubble(message: state.messages[index]),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.82;

    return Align(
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
  final VoidCallback onSend;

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

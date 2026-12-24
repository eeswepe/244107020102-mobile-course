import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/failures.dart';
import '../providers/assistant_providers.dart';

/// Dialog penyimpanan API key AI.
///
/// Key hanya dikirim ke notifier untuk ditulis ke secure storage; nilainya
/// tidak pernah ditampilkan di UI setelah disimpan, dicatat, atau ditaruh di
/// query string.
Future<void> showAiKeyDialog(BuildContext context, WidgetRef ref) async {
  final apiKey = await showDialog<String>(
    context: context,
    builder: (_) => const _AiKeyDialog(),
  );

  if (apiKey == null || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(assistantChatProvider.notifier).saveApiKey(apiKey);
    messenger.showSnackBar(
      const SnackBar(content: Text('API key disimpan di secure storage.')),
    );
  } on Failure catch (failure) {
    messenger.showSnackBar(SnackBar(content: Text(failure.message)));
  } on Object {
    messenger.showSnackBar(
      const SnackBar(content: Text('API key gagal disimpan. Coba lagi.')),
    );
  }
}

class _AiKeyDialog extends StatefulWidget {
  const _AiKeyDialog();

  @override
  State<_AiKeyDialog> createState() => _AiKeyDialogState();
}

class _AiKeyDialogState extends State<_AiKeyDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('API key AI'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Key disimpan di secure storage perangkat dan tidak ditulis '
            'ke kode sumber maupun log.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'API key',
              hintText: 'Tempel key dari penyedia AI',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

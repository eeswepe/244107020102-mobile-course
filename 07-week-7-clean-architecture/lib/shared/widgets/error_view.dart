import 'package:flutter/material.dart';

import '../../core/failures.dart';

/// Tampilan kegagalan yang dipakai bersama semua halaman.
///
/// Sebelum refactor, blok `Column` berisi ikon + pesan + tombol "Coba lagi"
/// disalin ulang di `home_page.dart`. Sekarang hanya ada satu salinan, dan
/// pesan yang ditampilkan selalu berasal dari [Failure] — bukan dari
/// exception mentah yang bisa membocorkan detail internal.
class ErrorView extends StatelessWidget {
  const ErrorView({required this.failure, this.onRetry, super.key});

  final Failure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40),
            const SizedBox(height: 12),
            Text(failure.message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

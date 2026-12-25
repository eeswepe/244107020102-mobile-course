import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../core/telemetry/telemetry_service.dart';

/// Kartu verifikasi telemetry beta (Firebase Analytics & Crashlytics).
/// Hanya mencatat event non-sensitif dan menyediakan tombol uji terkendali.
class BetaMonitoringCard extends ConsumerStatefulWidget {
  const BetaMonitoringCard({super.key});

  @override
  ConsumerState<BetaMonitoringCard> createState() => _BetaMonitoringCardState();
}

class _BetaMonitoringCardState extends ConsumerState<BetaMonitoringCard> {
  bool _busy = false;
  String _statusMessage = 'Siap mengirim feedback beta.';

  Future<void> _sendBetaFeedback() async {
    setState(() => _busy = true);
    try {
      final telemetry = ref.read(telemetryServiceProvider);
      await telemetry.logBetaFeedbackSent(
        screenName: 'home',
        rating: 'helpful',
      );
      if (!mounted) return;
      setState(() {
        _statusMessage = telemetry.isFirebaseEnabled
            ? 'Event beta_feedback_sent terkirim ke Firebase Analytics.'
            : 'Pengumpulan feedback nonaktif pada build ini.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendNonFatalError() async {
    setState(() => _busy = true);
    try {
      final telemetry = ref.read(telemetryServiceProvider);
      await telemetry.recordNonFatalError(
        const BetaTelemetryCheckException('beta_non_fatal_probe'),
        StackTrace.current,
        reason: 'Verifikasi laporan non-fatal rilis beta v$appReleaseVersion',
      );
      if (!mounted) return;
      setState(() {
        _statusMessage = telemetry.isFirebaseEnabled
            ? 'Error non-fatal terkirim ke Firebase Crashlytics.'
            : 'Uji diagnostik dicatat di log debug lokal.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmAndTriggerFatalCrash() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Uji Crash Fatal?'),
        content: const Text(
          'Hanya jalankan pada perangkat atau emulator uji. Aplikasi akan '
          'menutup paksa lalu mengirim laporan Crashlytics saat dibuka kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Picu Crash Uji'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final telemetry = ref.read(telemetryServiceProvider);
    await telemetry.triggerTestFatalCrash();
    if (!mounted) return;
    if (!telemetry.isFirebaseEnabled) {
      setState(() {
        _statusMessage =
            'Uji crash fatal dilewati karena Firebase belum terkonfigurasi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final telemetry = ref.watch(telemetryServiceProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Monitoring Rilis Beta ($appReleaseVersion)',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              telemetry.isFirebaseEnabled
                  ? 'Firebase Crashlytics & Analytics aktif (tanpa data pribadi).'
                  : 'Pengumpulan telemetry nonaktif.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: const ValueKey('beta-feedback-button'),
                  onPressed: _busy ? null : _sendBetaFeedback,
                  icon: const Icon(Icons.analytics_outlined),
                  label: const Text('Kirim Feedback Beta'),
                ),
                if (kDebugMode)
                  OutlinedButton.icon(
                    key: const ValueKey('non-fatal-error-button'),
                    onPressed: _busy ? null : _sendNonFatalError,
                    icon: const Icon(Icons.bug_report_outlined),
                    label: const Text('Uji Error Non-Fatal'),
                  ),
                if (kDebugMode)
                  TextButton.icon(
                    key: const ValueKey('fatal-crash-button'),
                    onPressed: _busy ? null : _confirmAndTriggerFatalCrash,
                    icon: const Icon(Icons.warning_amber_outlined),
                    label: const Text('Uji Crash Fatal'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _statusMessage,
              key: const ValueKey('beta-monitoring-status'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

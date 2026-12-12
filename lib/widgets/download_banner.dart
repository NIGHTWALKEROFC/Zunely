import 'package:flutter/material.dart';
import '../screens/downloads_screen.dart';
import '../services/download_service.dart';

class DownloadBanner extends StatelessWidget {
  const DownloadBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: DownloadService.i,
      builder: (_, __) {
        final ds = DownloadService.i;
        if (!ds.busy) return const SizedBox.shrink();
        final total = ds.batchTotal;
        final label = ds.waiting
            ? 'Waiting for Wi-Fi'
            : total > 0
                ? 'Downloading ${ds.batchDone + (ds.progress.isEmpty ? 0 : 1)} of $total'
                : 'Saving songs';
        return GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 6),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Icon(Icons.download_rounded, size: 18, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                TextButton(
                  onPressed: ds.stopAll,
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: const Text('Stop'),
                ),
              ]),
              Padding(
                padding: const EdgeInsets.only(right: 10, bottom: 4),
                child: LinearProgressIndicator(
                  value: ds.waiting ? null : (total > 0 ? ds.batchProgress : null),
                  minHeight: 3,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

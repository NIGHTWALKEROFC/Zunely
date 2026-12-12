import 'package:flutter/material.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      appBar: AppBar(title: const Text('Downloads')),
      body: ListenableBuilder(
        listenable: DownloadService.i,
        builder: (_, __) {
          final ds = DownloadService.i;
          final list = ds.tracks;
          final active = ds.progress.keys.toList();
          return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(children: [
                Expanded(
                  child: Text('${list.length} songs, ${(ds.totalBytes / 1048576).toStringAsFixed(0)} MB',
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ),
                if (ds.busy)
                  OutlinedButton(onPressed: ds.stopAll, child: const Text('Stop all'))
                else if (list.isNotEmpty) ...[
                  OutlinedButton.icon(
                    onPressed: () => PlayerService.i.play([...list]..shuffle(), 0),
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    label: const Text('Shuffle'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => PlayerService.i.play(list, 0),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Play'),
                  ),
                ],
              ]),
            ),
            if (ds.busy)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ds.waiting ? 'Waiting for Wi-Fi' : 'Downloading ${ds.batchDone} of ${ds.batchTotal == 0 ? ds.queued + active.length : ds.batchTotal}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                      value: ds.batchTotal > 0 && !ds.waiting ? ds.batchProgress : null, minHeight: 4, borderRadius: BorderRadius.circular(2)),
                  if (ds.queued > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${ds.queued} in queue', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                    ),
                ]),
              ),
            if (list.isEmpty && !ds.busy)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Text('Downloaded songs will appear here.',
                    textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
              ),
            for (var i = 0; i < list.length; i++)
              Dismissible(
                key: ValueKey('dl-${list[i].id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: cs.error,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                ),
                onDismissed: (_) => ds.remove(list[i].id),
                child: TrackTile(track: list[i], list: list, index: i),
              ),
          ]);
        },
      ),
    );
  }
}

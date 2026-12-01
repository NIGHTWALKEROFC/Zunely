import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../screens/player_screen.dart';
import '../services/player_service.dart';
import 'common.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ps = PlayerService.i;
    return ListenableBuilder(
      listenable: ps,
      builder: (_, __) {
        final t = ps.current;
        if (t == null) return const SizedBox.shrink();
        return GestureDetector(
          onTap: () => Navigator.push(context,
              MaterialPageRoute(fullscreenDialog: true, builder: (_) => const PlayerScreen())),
          child: Container(
            decoration: BoxDecoration(
              color: cs.surface,
              border: Border(top: BorderSide(color: cs.outlineVariant)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Row(children: [
                  Cover(t.art, size: 42),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                    ]),
                  ),
                  StreamBuilder<PlayerState>(
                    stream: ps.player.playerStateStream,
                    builder: (_, s) {
                      final st = s.data;
                      final loading = st?.processingState == ProcessingState.loading ||
                          st?.processingState == ProcessingState.buffering;
                      if (loading) {
                        return const SizedBox(
                            width: 48, height: 48,
                            child: Padding(padding: EdgeInsets.all(14),
                                child: CircularProgressIndicator(strokeWidth: 2)));
                      }
                      return IconButton(
                        onPressed: ps.toggle,
                        icon: Icon(st?.playing == true ? Icons.pause : Icons.play_arrow, size: 30),
                      );
                    },
                  ),
                  IconButton(
                    onPressed: () => ps.player.hasNext ? ps.player.seekToNext() : null,
                    icon: const Icon(Icons.skip_next),
                  ),
                ]),
              ),
              StreamBuilder<Duration>(
                stream: ps.player.positionStream,
                builder: (_, s) {
                  final d = ps.player.duration?.inMilliseconds ?? 0;
                  final p = s.data?.inMilliseconds ?? 0;
                  return LinearProgressIndicator(
                    value: d > 0 ? (p / d).clamp(0.0, 1.0) : 0,
                    minHeight: 2,
                    color: cs.primary,
                    backgroundColor: cs.surfaceContainerHighest,
                  );
                },
              ),
            ]),
          ),
        );
      },
    );
  }
}

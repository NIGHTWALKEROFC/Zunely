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
        return FutureBuilder<Color?>(
          future: tintOf(t.art),
          builder: (_, tint) {
            final base = Color.alphaBlend((tint.data ?? cs.primary).withOpacity(0.28), cs.surface);
            return GestureDetector(
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(fullscreenDialog: true, builder: (_) => const PlayerScreen())),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                decoration: BoxDecoration(
                  color: base,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 16, offset: Offset(0, 6))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 2, 6),
                      child: Row(children: [
                        Cover(t.art, size: 44, radius: 10),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                            Text(t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: cs.onSurface.withOpacity(0.7))),
                          ]),
                        ),
                        LikeButton(t),
                        StreamBuilder<PlayerState>(
                          stream: ps.player.playerStateStream,
                          builder: (_, s) {
                            final st = s.data;
                            final loading = st?.processingState == ProcessingState.loading ||
                                st?.processingState == ProcessingState.buffering;
                            if (loading) {
                              return const SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator(strokeWidth: 2)));
                            }
                            return IconButton(
                              onPressed: ps.toggle,
                              icon: Icon(st?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 32),
                            );
                          },
                        ),
                        IconButton(
                          onPressed: () => ps.player.hasNext ? ps.player.seekToNext() : null,
                          icon: const Icon(Icons.skip_next_rounded, size: 28),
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
                          minHeight: 3,
                          color: cs.primary,
                          backgroundColor: cs.onSurface.withOpacity(0.12),
                        );
                      },
                    ),
                  ]),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

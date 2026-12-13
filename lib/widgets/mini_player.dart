import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../screens/player_screen.dart';
import '../services/player_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'keycap.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sonic = Sonic.of(context);
    final ps = PlayerService.i;
    return ListenableBuilder(
      listenable: ps,
      builder: (_, __) {
        final t = ps.current;
        if (t == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: Pressable(
            scale: 0.99,
            onTap: () => Navigator.push(
              context,
              PageRouteBuilder(
                fullscreenDialog: true,
                transitionDuration: const Duration(milliseconds: 380),
                reverseTransitionDuration: const Duration(milliseconds: 260),
                pageBuilder: (_, __, ___) => const PlayerScreen(),
                transitionsBuilder: (_, a, __, child) => SlideTransition(
                  position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: easeOutCurve)),
                  child: child,
                ),
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), boxShadow: sonic.deck),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    decoration: BoxDecoration(
                      color: sonic.dock,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 10, 4, 0),
                        child: Row(children: [
                          Cover(t.art, size: 46, radius: 12),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: -0.3)),
                              Text(t.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                            ]),
                          ),
                          LikeButton(t),
                          StreamBuilder<PlayerState>(
                            stream: ps.player.playerStateStream,
                            builder: (_, s) {
                              final st = s.data;
                              final loading = st?.processingState == ProcessingState.loading ||
                                  st?.processingState == ProcessingState.buffering;
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: Keycap(
                                  accent: true,
                                  width: 44,
                                  height: 44,
                                  radius: 14,
                                  onTap: ps.toggle,
                                  child: loading
                                      ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: cs.onPrimary))
                                      : Icon(st?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 26),
                                ),
                              );
                            },
                          ),
                          IconButton(
                            onPressed: () => ps.player.hasNext ? ps.player.seekToNext() : null,
                            icon: const Icon(Icons.skip_next_rounded, size: 28),
                          ),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                        child: Scrubber(
                          compact: true,
                          position: ps.player.positionStream,
                          duration: () => ps.player.duration,
                          onSeek: ps.player.seek,
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../services/player_service.dart';
import '../widgets/common.dart';
import '../widgets/track_actions.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ps = PlayerService.i;
    final player = ps.player;
    return ListenableBuilder(
      listenable: ps,
      builder: (_, __) {
        final t = ps.current;
        if (t == null) return const Scaffold();
        final width = MediaQuery.of(context).size.width;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(icon: const Icon(Icons.keyboard_arrow_down, size: 30), onPressed: () => Navigator.pop(context)),
            title: Text('Playing from ${t.source}', style: mono(context, size: 12)),
          ),
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(children: [
              const Spacer(),
              Cover(t.art, size: width - 48, radius: 10),
              const Spacer(),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                    const SizedBox(height: 4),
                    Text(t.artist, style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant)),
                  ]),
                ),
                IconButton(iconSize: 26, onPressed: () => showAddToPlaylist(context, t), icon: Icon(Icons.playlist_add, color: cs.onSurfaceVariant)),
                LikeButton(t, size: 26),
              ]),
              const SizedBox(height: 8),
              StreamBuilder<Duration>(
                stream: player.positionStream,
                builder: (_, s) {
                  final dur = (player.duration ?? Duration.zero).inMilliseconds.toDouble();
                  final pos = (s.data ?? Duration.zero).inMilliseconds.toDouble();
                  final value = (_drag ?? pos).clamp(0.0, dur > 0 ? dur : 1.0);
                  return Column(children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        activeTrackColor: cs.primary,
                        inactiveTrackColor: cs.surfaceContainerHighest,
                        thumbColor: cs.primary,
                        overlayShape: SliderComponentShape.noOverlay,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      ),
                      child: Slider(
                        value: value,
                        max: dur > 0 ? dur : 1.0,
                        onChanged: (v) => setState(() => _drag = v),
                        onChangeEnd: (v) {
                          player.seek(Duration(milliseconds: v.round()));
                          setState(() => _drag = null);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text(fmt((value / 1000).round()), style: mono(context)),
                        Text(fmt((dur / 1000).round()), style: mono(context)),
                      ]),
                    ),
                  ]);
                },
              ),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                StreamBuilder<bool>(
                  stream: player.shuffleModeEnabledStream,
                  builder: (_, s) => IconButton(
                    onPressed: () => player.setShuffleModeEnabled(!(s.data ?? false)),
                    icon: Icon(Icons.shuffle, color: (s.data ?? false) ? cs.primary : cs.onSurfaceVariant),
                  ),
                ),
                IconButton(iconSize: 36, onPressed: () => player.hasPrevious ? player.seekToPrevious() : player.seek(Duration.zero),
                    icon: const Icon(Icons.skip_previous)),
                StreamBuilder<PlayerState>(
                  stream: player.playerStateStream,
                  builder: (_, s) {
                    final st = s.data;
                    final loading = st?.processingState == ProcessingState.loading ||
                        st?.processingState == ProcessingState.buffering;
                    return Container(
                      width: 64, height: 64,
                      decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                      child: loading
                          ? const Padding(padding: EdgeInsets.all(20),
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                          : IconButton(
                              onPressed: ps.toggle,
                              iconSize: 34,
                              color: cs.onPrimary,
                              icon: Icon(st?.playing == true ? Icons.pause : Icons.play_arrow),
                            ),
                    );
                  },
                ),
                IconButton(iconSize: 36, onPressed: () => player.hasNext ? player.seekToNext() : null,
                    icon: const Icon(Icons.skip_next)),
                StreamBuilder<LoopMode>(
                  stream: player.loopModeStream,
                  builder: (_, s) {
                    final m = s.data ?? LoopMode.off;
                    return IconButton(
                      onPressed: () => player.setLoopMode(
                          m == LoopMode.off ? LoopMode.all : m == LoopMode.all ? LoopMode.one : LoopMode.off),
                      icon: Icon(m == LoopMode.one ? Icons.repeat_one : Icons.repeat,
                          color: m == LoopMode.off ? cs.onSurfaceVariant : cs.primary),
                    );
                  },
                ),
              ]),
              const SizedBox(height: 28),
            ]),
          ),
        );
      },
    );
  }
}

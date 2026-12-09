import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../services/player_service.dart';
import '../services/share_service.dart';
import '../services/settings_service.dart';
import '../widgets/common.dart';
import '../widgets/lyrics_sheet.dart';
import '../widgets/player_sheets.dart';
import '../widgets/track_actions.dart';
import 'artist_screen.dart';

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
      listenable: Listenable.merge([ps, SettingsService.i]),
      builder: (_, __) {
        final t = ps.current;
        if (t == null) return const Scaffold();
        final width = MediaQuery.of(context).size.width;
        final speed = SettingsService.i.speed;
        final sleeping = ps.sleepAt != null || ps.sleepAfterSong;
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            leading: IconButton(
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32), onPressed: () => Navigator.pop(context)),
            centerTitle: true,
            title: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('PLAYING FROM', style: TextStyle(fontSize: 10, letterSpacing: 1.6, color: cs.onSurfaceVariant)),
              const Text('Zunely', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            ]),
            actions: [
              IconButton(
                onPressed: () => ShareService.shareSong(t),
                icon: const Icon(Icons.ios_share_rounded),
              ),
              IconButton(
                onPressed: () => showTrackActions(context, t),
                icon: const Icon(Icons.more_vert_rounded),
              ),
            ],
          ),
          body: Tinted(
            art: t.art,
            strength: 0.7,
            height: MediaQuery.of(context).size.height,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Column(children: [
                  const SizedBox(height: kToolbarHeight),
                  const Spacer(),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: Container(
                      key: ValueKey(t.id),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 36, offset: Offset(0, 18))],
                      ),
                      child: Cover(t.art, size: width - 52, radius: 20),
                    ),
                  ),
                  const Spacer(),
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ArtistScreen(name: t.artist.split(',').first.trim(), picture: '')),
                          ),
                          child: Text(t.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 16, color: cs.onSurfaceVariant)),
                        ),
                      ]),
                    ),
                    IconButton(
                        iconSize: 28,
                        onPressed: () => showAddToPlaylist(context, t),
                        icon: Icon(Icons.playlist_add_rounded, color: cs.onSurfaceVariant)),
                    LikeButton(t, size: 28),
                  ]),
                  const SizedBox(height: 10),
                  StreamBuilder<Duration>(
                    stream: player.positionStream,
                    builder: (_, s) {
                      final dur = (player.duration ?? Duration.zero).inMilliseconds.toDouble();
                      final pos = (s.data ?? Duration.zero).inMilliseconds.toDouble();
                      final value = (_drag ?? pos).clamp(0.0, dur > 0 ? dur : 1.0);
                      return Column(children: [
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            activeTrackColor: cs.primary,
                            inactiveTrackColor: cs.onSurface.withOpacity(0.18),
                            thumbColor: cs.primary,
                            overlayShape: SliderComponentShape.noOverlay,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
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
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Text(fmt((value / 1000).round()), style: mono(context)),
                            Text(fmt((dur / 1000).round()), style: mono(context)),
                          ]),
                        ),
                      ]);
                    },
                  ),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    StreamBuilder<bool>(
                      stream: player.shuffleModeEnabledStream,
                      builder: (_, s) => IconButton(
                        onPressed: () => player.setShuffleModeEnabled(!(s.data ?? false)),
                        icon: Icon(Icons.shuffle_rounded, color: (s.data ?? false) ? cs.primary : cs.onSurfaceVariant),
                      ),
                    ),
                    IconButton(
                        iconSize: 40,
                        onPressed: () => player.hasPrevious ? player.seekToPrevious() : player.seek(Duration.zero),
                        icon: const Icon(Icons.skip_previous_rounded)),
                    StreamBuilder<PlayerState>(
                      stream: player.playerStateStream,
                      builder: (_, s) {
                        final st = s.data;
                        final loading = st?.processingState == ProcessingState.loading ||
                            st?.processingState == ProcessingState.buffering;
                        return Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                          child: loading
                              ? Padding(
                                  padding: const EdgeInsets.all(22),
                                  child: CircularProgressIndicator(strokeWidth: 2.8, color: cs.onPrimary))
                              : IconButton(
                                  onPressed: ps.toggle,
                                  iconSize: 40,
                                  color: cs.onPrimary,
                                  icon: Icon(st?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded),
                                ),
                        );
                      },
                    ),
                    IconButton(
                        iconSize: 40,
                        onPressed: () => player.hasNext ? player.seekToNext() : null,
                        icon: const Icon(Icons.skip_next_rounded)),
                    StreamBuilder<LoopMode>(
                      stream: player.loopModeStream,
                      builder: (_, s) {
                        final m = s.data ?? LoopMode.off;
                        return IconButton(
                          onPressed: () => player.setLoopMode(
                              m == LoopMode.off ? LoopMode.all : m == LoopMode.all ? LoopMode.one : LoopMode.off),
                          icon: Icon(m == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                              color: m == LoopMode.off ? cs.onSurfaceVariant : cs.primary),
                        );
                      },
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    _tool(Icons.speed_rounded, speed == 1.0 ? 'Speed' : '${speed}x', speed != 1.0, () => showSpeedSheet(context)),
                    _tool(Icons.bedtime_outlined, sleeping ? 'Timer on' : 'Sleep', sleeping, () => showSleepSheet(context)),
                    _tool(Icons.lyrics_outlined, 'Lyrics', false, () => showLyricsSheet(context, t)),
                    _tool(Icons.queue_music_rounded, 'Queue', false, () => showQueueSheet(context)),
                  ]),
                  const SizedBox(height: 14),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tool(IconData icon, String label, bool on, VoidCallback onTap) {
    final cs = Theme.of(context).colorScheme;
    final color = on ? cs.primary : cs.onSurfaceVariant;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
          ]),
        ),
      ),
    );
  }
}

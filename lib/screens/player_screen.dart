import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import '../services/share_service.dart';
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

  Widget _download(Track t, ColorScheme cs) {
    return ListenableBuilder(
      listenable: DownloadService.i,
      builder: (_, __) {
        final ds = DownloadService.i;
        if (!ds.canDownload(t)) return const SizedBox.shrink();
        if (ds.isDownloaded(t.id)) {
          return IconButton(
            iconSize: 26,
            onPressed: () => showTrackActions(context, t),
            icon: Icon(Icons.download_done_rounded, color: cs.primary),
          );
        }
        if (ds.isBusy(t.id)) {
          return SizedBox(
            width: 48,
            height: 48,
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: CircularProgressIndicator(strokeWidth: 2.4, value: (ds.progress[t.id] ?? 0) > 0 ? ds.progress[t.id] : null),
            ),
          );
        }
        return IconButton(
          iconSize: 26,
          onPressed: () {
            ds.enqueue([t]);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Downloading ${t.title}')));
          },
          icon: Icon(Icons.download_rounded, color: cs.onSurfaceVariant),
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
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
          ]),
        ),
      ),
    );
  }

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
        final size = MediaQuery.of(context).size;
        final speed = SettingsService.i.speed;
        final sleeping = ps.sleepAt != null || ps.sleepAfterSong;
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            leading: IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32), onPressed: () => Navigator.pop(context)),
            centerTitle: true,
            title: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('PLAYING FROM', style: TextStyle(fontSize: 10, letterSpacing: 1.6, color: cs.onSurfaceVariant)),
              const Text('Zunely', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            ]),
            actions: [
              IconButton(onPressed: () => ShareService.shareSong(t), icon: const Icon(Icons.ios_share_rounded)),
              IconButton(onPressed: () => showTrackActions(context, t), icon: const Icon(Icons.more_vert_rounded)),
            ],
          ),
          body: Tinted(
            art: t.art,
            strength: 0.7,
            height: size.height,
            child: SafeArea(
              child: LayoutBuilder(
                builder: (_, box) {
                  final cover = max(180.0, min(size.width - 52, box.maxHeight - kToolbarHeight - 400));
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(height: kToolbarHeight * 0.6),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          child: Container(
                            key: ValueKey(t.id),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 36, offset: Offset(0, 18))],
                            ),
                            child: Cover(t.art, size: cover, radius: 20),
                          ),
                        ),
                        const SizedBox(height: 26),
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(t.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => ArtistScreen(name: t.artist.split(',').first.trim(), picture: '')),
                                ),
                                child: Text(t.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant)),
                              ),
                            ]),
                          ),
                          _download(t, cs),
                          IconButton(
                              iconSize: 26,
                              onPressed: () => showAddToPlaylist(context, t),
                              icon: Icon(Icons.playlist_add_rounded, color: cs.onSurfaceVariant)),
                          LikeButton(t, size: 26),
                        ]),
                        const SizedBox(height: 6),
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
                        const SizedBox(height: 4),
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
                              final loading =
                                  st?.processingState == ProcessingState.loading || st?.processingState == ProcessingState.buffering;
                              return Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                                child: loading
                                    ? Padding(
                                        padding: const EdgeInsets.all(21),
                                        child: CircularProgressIndicator(strokeWidth: 2.8, color: cs.onPrimary))
                                    : IconButton(
                                        onPressed: ps.toggle,
                                        iconSize: 38,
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
                                onPressed: () =>
                                    player.setLoopMode(m == LoopMode.off ? LoopMode.all : m == LoopMode.all ? LoopMode.one : LoopMode.off),
                                icon: Icon(m == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                                    color: m == LoopMode.off ? cs.onSurfaceVariant : cs.primary),
                              );
                            },
                          ),
                        ]),
                        const SizedBox(height: 10),
                        Row(children: [
                          _tool(Icons.speed_rounded, speed == 1.0 ? 'Speed' : '${speed}x', speed != 1.0, () => showSpeedSheet(context)),
                          _tool(Icons.bedtime_outlined, sleeping ? 'Timer on' : 'Sleep', sleeping, () => showSleepSheet(context)),
                          _tool(Icons.lyrics_outlined, 'Lyrics', false, () => showLyricsSheet(context, t)),
                          _tool(Icons.queue_music_rounded, 'Queue', false, () => showQueueSheet(context)),
                        ]),
                        const SizedBox(height: 24),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import '../services/share_service.dart';
import '../widgets/album_backdrop.dart';
import '../widgets/common.dart';
import '../widgets/keycap.dart';
import 'car_screen.dart';
import 'lyrics_screen.dart';
import '../widgets/vinyl.dart';
import '../theme/app_theme.dart';
import '../widgets/player_sheets.dart';
import '../widgets/track_actions.dart';
import 'artist_screen.dart';
import '../widgets/toast.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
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
          return IconButton(
            iconSize: 26,
            onPressed: null,
            icon: Icon(Icons.downloading_rounded, color: cs.onSurfaceVariant),
          );
        }
        return IconButton(
          iconSize: 26,
          onPressed: () {
            ds.enqueue([t]);
            ScaffoldMessenger.of(context).toast(SnackBar(content: Text('Added ${t.title} to downloads')));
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
              IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CarScreen())), icon: const Icon(Icons.directions_car_rounded)),
              IconButton(onPressed: () => ShareService.shareSong(t), icon: const Icon(Icons.ios_share_rounded)),
              IconButton(onPressed: () => showTrackActions(context, t), icon: const Icon(Icons.more_vert_rounded)),
            ],
          ),
          body: AlbumBackdrop(
            art: t.art,
            child: SafeArea(
              child: LayoutBuilder(
                builder: (_, box) {
                  final cover = max(190.0, min(size.width - 70, box.maxHeight - kToolbarHeight - 430));
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(height: kToolbarHeight * 0.6),
                        StreamBuilder<PlayerState>(
                          stream: player.playerStateStream,
                          builder: (_, st) => AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            child: Vinyl(
                              key: ValueKey(t.id),
                              art: t.art,
                              size: cover,
                              spinning: st.data?.playing == true && st.data?.processingState == ProcessingState.ready,
                            ),
                          ),
                        ),
                        const SizedBox(height: 26),
                        Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(t.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: -0.7)),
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
                        Scrubber(
                          position: player.positionStream,
                          duration: () => player.duration,
                          onSeek: player.seek,
                        ),
                        const SizedBox(height: 6),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Keycap(
                            width: 64,
                            height: 40,
                            radius: 14,
                            onTap: () {
                              final p = player.position - const Duration(seconds: 15);
                              player.seek(p < Duration.zero ? Duration.zero : p);
                            },
                            child: Text('-15', style: monoStyle(size: 14, weight: FontWeight.w700, color: cs.onSurface)),
                          ),
                          const SizedBox(width: 14),
                          Keycap(
                            width: 74,
                            height: 40,
                            radius: 14,
                            onTap: () async {
                              const steps = [1.0, 1.25, 1.5, 2.0, 0.75];
                              final at = steps.indexOf(SettingsService.i.speed);
                              await SettingsService.i.setSpeed(steps[(at + 1) % steps.length]);
                              await PlayerService.i.applySettings();
                            },
                            child: Text('${SettingsService.i.speed}x', style: monoStyle(size: 14, weight: FontWeight.w700, color: speed == 1.0 ? cs.onSurface : cs.primary)),
                          ),
                          const SizedBox(width: 14),
                          Keycap(
                            width: 64,
                            height: 40,
                            radius: 14,
                            onTap: () {
                              final end = player.duration ?? Duration.zero;
                              final p = player.position + const Duration(seconds: 15);
                              player.seek(end > Duration.zero && p > end ? end : p);
                            },
                            child: Text('+15', style: monoStyle(size: 14, weight: FontWeight.w700, color: cs.onSurface)),
                          ),
                        ]),
                        const SizedBox(height: 10),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          StreamBuilder<bool>(
                            stream: player.shuffleModeEnabledStream,
                            builder: (_, s) => IconButton(
                              onPressed: () => player.setShuffleModeEnabled(!(s.data ?? false)),
                              icon: Icon(Icons.shuffle_rounded, color: (s.data ?? false) ? cs.primary : cs.onSurfaceVariant),
                            ),
                          ),
                          Keycap(
                            width: 56,
                            height: 56,
                            radius: 18,
                            onTap: () => player.hasPrevious ? player.seekToPrevious() : player.seek(Duration.zero),
                            child: const Icon(Icons.skip_previous_rounded, size: 30),
                          ),
                          StreamBuilder<PlayerState>(
                            stream: player.playerStateStream,
                            builder: (_, s) {
                              final st = s.data;
                              final loading =
                                  st?.processingState == ProcessingState.loading || st?.processingState == ProcessingState.buffering;
                              return Keycap(
                                accent: true,
                                width: 76,
                                height: 76,
                                radius: 24,
                                onTap: ps.toggle,
                                child: loading
                                    ? SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.8, color: cs.onPrimary))
                                    : Icon(st?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 42),
                              );
                            },
                          ),
                          Keycap(
                            width: 56,
                            height: 56,
                            radius: 18,
                            onTap: () => player.hasNext ? player.seekToNext() : null,
                            child: const Icon(Icons.skip_next_rounded, size: 30),
                          ),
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
                          ValueListenableBuilder<Duration?>(
                            valueListenable: ps.sleepLeft,
                            builder: (_, left, __) {
                              final text = left != null
                                  ? '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'
                                  : (ps.sleepAfterSong ? 'After song' : 'Sleep');
                              return _tool(Icons.bedtime_outlined, text, sleeping, () => showSleepSheet(context));
                            },
                          ),
                          _tool(Icons.lyrics_outlined, 'Lyrics', false, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LyricsScreen()))),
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

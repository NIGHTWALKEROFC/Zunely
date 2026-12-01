import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/player_service.dart';
import '../services/user_service.dart';
import 'track_actions.dart';

String fmt(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

TextStyle mono(BuildContext c, {double size = 12}) => TextStyle(
      fontFamily: 'monospace',
      fontSize: size,
      color: Theme.of(c).colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

class Cover extends StatelessWidget {
  final String url;
  final double size;
  final double radius;
  const Cover(this.url, {super.key, required this.size, this.radius = 6});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).colorScheme.surfaceContainerHighest;
    final fallback = Container(
      color: bg,
      child: Icon(Icons.music_note, size: size * 0.4, color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url.isEmpty
            ? fallback
            : Image.network(
                url,
                fit: BoxFit.cover,
                cacheWidth: (size * 2).round(),
                loadingBuilder: (_, child, p) => p == null ? child : Container(color: bg),
                errorBuilder: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}

class TrackTile extends StatelessWidget {
  final Track track;
  final List<Track> list;
  final int index;
  final VoidCallback? onRemove;
  const TrackTile({super.key, required this.track, required this.list, required this.index, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: PlayerService.i,
      builder: (_, __) {
        final playing = PlayerService.i.current?.id == track.id;
        return InkWell(
          onTap: () => PlayerService.i.play(list, index),
          onLongPress: () => showTrackActions(context, track, onRemove: onRemove),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 0, 8),
            decoration: BoxDecoration(
              color: playing ? cs.primary.withOpacity(0.10) : null,
              border: Border(bottom: BorderSide(color: cs.outlineVariant)),
            ),
            child: Row(children: [
              Cover(track.art, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, color: playing ? cs.primary : null)),
                  const SizedBox(height: 2),
                  Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                ]),
              ),
              if (track.seconds > 0) Text(fmt(track.seconds), style: mono(context)),
              LikeButton(track),
              IconButton(
                iconSize: 22,
                onPressed: () => showTrackActions(context, track, onRemove: onRemove),
                icon: Icon(Icons.more_vert, color: cs.onSurfaceVariant),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class LikeButton extends StatelessWidget {
  final Track track;
  final double size;
  const LikeButton(this.track, {super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: UserService.likedIds,
      builder: (_, ids, __) {
        final liked = ids.contains(track.id);
        return IconButton(
          iconSize: size,
          onPressed: () => UserService.toggleLike(track),
          icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
              color: liked ? cs.primary : cs.onSurfaceVariant),
        );
      },
    );
  }
}

class TrackCard extends StatelessWidget {
  final Track track;
  final List<Track> list;
  final int index;
  const TrackCard({super.key, required this.track, required this.list, required this.index});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => PlayerService.i.play(list, index),
      onLongPress: () => showTrackActions(context, track),
      child: SizedBox(
        width: 140,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Cover(track.art, size: 140, radius: 8),
          const SizedBox(height: 8),
          Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class TrackRow extends StatefulWidget {
  final String title;
  final Future<List<Track>> Function() loader;
  const TrackRow({super.key, required this.title, required this.loader});
  @override
  State<TrackRow> createState() => _TrackRowState();
}

class _TrackRowState extends State<TrackRow> {
  late final Future<List<Track>> _f = widget.loader();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Track>>(
      future: _f,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) {
          return const SizedBox(height: 210);
        }
        final list = s.data ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(widget.title,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
            ),
            SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => TrackCard(track: list[i], list: list, index: i),
              ),
            ),
          ]),
        );
      },
    );
  }
}

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../screens/collection_screen.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import 'keycap.dart';
import 'track_actions.dart';

String fmt(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

TextStyle mono(BuildContext c, {double size = 12}) =>
    monoStyle(size: size, color: Theme.of(c).colorScheme.onSurfaceVariant);

final Map<String, Color> _tints = {};

Future<Color?> tintOf(String url) async {
  if (url.isEmpty) return null;
  final hit = _tints[url];
  if (hit != null) return hit;
  try {
    final s = await ColorScheme.fromImageProvider(
      provider: ResizeImage(NetworkImage(url), width: 96),
      brightness: Brightness.dark,
    ).timeout(const Duration(seconds: 8));
    _tints[url] = s.primary;
    return s.primary;
  } catch (_) {
    return null;
  }
}

class Tinted extends StatelessWidget {
  final String art;
  final Widget child;
  final double strength;
  final double height;
  const Tinted({super.key, required this.art, required this.child, this.strength = 0.55, this.height = 420});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final fallback = Theme.of(context).colorScheme.primary;
    return FutureBuilder<Color?>(
      future: tintOf(art),
      builder: (_, s) {
        final c = s.data ?? fallback;
        return Stack(fit: StackFit.expand, children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: height,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [c.withOpacity(Theme.of(context).brightness == Brightness.dark ? strength : strength * 0.55), bg],
                ),
              ),
            ),
          ),
          child,
        ]);
      },
    );
  }
}

class Cover extends StatelessWidget {
  final String url;
  final double size;
  final double radius;
  const Cover(this.url, {super.key, required this.size, this.radius = 8});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).colorScheme.surfaceContainerHighest;
    final fallback = Container(
      color: bg,
      child: Icon(Icons.music_note_rounded, size: size * 0.4, color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url.isEmpty
            ? fallback
            : DownloadService.i.artFor(url) != null
                ? Image.file(File(DownloadService.i.artFor(url)!),
                    fit: BoxFit.cover, cacheWidth: (size * 2).round(), errorBuilder: (_, __, ___) => fallback)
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

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.63)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
              ),
          ]),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class TrackTile extends StatelessWidget {
  final Track track;
  final List<Track> list;
  final int index;
  final VoidCallback? onRemove;
  final VoidCallback? onPlayed;
  final bool numbered;
  const TrackTile({
    super.key,
    required this.track,
    required this.list,
    required this.index,
    this.onRemove,
    this.onPlayed,
    this.numbered = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sonic = Sonic.of(context);
    return ListenableBuilder(
      listenable: PlayerService.i,
      builder: (_, __) {
        final playing = PlayerService.i.current?.id == track.id;
        return EnterStagger(
          index: index,
          child: Pressable(
            onTap: () {
              onPlayed?.call();
              PlayerService.i.play(list, index);
            },
            onLongPress: () => showTrackActions(context, track, onRemove: onRemove),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: easeOutCurve,
              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              padding: const EdgeInsets.fromLTRB(8, 7, 0, 7),
              decoration: BoxDecoration(
                color: playing ? cs.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: playing ? cs.primary : Colors.transparent),
                boxShadow: playing ? sonic.deck : const [],
              ),
              child: Row(children: [
                if (numbered)
                  SizedBox(
                    width: 30,
                    child: Text((index + 1).toString().padLeft(2, '0'),
                        style: monoStyle(size: 12.5, color: playing ? cs.primary : cs.onSurfaceVariant, weight: FontWeight.w600)),
                  ),
                Stack(alignment: Alignment.center, children: [
                  Cover(track.art, size: 52, radius: 10),
                  if (playing)
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                      child: Center(child: EqBars(running: PlayerService.i.player.playing)),
                    ),
                ]),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: playing ? cs.primary : null)),
                    const SizedBox(height: 3),
                    Text(track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                  ]),
                ),
                LikeButton(track),
                IconButton(
                  iconSize: 22,
                  onPressed: () => showTrackActions(context, track, onRemove: onRemove),
                  icon: Icon(Icons.more_vert_rounded, color: cs.onSurfaceVariant),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class LikeButton extends StatefulWidget {
  final Track track;
  final double size;
  const LikeButton(this.track, {super.key, this.size = 22});

  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  late bool _was = UserService.likedIds.value.contains(widget.track.id);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _scale(double t) {
    if (t < 0.35) return 1 + 0.42 * (t / 0.35);
    if (t < 0.7) return 1.42 - 0.52 * ((t - 0.35) / 0.35);
    return 0.9 + 0.1 * ((t - 0.7) / 0.3);
  }

  double _turn(double t) {
    if (t < 0.35) return -0.17 * (t / 0.35);
    if (t < 0.7) return -0.17 + 0.28 * ((t - 0.35) / 0.35);
    return 0.105 * (1 - (t - 0.7) / 0.3);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final like = Sonic.of(context).like;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: UserService.likedIds,
      builder: (_, ids, __) {
        final liked = ids.contains(widget.track.id);
        if (liked && !_was) _c.forward(from: 0);
        _was = liked;
        return IconButton(
          iconSize: widget.size,
          onPressed: () => UserService.toggleLike(widget.track),
          icon: AnimatedBuilder(
            animation: _c,
            builder: (_, child) => Transform.rotate(
              angle: _c.isAnimating ? _turn(_c.value) : 0,
              child: Transform.scale(scale: _c.isAnimating ? _scale(_c.value) : 1, child: child),
            ),
            child: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: liked ? like : cs.onSurfaceVariant),
          ),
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
    return Pressable(
      scale: 0.96,
      onTap: () => PlayerService.i.play(list, index),
      onLongPress: () => showTrackActions(context, track),
      child: SizedBox(
        width: 148,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Cover(track.art, size: 148, radius: 14),
          const SizedBox(height: 9),
          Text(track.title,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 2),
          Text(track.artist,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class CollectionCard extends StatelessWidget {
  final Collection collection;
  const CollectionCard(this.collection, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Pressable(
      scale: 0.96,
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => CollectionScreen(remote: collection))),
      child: SizedBox(
        width: 148,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Cover(collection.art, size: 148, radius: 14),
          const SizedBox(height: 9),
          Text(collection.title,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 2),
          Text(collection.subtitle.isEmpty ? (collection.isAlbum ? 'Album' : 'Playlist') : collection.subtitle,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class _Bones extends StatelessWidget {
  final String title;
  const _Bones(this.title);

  @override
  Widget build(BuildContext context) {
    final bone = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(title),
        SizedBox(
          height: 204,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 4,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, __) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 148, height: 148, decoration: BoxDecoration(color: bone, borderRadius: BorderRadius.circular(14))),
              const SizedBox(height: 10),
              Container(width: 100, height: 12, decoration: BoxDecoration(color: bone, borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 6),
              Container(width: 70, height: 10, decoration: BoxDecoration(color: bone, borderRadius: BorderRadius.circular(4))),
            ]),
          ),
        ),
      ]),
    );
  }
}

class TrackRow extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Future<List<Track>> Function() loader;
  const TrackRow({super.key, required this.title, required this.loader, this.subtitle});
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
        if (s.connectionState != ConnectionState.done) return _Bones(widget.title);
        final list = s.data ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle(widget.title, subtitle: widget.subtitle),
            SizedBox(
              height: 204,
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

class CollectionRow extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Future<List<Collection>> Function() loader;
  const CollectionRow({super.key, required this.title, required this.loader, this.subtitle});
  @override
  State<CollectionRow> createState() => _CollectionRowState();
}

class _CollectionRowState extends State<CollectionRow> {
  late final Future<List<Collection>> _f = widget.loader();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Collection>>(
      future: _f,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done) return _Bones(widget.title);
        final list = s.data ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle(widget.title, subtitle: widget.subtitle),
            SizedBox(
              height: 204,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => CollectionCard(list[i]),
              ),
            ),
          ]),
        );
      },
    );
  }
}

class Debouncer {
  final Duration delay;
  Timer? _t;
  Debouncer(this.delay);
  void run(VoidCallback f) {
    _t?.cancel();
    _t = Timer(delay, f);
  }

  void cancel() => _t?.cancel();
}

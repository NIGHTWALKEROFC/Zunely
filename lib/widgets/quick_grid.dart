import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../screens/collection_screen.dart';
import '../screens/playlist_screen.dart';
import '../services/download_service.dart';
import '../services/recommend_service.dart';
import '../services/user_service.dart';
import 'common.dart';
import 'mix_cards.dart';

class _Quick {
  final String title;
  final String art;
  final IconData? icon;
  final int color;
  final VoidCallback onTap;
  const _Quick(this.title, this.art, this.icon, this.color, this.onTap);
}

class QuickGrid extends StatelessWidget {
  final List<MixSpec> mixes;
  const QuickGrid({super.key, this.mixes = const []});

  List<_Quick> _build(BuildContext context, List<Track> liked, List<Playlist> lists, List<Track> offline) {
    final items = <_Quick>[
      _Quick('Liked songs', '', Icons.favorite_rounded, 3, () {
        Navigator.push(
            context, MaterialPageRoute(builder: (_) => CollectionScreen(title: 'Liked songs', tracks: liked)));
      }),
    ];
    if (offline.isNotEmpty) {
      items.add(_Quick('Downloads', '', Icons.download_done_rounded, 1, () {
        Navigator.push(
            context, MaterialPageRoute(builder: (_) => CollectionScreen(title: 'Downloads', tracks: offline)));
      }));
    }
    for (final p in lists.take(3)) {
      items.add(_Quick(p.name, p.tracks.isEmpty ? '' : p.tracks.first.art, Icons.queue_music_rounded, 2, () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: p.id)));
      }));
    }
    for (var i = 0; i < mixes.length; i++) {
      if (items.length >= 8) break;
      final m = mixes[i];
      items.add(_Quick(m.title, '', Icons.auto_awesome_rounded, i + 4, () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => CollectionScreen(title: m.title, subtitle: m.subtitle, loader: m.loader),
          ),
        );
      }));
    }
    return items.take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<List<Track>>(
      valueListenable: UserService.likedTracks,
      builder: (_, liked, __) => ValueListenableBuilder<List<Playlist>>(
        valueListenable: UserService.playlists,
        builder: (_, lists, __) => ListenableBuilder(
          listenable: DownloadService.i,
          builder: (_, __) => Builder(
            builder: (_) {
              final items = _build(context, liked, lists, DownloadService.i.tracks);
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 58,
                  ),
                  itemBuilder: (_, i) {
                    final q = items[i];
                    final g = gradientFor(q.color);
                    return Material(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: q.onTap,
                        child: Row(children: [
                          q.icon != null && q.art.isEmpty
                              ? Container(
                                  width: 58,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                        begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
                                  ),
                                  child: Icon(q.icon, color: Colors.white),
                                )
                              : Cover(q.art, size: 58, radius: 0),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(q.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, height: 1.15)),
                          ),
                          const SizedBox(width: 8),
                        ]),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

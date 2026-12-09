import 'package:flutter/material.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../services/follow_service.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/saavn_api.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_actions.dart';

class ArtistScreen extends StatefulWidget {
  final String name;
  final String picture;
  final String id;
  const ArtistScreen({super.key, required this.name, required this.picture, this.id = ''});
  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _Loaded {
  final String name;
  final String picture;
  final List<Track> tracks;
  final List<Collection> albums;
  final String id;
  const _Loaded(this.name, this.picture, this.tracks, this.albums, this.id);
}

class _ArtistScreenState extends State<ArtistScreen> {
  late final Future<_Loaded> _f = _load();

  Future<_Loaded> _load() async {
    var id = widget.id;
    if (id.isEmpty) {
      final found = await SaavnApi.searchArtists(widget.name);
      final want = widget.name.toLowerCase();
      final match = found.where((a) => a.name.toLowerCase() == want).firstOrNull ?? found.firstOrNull;
      if (match != null) id = match.id;
    }
    if (id.isNotEmpty) {
      final results = await Future.wait([SaavnApi.artist(id), SaavnApi.artistSongs(id, max: 500)]);
      final d = results[0] as SaavnDetail?;
      final all = results[1] as List<Track>;
      final seen = <String>{};
      final merged = [
        for (final t in [...?d?.tracks, ...all])
          if (seen.add(t.id)) t
      ];
      if (d != null && merged.isNotEmpty) {
        return _Loaded(
          d.title.isEmpty ? widget.name : d.title,
          widget.picture.isNotEmpty ? widget.picture : d.art,
          merged,
          d.albums,
          id,
        );
      }
    }
    final t = await MusicApi.search(widget.name);
    return _Loaded(widget.name, widget.picture, t, const [], '');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: FutureBuilder<_Loaded>(
        future: _f,
        builder: (_, s) {
          if (!s.hasData) {
            return Tinted(art: widget.picture, child: const Center(child: CircularProgressIndicator()));
          }
          final d = s.data!;
          final list = d.tracks;
          return Tinted(
            art: d.picture,
            height: 460,
            child: ListView(
              padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + kToolbarHeight, bottom: 28),
              children: [
                Center(child: Cover(d.picture, size: 168, radius: 84)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                  child: Text(d.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text('Artist', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                ),
                if (list.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('${list.length} songs', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                  ),
                if (list.isNotEmpty)
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    IconButton.outlined(
                      onPressed: () => showAddManyToPlaylist(context, list, name: d.name),
                      icon: const Icon(Icons.playlist_add_rounded),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      onPressed: () => PlayerService.i.play([...list]..shuffle(), 0),
                      icon: const Icon(Icons.shuffle_rounded),
                    ),
                    if (d.id.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      ListenableBuilder(
                        listenable: FollowService.i,
                        builder: (_, __) {
                          final on = FollowService.i.isFollowing(d.id);
                          return OutlinedButton(
                            onPressed: () => FollowService.i.toggle(d.id, d.name, d.picture),
                            style: on ? OutlinedButton.styleFrom(side: BorderSide(color: cs.primary)) : null,
                            child: Text(on ? 'Following' : 'Follow'),
                          );
                        },
                      ),
                    ],
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => PlayerService.i.play(list, 0),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Play'),
                    ),
                  ]),
                const SizedBox(height: 22),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text('No songs found for this artist.',
                        textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  )
                else ...[
                  const SectionTitle('Popular'),
                  for (var i = 0; i < list.length; i++) TrackTile(track: list[i], list: list, index: i, numbered: true),
                ],
                if (d.albums.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  CollectionRow(title: 'Albums', loader: () async => d.albums),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

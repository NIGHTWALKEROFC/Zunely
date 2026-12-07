import 'package:flutter/material.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/saavn_api.dart';
import '../widgets/common.dart';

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
  const _Loaded(this.name, this.picture, this.tracks, this.albums);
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
      final d = await SaavnApi.artist(id);
      if (d != null && d.tracks.isNotEmpty) {
        return _Loaded(
          d.title.isEmpty ? widget.name : d.title,
          widget.picture.isNotEmpty ? widget.picture : d.art,
          d.tracks,
          d.albums,
        );
      }
    }
    final t = await MusicApi.search(widget.name);
    return _Loaded(widget.name, widget.picture, t, const []);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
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
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    OutlinedButton.icon(
                      onPressed: () => PlayerService.i.play([...list]..shuffle(), 0),
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('Shuffle'),
                    ),
                    const SizedBox(width: 12),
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

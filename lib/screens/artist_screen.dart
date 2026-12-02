import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../widgets/common.dart';

class ArtistScreen extends StatefulWidget {
  final String name;
  final String picture;
  const ArtistScreen({super.key, required this.name, required this.picture});
  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  late final Future<List<Track>> _f = MusicApi.search(widget.name);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: FutureBuilder<List<Track>>(
        future: _f,
        builder: (_, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = s.data ?? [];
          return ListView.builder(
            itemCount: list.isEmpty ? 2 : list.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(children: [
                    Cover(widget.picture, size: 84, radius: 42),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(widget.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                        const SizedBox(height: 10),
                        if (list.isNotEmpty)
                          Wrap(spacing: 8, children: [
                            FilledButton.icon(
                              onPressed: () => PlayerService.i.play(list, 0),
                              icon: const Icon(Icons.play_arrow),
                              label: const Text('Play'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => PlayerService.i.play([...list]..shuffle(), 0),
                              icon: const Icon(Icons.shuffle, size: 18),
                              label: const Text('Shuffle'),
                            ),
                          ]),
                      ]),
                    ),
                  ]),
                );
              }
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('No songs found for this artist.',
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                );
              }
              return TrackTile(track: list[i - 1], list: list, index: i - 1);
            },
          );
        },
      ),
    );
  }
}

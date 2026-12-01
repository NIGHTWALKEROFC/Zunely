import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../services/player_service.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/track_actions.dart';
import 'playlist_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Text('Your library', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('Liked')),
                ButtonSegment(value: 1, label: Text('Playlists')),
                ButtonSegment(value: 2, label: Text('Recent')),
              ],
              selected: {tab},
              onSelectionChanged: (s) => setState(() => tab = s.first),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(child: _content(cs)),
      ]),
    );
  }

  Widget _content(ColorScheme cs) {
    if (tab == 0) {
      return ValueListenableBuilder<List<Track>>(
        valueListenable: UserService.likedTracks,
        builder: (_, list, __) => _tracks(list, 'Tap the heart on any song and it lands here.', cs),
      );
    }
    if (tab == 1) {
      return ValueListenableBuilder<List<Playlist>>(
        valueListenable: UserService.playlists,
        builder: (_, lists, __) => ListView(children: [
          ListTile(
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(6)),
              child: const Icon(Icons.add),
            ),
            title: const Text('New playlist', style: TextStyle(fontWeight: FontWeight.w700)),
            onTap: () async {
              final name = await askName(context);
              if (name != null) await UserService.createPlaylist(name);
            },
          ),
          for (final p in lists)
            ListTile(
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(6)),
                child: p.tracks.isEmpty
                    ? const Icon(Icons.queue_music)
                    : Cover(p.tracks.first.art, size: 48),
              ),
              title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${p.tracks.length} songs'),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: p.id))),
            ),
          if (lists.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Make a playlist and add songs from the ⋮ menu on any track.',
                  textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
            ),
        ]),
      );
    }
    return FutureBuilder<List<Track>>(
      future: RecentStore.load(),
      builder: (_, s) => _tracks(s.data ?? [], 'Nothing played yet.', cs),
    );
  }

  Widget _tracks(List<Track> list, String empty, ColorScheme cs) {
    if (list.isEmpty) {
      return Center(child: Text(empty, style: TextStyle(color: cs.onSurfaceVariant)));
    }
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (_, i) => TrackTile(track: list[i], list: list, index: i),
    );
  }
}

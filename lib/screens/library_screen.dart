import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/player_service.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';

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
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Liked songs')),
              ButtonSegment(value: 1, label: Text('Recently played')),
            ],
            selected: {tab},
            onSelectionChanged: (s) => setState(() => tab = s.first),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: tab == 0
              ? ValueListenableBuilder<List<Track>>(
                  valueListenable: UserService.likedTracks,
                  builder: (_, list, __) => _list(list, 'Tap the heart on any song and it lands here.', cs),
                )
              : FutureBuilder<List<Track>>(
                  future: RecentStore.load(),
                  builder: (_, s) => _list(s.data ?? [], 'Nothing played yet.', cs),
                ),
        ),
      ]),
    );
  }

  Widget _list(List<Track> list, String empty, ColorScheme cs) {
    if (list.isEmpty) {
      return Center(child: Text(empty, style: TextStyle(color: cs.onSurfaceVariant)));
    }
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (_, i) => TrackTile(track: list[i], list: list, index: i),
    );
  }
}

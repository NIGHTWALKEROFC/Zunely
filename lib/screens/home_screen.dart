import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/update_service.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 5) return 'Still up';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: StreamBuilder(
        stream: UserService.doc.snapshots(),
        builder: (context, snap) {
          final m = snap.data?.data() ?? {};
          final name = '${m['name'] ?? ''}';
          final genres = List<String>.from(m['genres'] ?? []);
          final artists = List<String>.from(m['artists'] ?? []);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 6, 14),
                child: Row(children: [
                  Expanded(
                    child: Text(name.isEmpty ? _greeting : '$_greeting, $name',
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ]),
              ),
              ValueListenableBuilder<UpdateInfo?>(
                valueListenable: UpdateService.available,
                builder: (_, u, __) => u == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => showUpdateDialog(context, u),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cs.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: cs.primary.withOpacity(0.5)),
                            ),
                            child: Row(children: [
                              Icon(Icons.system_update_alt, color: cs.primary),
                              const SizedBox(width: 12),
                              Expanded(child: Text('Version ${u.name} is available', style: const TextStyle(fontWeight: FontWeight.w600))),
                              Text('Update', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800)),
                            ]),
                          ),
                        ),
                      ),
              ),
              FutureBuilder<List<Track>>(
                future: RecentStore.load(),
                builder: (_, s) {
                  final list = s.data ?? [];
                  if (list.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 22),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: Text('Jump back in', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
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
              ),
              if (genres.isNotEmpty)
                TrackRow(
                  key: ValueKey('mix-${genres.first}'),
                  title: 'Made for you: ${genres.first}',
                  loader: () => MusicApi.trending(genre: genres.first),
                ),
              TrackRow(title: 'Trending this week', loader: () => MusicApi.trending()),
              for (final g in genres.skip(1).take(3))
                TrackRow(key: ValueKey('g-$g'), title: 'Because you like $g', loader: () => MusicApi.trending(genre: g)),
              for (final a in artists.take(2))
                TrackRow(key: ValueKey('a-$a'), title: 'More like $a', loader: () => MusicApi.search(a)),
              if (MusicApi.hasJamendo)
                TrackRow(title: 'Independent picks', loader: MusicApi.jamendoPopular),
              TrackRow(title: 'Hot right now', loader: () => MusicApi.trending(time: 'allTime')),
            ],
          );
        },
      ),
    );
  }
}

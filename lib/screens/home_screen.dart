import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/saavn_api.dart';
import '../services/update_service.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/featured_carousel.dart';
import '../widgets/mix_cards.dart';
import '../widgets/quick_grid.dart';
import 'artist_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _chips = ['All', 'Trending', 'New', 'Charts', 'Mixes'];
  int _epoch = 0;
  int _chip = 0;

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 5) return 'Still up';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  bool _show(String tag) => _chip == 0 || _chips[_chip] == tag;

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
          final languages = List<String>.from(m['languages'] ?? []);
          final artists = List<String>.from(m['artists'] ?? []);
          SaavnApi.setLanguages(languages);
          final photo = UserService.user.photoURL ?? '';
          final mixLabels = genres.take(6).toList();
          return RefreshIndicator(
            onRefresh: () async {
              SaavnApi.clearCache();
              setState(() => _epoch++);
              await Future.delayed(const Duration(milliseconds: 700));
            },
            child: KeyedSubtree(
              key: ValueKey('$_epoch-${languages.join(',')}-$_chip'),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
                    child: Row(children: [
                      GestureDetector(
                        onTap: () =>
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                        child: CircleAvatar(
                          radius: 20,
                          backgroundColor: cs.surfaceContainerHighest,
                          backgroundImage: photo.isEmpty ? null : NetworkImage(photo),
                          child: photo.isEmpty ? const Icon(Icons.person_rounded, size: 22) : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_greeting, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                          Text(name.isEmpty ? 'Welcome back' : name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                        ]),
                      ),
                      IconButton(
                        onPressed: () =>
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const StatsScreen())),
                        icon: const Icon(Icons.insights_rounded),
                      ),
                      IconButton(
                        onPressed: () =>
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                        icon: const Icon(Icons.settings_rounded),
                      ),
                    ]),
                  ),
                  SizedBox(
                    height: 42,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _chips.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ChoiceChip(
                        label: Text(_chips[i]),
                        selected: _chip == i,
                        showCheckmark: false,
                        labelStyle: TextStyle(
                            fontWeight: FontWeight.w700, color: _chip == i ? cs.onPrimary : cs.onSurface),
                        onSelected: (_) => setState(() => _chip = i),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ValueListenableBuilder<UpdateInfo?>(
                    valueListenable: UpdateService.available,
                    builder: (_, u, __) => u == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => showUpdateDialog(context, u),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: cs.primary.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: cs.primary.withOpacity(0.5)),
                                ),
                                child: Row(children: [
                                  Icon(Icons.system_update_alt_rounded, color: cs.primary),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Text('Version ${u.name} is available',
                                          style: const TextStyle(fontWeight: FontWeight.w700))),
                                  Text('Update', style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800)),
                                ]),
                              ),
                            ),
                          ),
                  ),
                  if (_show('All') && _chip == 0) const QuickGrid(),
                  if (_show('Trending')) const FeaturedCarousel(),
                  if (_chip == 0)
                    ListenableBuilder(
                      listenable: DownloadService.i,
                      builder: (_, __) {
                        final list = DownloadService.i.tracks;
                        if (list.isEmpty) return const SizedBox.shrink();
                        return TrackRow(
                          key: ValueKey('dl-${list.length}'),
                          title: 'Available offline',
                          loader: () async => list,
                        );
                      },
                    ),
                  if (_chip == 0)
                    FutureBuilder<List<Track>>(
                      future: RecentStore.load(),
                      builder: (_, s) {
                        final list = s.data ?? [];
                        if (list.isEmpty) return const SizedBox.shrink();
                        return Column(children: [
                          TrackRow(
                            key: ValueKey('recent-${list.first.id}'),
                            title: 'Jump back in',
                            loader: () async => list,
                          ),
                          TrackRow(
                            key: ValueKey('radio-${list.first.id}'),
                            title: '${list.first.title} radio',
                            subtitle: 'Based on what you played last',
                            loader: () => MusicApi.related(list.first),
                          ),
                        ]);
                      },
                    ),
                  if (_chip == 0)
                    ValueListenableBuilder<List<Track>>(
                      valueListenable: UserService.likedTracks,
                      builder: (_, liked, __) => liked.isEmpty
                          ? const SizedBox.shrink()
                          : TrackRow(
                              key: ValueKey('liked-${liked.length}'),
                              title: 'Your liked songs',
                              loader: () async => liked,
                            ),
                    ),
                  if (_show('Trending'))
                    TrackRow(
                      title: 'Trending now',
                      subtitle: 'Hot this week',
                      loader: () => SaavnApi.home().then((h) => h.trending),
                    ),
                  if (_show('New'))
                    CollectionRow(
                      title: 'New releases',
                      subtitle: 'Fresh albums and singles',
                      loader: () => SaavnApi.home().then((h) => h.albums),
                    ),
                  if (_show('Charts'))
                    CollectionRow(
                      title: 'Charts',
                      subtitle: 'What everyone is playing',
                      loader: () => SaavnApi.home().then((h) => h.charts),
                    ),
                  if (_show('Charts'))
                    CollectionRow(
                      title: 'Top playlists',
                      loader: () => SaavnApi.home().then((h) => h.playlists),
                    ),
                  if (_show('Mixes'))
                    for (var i = 0; i < genres.take(3).length; i++)
                      TrackRow(
                        key: ValueKey('mix-$i-${genres[i]}'),
                        title: 'Daily Mix ${i + 1}: ${genres[i]}',
                        loader: () => MusicApi.trending(genre: genres[i], time: const ['week', 'month', 'year'][i]),
                      ),
                  if (_show('Trending'))
                    for (final l in languages.take(2))
                      TrackRow(
                        key: ValueKey('lang-$l'),
                        title: 'Popular in $l',
                        loader: () => MusicApi.byLanguage(l),
                      ),
                  if (_show('Mixes'))
                    MixRow(
                      title: 'Moods',
                      subtitle: 'Pick the vibe',
                      labels: MusicApi.moods,
                      loader: MusicApi.byMood,
                      suffix: 'mix',
                    ),
                  if (_show('Mixes') || _chip == 0) const _ArtistShelf(),
                  if (_show('Mixes'))
                    for (final g in genres.skip(3).take(3))
                      TrackRow(
                        key: ValueKey('g-$g'),
                        title: 'Because you like $g',
                        loader: () => MusicApi.trending(genre: g),
                      ),
                  if (_show('Mixes'))
                    for (final a in artists.take(2))
                      TrackRow(key: ValueKey('a-$a'), title: 'More like $a', loader: () => MusicApi.search(a)),
                  if (_show('Mixes') && mixLabels.isNotEmpty)
                    MixRow(
                      title: 'Genre mixes',
                      labels: mixLabels,
                      loader: (g) => MusicApi.trending(genre: g),
                      suffix: 'radio',
                      offset: 3,
                    ),
                  if (_show('New') && MusicApi.hasJamendo)
                    TrackRow(title: 'Independent picks', loader: MusicApi.jamendoPopular),
                  if (_show('Trending'))
                    TrackRow(title: 'All-time favourites', loader: () => MusicApi.trending(time: 'allTime')),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ArtistShelf extends StatefulWidget {
  const _ArtistShelf();
  @override
  State<_ArtistShelf> createState() => _ArtistShelfState();
}

class _ArtistShelfState extends State<_ArtistShelf> {
  late final Future<List<ArtistPick>> _f = MusicApi.popularArtists();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ArtistPick>>(
      future: _f,
      builder: (_, s) {
        final list = s.data ?? [];
        if (list.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('Popular artists'),
            SizedBox(
              height: 134,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ArtistScreen(name: list[i].name, picture: list[i].picture)),
                  ),
                  child: SizedBox(
                    width: 96,
                    child: Column(children: [
                      Cover(list[i].picture, size: 96, radius: 48),
                      const SizedBox(height: 9),
                      Text(list[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

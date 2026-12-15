import 'package:flutter/material.dart';
import '../core/catalog.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../services/chart_service.dart';
import '../services/connectivity_service.dart';
import '../services/follow_service.dart';
import '../services/download_service.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/recommend_service.dart';
import '../services/saavn_api.dart';
import '../services/settings_service.dart';
import '../services/taste_service.dart';
import '../services/update_service.dart';
import '../services/user_service.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/common.dart';
import '../widgets/keycap.dart';
import '../widgets/featured_carousel.dart';
import '../widgets/mix_cards.dart';
import '../widgets/quick_grid.dart';
import 'artist_screen.dart';
import 'collection_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _chips = ['All', 'For you', 'Trending', 'New', 'Charts'];
  int _epoch = 0;
  int _chip = 0;

  @override
  void initState() {
    super.initState();
    FollowService.i.addListener(_refresh);
    SettingsService.i.addListener(_refresh);
  }

  @override
  void dispose() {
    FollowService.i.removeListener(_refresh);
    SettingsService.i.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 5) return 'Still up';
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<List<Collection>> _followedReleases() async {
    final lists = await Future.wait([
      for (final f in FollowService.i.items.take(10)) SaavnApi.artistLatestAlbums(f.id, n: 2)
    ]);
    final out = <Collection>[];
    final seen = <String>{};
    final longest = lists.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    for (var i = 0; i < longest; i++) {
      for (final l in lists) {
        if (i < l.length && seen.add(l[i].id)) out.add(l[i]);
      }
    }
    return out;
  }

  String get _country => (WidgetsBinding.instance.platformDispatcher.locale.countryCode ?? 'US').toLowerCase();

  bool _show(String tag) => _chip == 0 || _chips[_chip] == tag;

  Widget _header(ColorScheme cs, String name, String photo) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
        child: Row(children: [
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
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
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen())),
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StatsScreen())),
            icon: const Icon(Icons.insights_rounded),
          ),
          IconButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
            icon: const Icon(Icons.settings_rounded),
          ),
        ]),
      );

  Widget _offline(ColorScheme cs, String name, String photo) {
    return ListenableBuilder(
      listenable: DownloadService.i,
      builder: (_, __) {
        final list = DownloadService.i.tracks;
        return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          _header(cs, name, photo),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 6, 16, 18),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: cs.outlineVariant)),
            child: Row(children: [
              Icon(Icons.cloud_off_rounded, color: cs.primary),
              const SizedBox(width: 14),
              const Expanded(
                child: Text('You are offline. Your downloaded songs are ready.', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text('Turn on Offline mode in Settings to save songs as you listen.',
                  textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(children: [
                Expanded(child: Text('${list.length} songs', style: TextStyle(color: cs.onSurfaceVariant))),
                OutlinedButton.icon(
                  onPressed: () => PlayerService.i.play([...list]..shuffle(), 0),
                  icon: const Icon(Icons.shuffle_rounded, size: 18),
                  label: const Text('Shuffle'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => PlayerService.i.play(list, 0),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Play'),
                ),
              ]),
            ),
            for (var i = 0; i < list.length; i++) TrackTile(track: list[i], list: list, index: i),
          ],
        ]);
      },
    );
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
          final languages = List<String>.from(m['languages'] ?? []);
          final artists = List<String>.from(m['artists'] ?? []);
          SaavnApi.setLanguages(languages);
          final photo = UserService.user.photoURL ?? '';
          return ListenableBuilder(
            listenable: ConnectivityService.i,
            builder: (context, _) {
              if (!ConnectivityService.i.online) return _offline(cs, name, photo);
              return _online(cs, name, photo, genres, languages, artists);
            },
          );
        },
      ),
    );
  }

  Widget _online(ColorScheme cs, String name, String photo, List<String> genres, List<String> languages, List<String> picked) {
    final mixes = Recommender.dailyMixes(picked, languages, genres);
    final seeds = TasteService.i.seeds(5);
    final top = Recommender.artistPool(picked);
    final recentArtists = TasteService.i.recentArtists(12);
    final moodLabels = Catalog.moods;
    return RefreshIndicator(
      onRefresh: () async {
        SaavnApi.clearCache();
        MusicApi.clearCache();
        ChartService.clear();
        setState(() => _epoch++);
        await Future.delayed(const Duration(milliseconds: 700));
      },
      child: KeyedSubtree(
        key: ValueKey('$_epoch-${languages.join(',')}-$_chip'),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: _stagger([
            _header(cs, name, photo),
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
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: _chip == i ? cs.onPrimary : cs.onSurface),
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
            if (_chip == 0 || _chips[_chip] == 'For you') QuickGrid(mixes: mixes),
            if (_show('Trending')) const FeaturedCarousel(),
            if (_show('For you') && mixes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 26),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SectionTitle('Made for you', subtitle: 'Mixes that learn from what you play'),
                  SizedBox(
                    height: 184,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: mixes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) {
                        final mix = mixes[i];
                        return SizedBox(
                          width: 148,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            GradientTile(
                              title: mix.title,
                              index: i + 4,
                              width: 148,
                              icon: Icons.auto_awesome_rounded,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CollectionScreen(title: mix.title, subtitle: mix.subtitle, loader: mix.loader),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(mix.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.25)),
                          ]),
                        );
                      },
                    ),
                  ),
                ]),
              ),
            if (_show('For you') && FollowService.i.items.isNotEmpty) ...[
              CollectionRow(
                key: ValueKey('follow-${FollowService.i.items.length}'),
                title: 'New from artists you follow',
                loader: _followedReleases,
              ),
              _ArtistRow(
                title: 'Following',
                items: [for (final f in FollowService.i.items) ArtistPick(f.name, f.picture, id: f.id)],
              ),
            ],
            if (_show('For you') && SettingsService.i.timeMixes)
              Builder(builder: (_) {
                final slot = Recommender.slot();
                return TrackRow(
                  key: ValueKey('time-${slot.key}-${languages.join(',')}'),
                  title: slot.title,
                  subtitle: slot.subtitle,
                  loader: () => Recommender.timeMix(slot, languages),
                );
              }),
            if (_show('For you') && seeds.isNotEmpty)
              TrackRow(
                key: ValueKey('because-${seeds.first.id}'),
                title: 'Because you listened to ${seeds.first.title}',
                loader: () => MusicApi.related(seeds.first),
              ),
            if (_show('For you') && top.isNotEmpty)
              TrackRow(
                key: ValueKey('more-${top.first}'),
                title: 'More from ${top.first}',
                loader: () => MusicApi.artistTop(top.first),
              ),
            if (_show('For you') && recentArtists.isNotEmpty)
              _ArtistRow(
                title: 'Your artists',
                items: [for (final a in recentArtists) ArtistPick(a.key, a.value)],
              ),
            if (_show('For you'))
              for (final g in genres.take(2))
                TrackRow(
                  key: ValueKey('genre-$g-${languages.join(',')}'),
                  title: '$g for you',
                  loader: () => MusicApi.genreFeed(g, languages),
                ),
            if (_show('Trending'))
              TrackRow(
                title: 'Trending now',
                loader: () => MusicApi.trending(),
              ),
            if (_show('Trending'))
              for (final g in genres.take(3))
                TrackRow(
                  key: ValueKey('trend-$g-${languages.join(',')}'),
                  title: 'Trending in $g',
                  subtitle: 'Top songs from a genre you picked',
                  loader: () => MusicApi.genreTrending(g, languages),
                ),
            if (_show('Trending'))
              for (final l in languages.take(2))
                TrackRow(
                  key: ValueKey('lang-$l'),
                  title: 'Popular in $l',
                  loader: () => MusicApi.byLanguage(l),
                ),
            if (_show('New'))
              CollectionRow(
                title: 'New releases',
                loader: () => SaavnApi.home().then((h) => h.albums),
              ),
            if (_show('New'))
              TrackRow(
                title: 'New songs',
                subtitle: 'Fresh from the latest albums',
                loader: () => MusicApi.newSongs(),
              ),
            if (_show('New'))
              CollectionRow(
                title: 'New playlists',
                loader: () => SaavnApi.home().then((h) => h.playlists),
              ),
            if (_show('Charts'))
              CollectionRow(
                title: 'Charts',
                loader: () => SaavnApi.home().then((h) => h.charts),
              ),
            if (_show('Charts'))
              TrackRow(
                title: 'Top songs worldwide',
                loader: () => ChartService.topSongs(_country),
              ),
            if (_show('Charts'))
              CollectionRow(
                title: 'Top playlists',
                loader: () => SaavnApi.home().then((h) => h.playlists),
              ),
            if (_show('For you'))
              MixRow(
                title: 'Moods',
                labels: moodLabels,
                loader: (mood) => MusicApi.genreFeed(mood, languages),
                suffix: 'mix',
              ),
            if (_show('Trending')) const _HomeArtists(),
          ]),
        ),
      ),
    );
  }

  List<Widget> _stagger(List<Widget> items) => [
        for (var i = 0; i < items.length; i++) EnterStagger(index: i, child: items[i]),
      ];
}

class _ArtistRow extends StatelessWidget {
  final String title;
  final List<ArtistPick> items;
  const _ArtistRow({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(title),
        SizedBox(
          height: 134,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) => Pressable(
              scale: 0.95,
              onTap: () => Navigator.push(
                context,
                artistRoute(items[i].name, items[i].picture, id: items[i].id),
              ),
              child: SizedBox(
                width: 96,
                child: Column(children: [
                  ArtistAvatar(name: items[i].name, url: items[i].picture, size: 96),
                  const SizedBox(height: 9),
                  Text(items[i].name,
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
  }
}

class _HomeArtists extends StatefulWidget {
  const _HomeArtists();
  @override
  State<_HomeArtists> createState() => _HomeArtistsState();
}

class _HomeArtistsState extends State<_HomeArtists> {
  late final Future<SaavnHome> _f = SaavnApi.home();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SaavnHome>(
      future: _f,
      builder: (_, s) => _ArtistRow(title: 'Popular artists', items: s.data?.artists ?? const []),
    );
  }
}

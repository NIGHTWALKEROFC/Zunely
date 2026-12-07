import 'dart:async';
import 'package:flutter/material.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import '../widgets/common.dart';
import '../widgets/mix_cards.dart';
import 'artist_screen.dart';
import 'collection_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _filters = ['All', 'Songs', 'Artists', 'Albums', 'Playlists', 'YouTube'];
  final _c = TextEditingController();
  final _debounce = Debouncer(const Duration(milliseconds: 450));
  SearchBundle? bundle;
  List<Track>? youtube;
  List<String> history = [];
  String query = '';
  int filter = 0;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final h = await SearchHistory.load();
    if (mounted) setState(() => history = h);
  }

  void _reset() {
    setState(() {
      bundle = null;
      youtube = null;
      query = '';
      loading = false;
      filter = 0;
    });
    _loadHistory();
  }

  void _onChanged(String q) {
    _debounce.cancel();
    setState(() {});
    if (q.trim().isEmpty) {
      _reset();
      return;
    }
    _debounce.run(() => _search(q.trim()));
  }

  Future<void> _search(String q) async {
    setState(() {
      loading = true;
      query = q;
      youtube = null;
    });
    final r = await MusicApi.searchAll(q);
    if (!r.isEmpty) await SearchHistory.add(q);
    if (mounted && query == q) {
      setState(() {
        bundle = r;
        loading = false;
      });
    }
  }

  Future<void> _pickFilter(int i) async {
    setState(() => filter = i);
    if (_filters[i] == 'YouTube' && youtube == null && query.isNotEmpty) {
      final q = query;
      final r = await MusicApi.searchYoutube(q);
      if (mounted && q == query) setState(() => youtube = r);
    }
  }

  @override
  void dispose() {
    _debounce.cancel();
    _c.dispose();
    super.dispose();
  }

  void _open(String title, Future<List<Track>> Function() loader) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CollectionScreen(title: title, loader: loader)),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Text('Search', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -1)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _c,
            onChanged: _onChanged,
            onSubmitted: (q) {
              _debounce.cancel();
              if (q.trim().isNotEmpty) _search(q.trim());
            },
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'What do you want to listen to?',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _c.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _c.clear();
                        _onChanged('');
                      },
                    ),
            ),
          ),
        ),
        if (bundle != null || loading)
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ChoiceChip(
                label: Text(_filters[i]),
                selected: filter == i,
                showCheckmark: false,
                labelStyle: TextStyle(fontWeight: FontWeight.w700, color: filter == i ? cs.onPrimary : cs.onSurface),
                onSelected: (_) => _pickFilter(i),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Expanded(child: _body(cs)),
      ]),
    );
  }

  Widget _empty(ColorScheme cs, String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
        ),
      );

  Widget _artistRow(List<ArtistPick> list) => SizedBox(
        height: 134,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => ArtistScreen(name: list[i].name, picture: list[i].picture, id: list[i].id)),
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
      );

  Widget _collectionRow(List<Collection> list) => SizedBox(
        height: 204,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => CollectionCard(list[i]),
        ),
      );

  Widget _collectionGrid(List<Collection> list) => GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 12,
          mainAxisExtent: 214,
        ),
        itemCount: list.length,
        itemBuilder: (_, i) => Align(alignment: Alignment.topLeft, child: CollectionCard(list[i])),
      );

  Widget _trackList(List<Track> list, ColorScheme cs, String empty) {
    if (list.isEmpty) return _empty(cs, empty);
    return ListView.builder(
      itemCount: list.length + 1,
      itemBuilder: (_, i) => i == 0
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 12, 6),
              child: Row(children: [
                Text('${list.length} results', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                const Spacer(),
                IconButton(
                    onPressed: () => PlayerService.i.play([...list]..shuffle(), 0),
                    icon: const Icon(Icons.shuffle_rounded)),
                IconButton.filled(
                    onPressed: () => PlayerService.i.play(list, 0), icon: const Icon(Icons.play_arrow_rounded)),
              ]),
            )
          : TrackTile(track: list[i - 1], list: list, index: i - 1),
    );
  }

  Widget _body(ColorScheme cs) {
    if (loading) return const Center(child: CircularProgressIndicator());
    final b = bundle;
    if (b != null) {
      if (b.isEmpty) return _empty(cs, 'Nothing found for "$query"');
      switch (_filters[filter]) {
        case 'Songs':
          return _trackList(b.tracks, cs, 'No songs found');
        case 'Artists':
          if (b.artists.isEmpty) return _empty(cs, 'No artists found');
          return ListView(children: [
            for (final a in b.artists)
              ListTile(
                leading: Cover(a.picture, size: 52, radius: 26),
                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Artist'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ArtistScreen(name: a.name, picture: a.picture, id: a.id)),
                ),
              ),
          ]);
        case 'Albums':
          return b.albums.isEmpty ? _empty(cs, 'No albums found') : _collectionGrid(b.albums);
        case 'Playlists':
          return b.playlists.isEmpty ? _empty(cs, 'No playlists found') : _collectionGrid(b.playlists);
        case 'YouTube':
          if (!SettingsService.i.useYoutube) return _empty(cs, 'Turn on YouTube in Settings > Sources.');
          if (youtube == null) return const Center(child: CircularProgressIndicator());
          return _trackList(youtube!, cs, 'No YouTube results');
      }
      final top = b.tracks.take(6).toList();
      final rest = b.tracks.skip(6).toList();
      return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        if (top.isNotEmpty) ...[
          const SectionTitle('Songs'),
          for (var i = 0; i < top.length; i++) TrackTile(track: top[i], list: b.tracks, index: i),
          const SizedBox(height: 22),
        ],
        if (b.artists.isNotEmpty) ...[
          const SectionTitle('Artists'),
          _artistRow(b.artists),
          const SizedBox(height: 24),
        ],
        if (b.albums.isNotEmpty) ...[
          const SectionTitle('Albums'),
          _collectionRow(b.albums),
          const SizedBox(height: 24),
        ],
        if (b.playlists.isNotEmpty) ...[
          const SectionTitle('Playlists'),
          _collectionRow(b.playlists),
          const SizedBox(height: 24),
        ],
        if (rest.isNotEmpty) ...[
          const SectionTitle('More songs'),
          for (var i = 0; i < rest.length; i++) TrackTile(track: rest[i], list: b.tracks, index: i + 6),
        ],
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
      if (history.isNotEmpty) ...[
        Row(children: [
          const Expanded(child: Text('Recent searches', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          TextButton(
            onPressed: () async {
              await SearchHistory.clear();
              _loadHistory();
            },
            child: const Text('Clear'),
          ),
        ]),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final h in history)
            ActionChip(
              label: Text(h),
              onPressed: () {
                _c.text = h;
                _search(h);
              },
            ),
        ]),
        const SizedBox(height: 8),
      ],
      _section('Browse by language'),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        childAspectRatio: 1.9,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (var i = 0; i < MusicApi.languages.length; i++)
            GradientTile(
              title: MusicApi.languages[i],
              index: i,
              height: 84,
              icon: Icons.translate_rounded,
              onTap: () => _open(MusicApi.languages[i], () => MusicApi.byLanguage(MusicApi.languages[i])),
            ),
        ],
      ),
      _section('Browse by mood'),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        childAspectRatio: 1.9,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (var i = 0; i < MusicApi.moods.length; i++)
            GradientTile(
              title: MusicApi.moods[i],
              index: i + 2,
              height: 84,
              icon: Icons.mood_rounded,
              onTap: () => _open('${MusicApi.moods[i]} mix', () => MusicApi.byMood(MusicApi.moods[i])),
            ),
        ],
      ),
      _section('Browse all genres'),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        childAspectRatio: 1.9,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (var i = 0; i < MusicApi.genres.length; i++)
            GradientTile(
              title: MusicApi.genres[i],
              index: i + 5,
              height: 84,
              icon: Icons.album_rounded,
              onTap: () => _open(MusicApi.genres[i], () => MusicApi.trending(genre: MusicApi.genres[i])),
            ),
        ],
      ),
    ]);
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 12),
        child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
      );
}

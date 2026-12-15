import 'dart:async';
import 'package:flutter/material.dart';
import '../core/catalog.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/ranking.dart';
import '../services/settings_service.dart';
import '../services/suggest_service.dart';
import '../services/user_service.dart';
import '../widgets/artist_avatar.dart';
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
  static const _filters = ['All', 'Songs', 'Artists', 'Albums', 'Playlists', 'More'];
  final _c = TextEditingController();
  final _debounce = Debouncer(const Duration(milliseconds: 450));
  SearchBundle? bundle;
  List<Track>? youtube;
  List<String> history = [];
  List<Suggestion> suggestions = [];
  final _suggestDebounce = Debouncer(const Duration(milliseconds: 180));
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
      _suggestDebounce.cancel();
      suggestions = [];
      _reset();
      return;
    }
    _suggestDebounce.run(() async {
      final list = await SuggestService.live(q.trim());
      if (mounted && _c.text.trim() == q.trim() && bundle == null) setState(() => suggestions = list);
    });
    _debounce.run(() => _search(q.trim(), live: true));
  }

  Future<void> _search(String q, {bool live = false}) async {
    if (!live) {
      _suggestDebounce.cancel();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    setState(() {
      loading = true;
      query = q;
      youtube = null;
      if (!live) suggestions = [];
    });
    final r = await MusicApi.searchAll(q, onPartial: (b) {
      if (mounted && _c.text.trim().toLowerCase() == q.toLowerCase()) {
        setState(() {
          bundle = b;
          suggestions = [];
          loading = false;
        });
      }
    });
    if (!live && !r.isEmpty) await SearchHistory.add(q);
    if (mounted && _c.text.trim().toLowerCase() == q.toLowerCase()) {
      setState(() {
        bundle = r;
        suggestions = [];
        loading = false;
      });
    } else if (mounted && query == q) {
      setState(() => loading = false);
    }
  }

  void _pickSuggestion(Suggestion s) {
    _c.text = s.text;
    _c.selection = TextSelection.collapsed(offset: s.text.length);
    _search(s.text);
  }

  Future<void> _pickFilter(int i) async {
    setState(() => filter = i);
    if (_filters[i] == 'More' && youtube == null && query.isNotEmpty) {
      final q = query;
      final r = await MusicApi.searchYoutube(q);
      if (mounted && q == query) setState(() => youtube = r);
    }
  }

  @override
  void dispose() {
    _debounce.cancel();
    _suggestDebounce.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<List<Track>> _genre(String g) async {
    final m = await UserService.doc.get();
    final langs = List<String>.from(m.data()?['languages'] ?? []);
    return MusicApi.genreFeed(g, langs);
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
              artistRoute(list[i].name, list[i].picture, id: list[i].id),
            ),
            child: SizedBox(
              width: 96,
              child: Column(children: [
                ArtistAvatar(name: list[i].name, url: list[i].picture, size: 96),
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

  Widget _suggestionList(ColorScheme cs) {
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: suggestions.length,
      itemBuilder: (_, i) {
        final s = suggestions[i];
        final rich = s.art.isNotEmpty;
        return ListTile(
          leading: rich
              ? Cover(s.art, size: 44, radius: s.kind == 'artists' ? 22 : 8)
              : Icon(Icons.search_rounded, color: cs.onSurfaceVariant),
          title: Text(s.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: s.subtitle.isEmpty ? null : Text(s.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: Icon(Icons.north_west_rounded, size: 18, color: cs.onSurfaceVariant),
            onPressed: () {
              _c.text = s.text;
              _c.selection = TextSelection.collapsed(offset: s.text.length);
              _onChanged(s.text);
            },
          ),
          onTap: () => _pickSuggestion(s),
        );
      },
    );
  }

  Widget _body(ColorScheme cs) {
    final b = bundle;
    if (b == null && loading) return const Center(child: CircularProgressIndicator());
    if (b == null && suggestions.isNotEmpty && _c.text.trim().isNotEmpty) return _suggestionList(cs);
    if (b != null) {
      return Column(children: [
        if (loading) const LinearProgressIndicator(minHeight: 2),
        Expanded(child: _results(cs, b)),
      ]);
    }
    return _browse(cs);
  }

  Widget _topCard(ColorScheme cs, SearchBundle b) {
    final qn = Ranking.norm(query);
    final artist = b.artists.isNotEmpty && Ranking.norm(b.artists.first.name) == qn ? b.artists.first : null;
    final track = artist == null && b.tracks.isNotEmpty ? b.tracks.first : null;
    if (artist == null && track == null) return const SizedBox.shrink();
    final art = artist?.picture ?? track!.art;
    final title = artist?.name ?? track!.title;
    final sub = artist != null ? 'Artist' : 'Song  ·  ${track!.artist}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Top result', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            if (artist != null) {
              Navigator.push(context, artistRoute(artist.name, artist.picture, id: artist.id));
            } else {
              PlayerService.i.play(b.tracks, 0);
            }
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: cs.outlineVariant)),
            child: Row(children: [
              artist != null ? ArtistAvatar(name: artist.name, url: artist.picture, size: 96) : Cover(art, size: 96, radius: 12),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                  const SizedBox(height: 4),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant)),
                ]),
              ),
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                child: Icon(artist != null ? Icons.chevron_right_rounded : Icons.play_arrow_rounded, color: cs.onPrimary, size: 28),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _browse(ColorScheme cs) {
    return _browseList(cs);
  }

  Widget _results(ColorScheme cs, SearchBundle b) {
    {
      if (b.isEmpty) return _empty(cs, 'Nothing found for "$query"');
      switch (_filters[filter]) {
        case 'Songs':
          return _trackList(b.tracks, cs, 'No songs found');
        case 'Artists':
          if (b.artists.isEmpty) return _empty(cs, 'No artists found');
          return ListView(children: [
            for (final a in b.artists)
              ListTile(
                leading: ArtistAvatar(name: a.name, url: a.picture, size: 52),
                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Artist'),
                onTap: () => Navigator.push(
                  context,
                  artistRoute(a.name, a.picture, id: a.id),
                ),
              ),
          ]);
        case 'Albums':
          return b.albums.isEmpty ? _empty(cs, 'No albums found') : _collectionGrid(b.albums);
        case 'Playlists':
          return b.playlists.isEmpty ? _empty(cs, 'No playlists found') : _collectionGrid(b.playlists);
        case 'More':
          if (youtube == null) return const Center(child: CircularProgressIndicator());
          return _trackList(youtube!, cs, 'No more results');
      }
      final qn = Ranking.norm(query);
      final artistTop = b.artists.isNotEmpty && Ranking.norm(b.artists.first.name) == qn;
      final start = artistTop || b.tracks.isEmpty ? 0 : 1;
      final top = b.tracks.skip(start).take(8).toList();
      final rest = b.tracks.skip(start + 8).toList();
      final seed = b.tracks.isEmpty ? null : b.tracks.first;
      return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _topCard(cs, b),
        if (b.corrected != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Text.rich(TextSpan(style: TextStyle(color: cs.onSurfaceVariant), children: [
              const TextSpan(text: 'Showing results for '),
              TextSpan(text: b.corrected, style: TextStyle(color: cs.onSurface, fontWeight: FontWeight.w800)),
            ])),
          ),
        if (top.isNotEmpty) ...[
          const SectionTitle('Songs'),
          for (var i = 0; i < top.length; i++) TrackTile(track: top[i], list: b.tracks, index: i + start),
          const SizedBox(height: 22),
        ],
        if (seed != null && !artistTop) _Similar(key: ValueKey('sim-${seed.id}'), seed: seed),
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
          for (var i = 0; i < rest.length; i++) TrackTile(track: rest[i], list: b.tracks, index: i + start + 8),
        ],
      ]);
    }
  }

  Widget _browseList(ColorScheme cs) {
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
          for (var i = 0; i < Catalog.languages.length; i++)
            GradientTile(
              title: Catalog.languages[i],
              index: i,
              height: 84,
              icon: Icons.translate_rounded,
              onTap: () => _open(Catalog.languages[i], () => MusicApi.byLanguage(Catalog.languages[i])),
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
          for (var i = 0; i < Catalog.moods.length; i++)
            GradientTile(
              title: Catalog.moods[i],
              index: i + 2,
              height: 84,
              icon: Icons.mood_rounded,
              onTap: () => _open('${Catalog.moods[i]} mix', () => _genre(Catalog.moods[i])),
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
          for (var i = 0; i < Catalog.genres.length; i++)
            GradientTile(
              title: Catalog.genres[i],
              index: i + 5,
              height: 84,
              icon: Icons.album_rounded,
              onTap: () => _open(Catalog.genres[i], () => _genre(Catalog.genres[i])),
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

class _Similar extends StatefulWidget {
  final Track seed;
  const _Similar({super.key, required this.seed});
  @override
  State<_Similar> createState() => _SimilarState();
}

class _SimilarState extends State<_Similar> {
  late final Future<List<Track>> _f = MusicApi.related(widget.seed);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Track>>(
      future: _f,
      builder: (_, s) {
        final list = (s.data ?? const <Track>[]).take(10).toList();
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle('Similar to ${widget.seed.title}'),
          for (var i = 0; i < list.length; i++) TrackTile(track: list[i], list: list, index: i),
          const SizedBox(height: 22),
        ]);
      },
    );
  }
}

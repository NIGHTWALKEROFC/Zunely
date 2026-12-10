import 'package:flutter/material.dart';
import '../core/catalog.dart';
import '../services/playlist_builder.dart';
import '../services/user_service.dart';
import 'playlist_screen.dart';

class PlaylistBuilderScreen extends StatefulWidget {
  final String? targetId;
  const PlaylistBuilderScreen({super.key, this.targetId});
  @override
  State<PlaylistBuilderScreen> createState() => _PlaylistBuilderScreenState();
}

class _PlaylistBuilderScreenState extends State<PlaylistBuilderScreen> {
  final _name = TextEditingController();
  final Set<String> _languages = {};
  final Set<String> _genres = {};
  final Set<String> _artists = {};
  List<String> _knownArtists = [];
  int _count = 50;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    UserService.doc.get().then((d) {
      final m = d.data() ?? {};
      if (!mounted) return;
      setState(() {
        _languages.addAll(List<String>.from(m['languages'] ?? []).take(3));
        _knownArtists = List<String>.from(m['artists'] ?? []);
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _build() async {
    if (_languages.isEmpty && _genres.isEmpty && _artists.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pick at least one language, genre or artist')));
      return;
    }
    setState(() => _busy = true);
    final target = widget.targetId;
    final Set<String> exclude = target == null
        ? <String>{}
        : <String>{for (final t in (UserService.playlists.value.where((p) => p.id == target).firstOrNull?.tracks ?? [])) t.id};
    final tracks = await PlaylistBuilder.build(
      languages: _languages.toList(),
      genres: _genres.toList(),
      artists: _artists.toList(),
      count: _count,
      exclude: exclude,
    );
    if (!mounted) return;
    if (tracks.isEmpty) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not find songs for that mix. Try other picks.')));
      return;
    }
    if (target != null) {
      final n = await UserService.addTracksToPlaylist(target, tracks);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added $n songs')));
      Navigator.pop(context);
      return;
    }
    final name = _name.text.trim().isEmpty ? 'My mix' : _name.text.trim();
    final id = await UserService.createPlaylistWith(name, tracks);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: id)));
  }

  Widget _title(String t, [String? sub]) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
      ]),
    );
  }

  Widget _chips(List<String> items, Set<String> picked) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final i in items)
        FilterChip(
          label: Text(i),
          selected: picked.contains(i),
          showCheckmark: false,
          labelStyle: TextStyle(fontWeight: FontWeight.w700, color: picked.contains(i) ? cs.onPrimary : cs.onSurface),
          onSelected: (v) => setState(() => v ? picked.add(i) : picked.remove(i)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.targetId != null;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(adding ? 'Add more songs' : 'Build a playlist')),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 120), children: [
        Text(adding ? 'Tell us what to add and we will find matching songs.' : 'Pick what you like and we will put the songs together for you.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
        if (!adding) ...[
          _title('Name'),
          TextField(controller: _name, maxLength: 60, decoration: const InputDecoration(hintText: 'My mix', counterText: '')),
        ],
        _title('Languages'),
        _chips(Catalog.languages.take(16).toList(), _languages),
        _title('Genres and moods'),
        _chips([...Catalog.genres, ...Catalog.moods.where((m) => !Catalog.genres.contains(m))], _genres),
        if (_knownArtists.isNotEmpty) ...[
          _title('Artists', 'Optional'),
          _chips(_knownArtists, _artists),
        ],
        _title('Songs'),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 25, label: Text('25')),
            ButtonSegment(value: 50, label: Text('50')),
            ButtonSegment(value: 100, label: Text('100')),
          ],
          selected: {_count},
          onSelectionChanged: (v) => setState(() => _count = v.first),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _busy ? null : _build,
            child: _busy
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: cs.onPrimary))
                : Text(adding ? 'Add songs' : 'Create playlist'),
          ),
        ),
      ),
    );
  }
}

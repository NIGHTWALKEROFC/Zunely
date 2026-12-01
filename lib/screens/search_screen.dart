import 'dart:async';
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../widgets/common.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _c = TextEditingController();
  Timer? _t;
  List<Track>? results;
  String? browsing;
  bool loading = false;

  void _onChanged(String q) {
    _t?.cancel();
    if (q.trim().isEmpty) {
      setState(() { results = null; browsing = null; });
      return;
    }
    _t = Timer(const Duration(milliseconds: 450), () => _run(() => MusicApi.search(q.trim())));
  }

  Future<void> _run(Future<List<Track>> Function() f) async {
    setState(() => loading = true);
    final r = await f();
    if (mounted) setState(() { results = r; loading = false; });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Text('Search', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.8)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _c,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Songs, artists, moods',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _c.text.isEmpty ? null : IconButton(
                icon: const Icon(Icons.close),
                onPressed: () { _c.clear(); _onChanged(''); setState(() {}); },
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(child: _body(cs)),
      ]),
    );
  }

  Widget _body(ColorScheme cs) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (results != null) {
      if (results!.isEmpty) {
        return Center(child: Text('Nothing found', style: TextStyle(color: cs.onSurfaceVariant)));
      }
      return ListView.builder(
        itemCount: results!.length,
        itemBuilder: (_, i) => TrackTile(track: results![i], list: results!, index: i),
      );
    }
    return GridView.count(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      crossAxisCount: 2,
      childAspectRatio: 2.3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: [
        for (final g in MusicApi.genres)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _run(() => MusicApi.trending(genre: g)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cs.outlineVariant),
              ),
              child: Text(g, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
      ],
    );
  }
}

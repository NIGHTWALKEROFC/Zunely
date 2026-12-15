import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/lyrics_service.dart';
import '../services/player_service.dart';
import '../services/share_service.dart';
import '../widgets/album_backdrop.dart';
import '../widgets/common.dart';

class LyricsScreen extends StatelessWidget {
  const LyricsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: PlayerService.i,
        builder: (_, __) {
          final t = PlayerService.i.current;
          if (t == null) return const Scaffold();
          return _LyricsPage(key: ValueKey(t.id), track: t);
        },
      );
}

class _LyricsPage extends StatefulWidget {
  final Track track;
  const _LyricsPage({super.key, required this.track});
  @override
  State<_LyricsPage> createState() => _LyricsPageState();
}

class _LyricsPageState extends State<_LyricsPage> {
  late final Future<Lyrics> _f = LyricsService.fetch(widget.track);
  final _keys = <int, GlobalKey>{};
  final _sc = ScrollController();
  int _active = -1;
  bool _pick = false;

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  int _indexAt(List<LyricLine> lines, Duration p) {
    var at = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].at <= p) {
        at = i;
      } else {
        break;
      }
    }
    return at;
  }

  void _follow(int i) {
    if (_pick || i == _active || i < 0) return;
    _active = i;
    final ctx = _keys[i]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, alignment: 0.38, duration: const Duration(milliseconds: 380), curve: Curves.easeOut);
      return;
    }
    if (!_sc.hasClients) return;
    _sc.jumpTo((i * 78.0).clamp(0.0, _sc.position.maxScrollExtent));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _keys[i]?.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.38, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  void _share(String line) {
    if (line.trim().isEmpty) return;
    ShareService.shareLyric(widget.track, line.trim());
    setState(() => _pick = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = widget.track;
    final height = MediaQuery.of(context).size.height;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Share a line',
            onPressed: () => setState(() => _pick = !_pick),
            icon: Icon(_pick ? Icons.close_rounded : Icons.ios_share_rounded, color: _pick ? cs.primary : null),
          ),
        ],
      ),
      body: AlbumBackdrop(
        art: t.art,
        veil: 0.12,
        child: FutureBuilder<Lyrics>(
          future: _f,
          builder: (_, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final l = s.data;
            if (l == null || l.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('No lyrics found for this song.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 16)),
                ),
              );
            }
            final top = MediaQuery.of(context).padding.top + kToolbarHeight;
            final hint = _pick
                ? Container(
                    margin: EdgeInsets.fromLTRB(24, top + 4, 24, 0),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(14)),
                    child: Text('Tap a line to turn it into a card', style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.w700)),
                  )
                : SizedBox(height: top);
            if (l.synced.isEmpty) {
              final lines = l.plain.split('\n');
              return Column(children: [
                hint,
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(28, 18, 28, 60),
                    itemCount: lines.length,
                    itemBuilder: (_, n) => InkWell(
                      onTap: _pick ? () => _share(lines[n]) : null,
                      onLongPress: () => _share(lines[n]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(lines[n], style: TextStyle(fontSize: 26, height: 1.3, fontWeight: FontWeight.w800, color: cs.onSurface.withOpacity(lines[n].trim().isEmpty ? 0 : 0.9))),
                      ),
                    ),
                  ),
                ),
              ]);
            }
            return StreamBuilder<Duration>(
              stream: PlayerService.i.player.positionStream,
              builder: (_, pos) {
                final i = _indexAt(l.synced, pos.data ?? Duration.zero);
                WidgetsBinding.instance.addPostFrameCallback((_) => _follow(i));
                return Column(children: [
                  hint,
                  Expanded(
                    child: ListView.builder(
                      controller: _sc,
                      padding: EdgeInsets.fromLTRB(28, 24, 28, height * 0.5),
                      itemCount: l.synced.length,
                      itemBuilder: (_, n) {
                        final line = l.synced[n];
                        final on = n == i;
                        return InkWell(
                          key: _keys.putIfAbsent(n, GlobalKey.new),
                          onTap: () => _pick ? _share(line.text) : PlayerService.i.player.seek(line.at),
                          onLongPress: () => _share(line.text),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 280),
                              style: TextStyle(
                                fontSize: on ? 34 : 27,
                                height: 1.25,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: on ? cs.onSurface : cs.onSurface.withOpacity(0.38),
                              ),
                              child: Text(line.text.isEmpty ? '...' : line.text),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ]);
              },
            );
          },
        ),
      ),
    );
  }
}

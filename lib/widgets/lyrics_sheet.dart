import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/lyrics_service.dart';
import '../services/player_service.dart';

void showLyricsSheet(BuildContext context, Track track) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => SizedBox(
      height: MediaQuery.of(context).size.height * 0.88,
      child: ListenableBuilder(
        listenable: PlayerService.i,
        builder: (_, __) {
          final t = PlayerService.i.current ?? track;
          return _LyricsView(key: ValueKey(t.id), track: t);
        },
      ),
    ),
  );
}

class _LyricsView extends StatefulWidget {
  final Track track;
  const _LyricsView({super.key, required this.track});
  @override
  State<_LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<_LyricsView> {
  late final Future<Lyrics> _f = LyricsService.fetch(widget.track);
  final _keys = <int, GlobalKey>{};
  final _sc = ScrollController();
  int _active = -1;

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  int _indexAt(List<LyricLine> lines, Duration p) {
    var lo = -1;
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].at <= p) {
        lo = i;
      } else {
        break;
      }
    }
    return lo;
  }

  void _follow(int i) {
    if (i == _active || i < 0) return;
    _active = i;
    final ctx = _keys[i]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, alignment: 0.35, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      return;
    }
    if (!_sc.hasClients) return;
    _sc.jumpTo((i * 64.0).clamp(0.0, _sc.position.maxScrollExtent));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _keys[i]?.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: 0.35, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = widget.track;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          const SizedBox(height: 2),
          Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant)),
        ]),
      ),
      Expanded(
        child: FutureBuilder<Lyrics>(
          future: _f,
          builder: (_, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final l = s.data;
            if (l == null || l.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('No lyrics found for this song.',
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
                ),
              );
            }
            if (l.synced.isEmpty) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                child: Text(l.plain, style: const TextStyle(fontSize: 19, height: 1.7, fontWeight: FontWeight.w700)),
              );
            }
            return StreamBuilder<Duration>(
              stream: PlayerService.i.player.positionStream,
              builder: (_, pos) {
                final i = _indexAt(l.synced, pos.data ?? Duration.zero);
                WidgetsBinding.instance.addPostFrameCallback((_) => _follow(i));
                return ListView.builder(
                  controller: _sc,
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 160),
                  itemCount: l.synced.length,
                  itemBuilder: (_, n) {
                    final line = l.synced[n];
                    final on = n == i;
                    return InkWell(
                      key: _keys.putIfAbsent(n, GlobalKey.new),
                      onTap: () => PlayerService.i.player.seek(line.at),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 250),
                          style: TextStyle(
                            fontSize: on ? 24 : 20,
                            height: 1.35,
                            fontWeight: FontWeight.w800,
                            color: on ? cs.onSurface : cs.onSurface.withOpacity(0.35),
                          ),
                          child: Text(line.text.isEmpty ? '...' : line.text),
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}

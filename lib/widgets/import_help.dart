import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'help_kit.dart';

Future<void> showImportHelp(BuildContext context) => showHelp(
      context,
      title: 'How to import',
      captions: const [
        'Open the playlist in Spotify, YouTube Music or another app, tap Share, then Copy link.',
        'In Zunely open Library, tap the plus button and choose Import a playlist.',
        'Paste the link. Zunely finds the app by itself and brings the songs in.',
      ],
      note: 'The playlist must be public.',
      scenes: [(s) => _OtherApp(s: s), (s) => _Library(s: s), (s) => _ImportPage(s: s)],
    );

class _OtherApp extends StatelessWidget {
  final double s;
  const _OtherApp({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = s < 2.7;
    final sheetRise = s < 2.7 ? helpSeg(s, 1.3, 1.9) : helpSeg(s, 2.7, 3.2);
    final toast = helpSeg(s, 3.9, 4.2) * (1 - helpSeg(s, 4.6, 4.9));
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.arrow_back_rounded, size: 18, color: cs.onSurfaceVariant),
            const Spacer(),
            Icon(Icons.more_vert_rounded, size: 20, color: cs.onSurface),
          ]),
          const SizedBox(height: 14),
          Center(
            child: Container(
              width: 86,
              height: 86,
              decoration: BoxDecoration(color: cs.primary.withOpacity(0.25), borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.queue_music_rounded, size: 34, color: cs.primary),
            ),
          ),
          const SizedBox(height: 12),
          const HelpSkel(120, 12, strong: true),
          const SizedBox(height: 7),
          const HelpSkel(80, 9),
          const SizedBox(height: 16),
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Row(children: [
                const HelpSkel(30, 30),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [HelpSkel(86, 9, strong: true), SizedBox(height: 5), HelpSkel(56, 7)]),
              ]),
            ),
        ]),
      ),
      if (sheetRise > 0) HelpSheet(rows: first ? const ['Add to queue', 'Share', 'Download'] : const ['Copy link', 'Messages', 'Email'], hot: first ? (s > 2.3 ? 1 : -1) : (s > 3.6 ? 0 : -1), rise: sheetRise),
      if (toast > 0)
        Positioned(
          left: 24,
          right: 24,
          bottom: 22,
          child: Opacity(
            opacity: toast,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(color: cs.onSurface, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Text('Link copied', style: TextStyle(color: cs.surface, fontSize: 12, fontWeight: FontWeight.w700))),
            ),
          ),
        ),
      HelpFinger(
        s: s,
        taps: const [1.2, 2.5, 3.8],
        keys: const [
          HelpKey(0.3, Alignment(0.2, 0.3)),
          HelpKey(1.2, Alignment(0.8, -0.82)),
          HelpKey(2.0, Alignment(0.0, 0.5)),
          HelpKey(2.5, Alignment(-0.1, 0.62)),
          HelpKey(3.4, Alignment(-0.1, 0.46)),
          HelpKey(3.8, Alignment(-0.1, 0.52)),
        ],
      ),
    ]);
  }
}

class _Library extends StatelessWidget {
  final double s;
  const _Library({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rise = helpSeg(s, 1.7, 2.3);
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('Library', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            const Spacer(),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(10)),
              child: Icon(Icons.add_rounded, size: 20, color: cs.onPrimary),
            ),
          ]),
          const SizedBox(height: 16),
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Row(children: [
                const HelpSkel(36, 36),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [HelpSkel(92, 9, strong: true), SizedBox(height: 5), HelpSkel(60, 7)]),
              ]),
            ),
        ]),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: Container(
          height: 44,
          color: cs.surfaceContainerHigh,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            Icon(Icons.home_rounded, size: 20, color: cs.onSurfaceVariant),
            Icon(Icons.search_rounded, size: 20, color: cs.onSurfaceVariant),
            Icon(Icons.library_music_rounded, size: 20, color: cs.primary),
          ]),
        ),
      ),
      if (rise > 0) HelpSheet(rows: const ['New playlist', 'Collaborative playlist', 'Import a playlist'], hot: s > 3.8 ? 2 : -1, rise: rise),
      HelpFinger(
        s: s,
        taps: const [1.2, 4.0],
        keys: const [
          HelpKey(0.3, Alignment(0.0, 0.2)),
          HelpKey(1.2, Alignment(0.85, -0.84)),
          HelpKey(2.6, Alignment(0.5, 0.2)),
          HelpKey(4.0, Alignment(-0.1, 0.62)),
        ],
      ),
    ]);
  }
}

class _ImportPage extends StatelessWidget {
  final double s;
  const _ImportPage({required this.s});

  static const _link = 'open.spotify.com/playlist/37i9dQZF1DX';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final typed = (_link.length * helpSeg(s, 0.6, 2.0)).round();
    final detected = helpSeg(s, 2.2, 2.5);
    final fill = helpSeg(s, 2.7, 3.9);
    final rows = helpSeg(s, 3.9, 4.6);
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Import a playlist', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
            child: Text(
              typed == 0 ? 'Playlist link' : _link.substring(0, typed),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: monoStyle(size: 10.5, color: typed == 0 ? cs.onSurfaceVariant : cs.onSurface),
            ),
          ),
          const SizedBox(height: 10),
          Opacity(
            opacity: detected,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: cs.primary.withOpacity(0.16), borderRadius: BorderRadius.circular(8)),
              child: Text('Detected: Spotify', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cs.primary)),
            ),
          ),
          const SizedBox(height: 14),
          if (fill > 0 && rows < 1) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: fill, minHeight: 5, backgroundColor: cs.surfaceContainerHighest),
            ),
            const SizedBox(height: 6),
            Text('Matching songs ${(fill * 24).round()} of 24', style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
          ],
          if (rows > 0) ...[
            Opacity(
              opacity: rows,
              child: Row(children: [
                Icon(Icons.check_circle_rounded, size: 16, color: Sonic.of(context).eq),
                const SizedBox(width: 6),
                const Text('All 24 songs imported', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
              ]),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < 4; i++)
              Opacity(
                opacity: helpSeg(s, 4.0 + i * 0.15, 4.5 + i * 0.15),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    const HelpSkel(30, 30),
                    const SizedBox(width: 10),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [HelpSkel(88, 9, strong: true), SizedBox(height: 5), HelpSkel(54, 7)]),
                  ]),
                ),
              ),
          ],
        ]),
      ),
    ]);
  }
}

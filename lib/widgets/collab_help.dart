import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'help_kit.dart';

Future<void> showCollabHelp(BuildContext context) => showHelp(
      context,
      title: 'Collaborative playlists',
      captions: const [
        'Tap the plus button in Library and choose Collaborative playlist. Give it a name.',
        'Tap the invite button and pick a link type: one-time, 24 hours, 7 days or no expiry.',
        'Friends who join can add, remove and rename songs. You can see everyone in Members.',
      ],
      note: 'Only the owner can delete it, remove people or turn links off.',
      scenes: [(s) => _Create(s: s), (s) => _Invite(s: s), (s) => _Members(s: s)],
    );

class _Create extends StatelessWidget {
  final double s;
  const _Create({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rise = helpSeg(s, 1.3, 1.9);
    final opened = s > 3.0;
    final typed = ('Road trip'.length * helpSeg(s, 3.2, 4.2)).round();
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: opened
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.arrow_back_rounded, size: 18, color: cs.onSurfaceVariant),
                  const SizedBox(width: 10),
                  Text('Road trip'.substring(0, typed), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                Opacity(
                  opacity: helpSeg(s, 4.0, 4.4),
                  child: Row(children: [
                    Icon(Icons.group_rounded, size: 14, color: cs.primary),
                    const SizedBox(width: 6),
                    Text('Collaborative  -  1 member', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  ]),
                ),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                for (var i = 0; i < 3; i++)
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
      if (!opened && rise > 0) HelpSheet(rows: const ['New playlist', 'Collaborative playlist', 'Import a playlist'], hot: s > 2.5 ? 1 : -1, rise: rise),
      HelpFinger(
        s: s,
        taps: const [1.0, 2.7],
        keys: const [
          HelpKey(0.3, Alignment(0.0, 0.2)),
          HelpKey(1.0, Alignment(0.85, -0.84)),
          HelpKey(2.2, Alignment(0.2, 0.2)),
          HelpKey(2.7, Alignment(0.0, 0.52)),
        ],
      ),
    ]);
  }
}

class _Invite extends StatelessWidget {
  final double s;
  const _Invite({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rise = helpSeg(s, 1.2, 1.8);
    final toast = helpSeg(s, 3.6, 3.9) * (1 - helpSeg(s, 4.5, 4.8));
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.arrow_back_rounded, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(width: 10),
            const Text('Road trip', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const Spacer(),
            Icon(Icons.group_rounded, size: 18, color: cs.onSurface),
            const SizedBox(width: 10),
            Icon(Icons.person_add_alt_1_rounded, size: 18, color: s > 0.8 && s < 1.6 ? cs.primary : cs.onSurface),
          ]),
          const SizedBox(height: 16),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Row(children: [
                const HelpSkel(34, 34),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [HelpSkel(88, 9, strong: true), SizedBox(height: 5), HelpSkel(58, 7)]),
              ]),
            ),
        ]),
      ),
      if (rise > 0) HelpSheet(rows: const ['One-time link', '24 hours', '7 days', 'No expiry'], hot: s > 2.6 ? 0 : -1, rise: rise),
      if (toast > 0)
        Positioned(
          left: 22,
          right: 22,
          bottom: 20,
          child: Opacity(
            opacity: toast,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(color: cs.onSurface, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Text('Link ready to share', style: TextStyle(color: cs.surface, fontSize: 12, fontWeight: FontWeight.w700))),
            ),
          ),
        ),
      HelpFinger(
        s: s,
        taps: const [0.9, 3.0],
        keys: const [
          HelpKey(0.2, Alignment(0.2, 0.2)),
          HelpKey(0.9, Alignment(0.9, -0.84)),
          HelpKey(2.0, Alignment(0.2, 0.4)),
          HelpKey(3.0, Alignment(-0.1, 0.34)),
        ],
      ),
    ]);
  }
}

class _Members extends StatelessWidget {
  final double s;
  const _Members({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const people = [('You', 'Owner'), ('Asha', 'Can edit songs'), ('Rahul', 'Can edit songs')];
    final added = helpSeg(s, 3.0, 3.6);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Members (${1 + (helpSeg(s, 0.4, 0.8) > 0.5 ? 1 : 0) + (helpSeg(s, 1.0, 1.4) > 0.5 ? 1 : 0)})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        for (var i = 0; i < people.length; i++)
          Opacity(
            opacity: i == 0 ? 1 : helpSeg(s, 0.4 + (i - 1) * 0.6, 0.8 + (i - 1) * 0.6),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: cs.primary.withOpacity(0.16),
                  child: Text(people[i].$1[0], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: cs.primary)),
                ),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(people[i].$1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  Text(people[i].$2, style: TextStyle(fontSize: 10.5, color: cs.onSurfaceVariant)),
                ]),
              ]),
            ),
          ),
        const SizedBox(height: 10),
        Text('SONGS', style: monoStyle(size: 10, color: cs.onSurfaceVariant, weight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (var i = 0; i < 2; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(children: [
              const HelpSkel(28, 28),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [HelpSkel(80, 8, strong: true), SizedBox(height: 4), HelpSkel(50, 6)]),
            ]),
          ),
        Opacity(
          opacity: added,
          child: Row(children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: cs.primary.withOpacity(0.25), borderRadius: BorderRadius.circular(6)),
              child: Icon(Icons.add_rounded, size: 16, color: cs.primary),
            ),
            const SizedBox(width: 10),
            Text('Added by Asha', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cs.primary)),
          ]),
        ),
      ]),
    );
  }
}

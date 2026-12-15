import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'help_kit.dart';

Future<void> showInviteHelp(BuildContext context) => showHelp(
      context,
      title: 'Invite friends',
      captions: const [
        'Open Settings, then Invite friends. Tap Share link to send your personal link.',
        'Your friend opens the link and taps Download. Their phone remembers your code.',
        'When they start Zunely and sign in, they appear in your Friends joined count.',
      ],
      note: 'A code counts once per account. Friends can also type it by hand.',
      scenes: [(s) => _Share(s: s), (s) => _Friend(s: s), (s) => _Counter(s: s)],
    );

class _Share extends StatelessWidget {
  final double s;
  const _Share({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pressed = helpTap(const [2.6], s);
    final sheet = helpSeg(s, 2.9, 3.4);
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Invite friends', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: cs.outlineVariant)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('YOUR CODE', style: monoStyle(size: 9.5, color: cs.onSurfaceVariant, weight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('K7M2X9PQ', style: monoStyle(size: 22, color: cs.onSurface, weight: FontWeight.w700)),
              const SizedBox(height: 12),
              Container(
                height: 34,
                transform: Matrix4.translationValues(0, 2 * pressed, 0),
                decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(11)),
                child: Center(child: Text('Share link', style: TextStyle(color: cs.onPrimary, fontSize: 12, fontWeight: FontWeight.w800))),
              ),
            ]),
          ),
        ]),
      ),
      if (sheet > 0) HelpSheet(rows: const ['Messages', 'WhatsApp', 'Copy link'], hot: s > 3.8 ? 1 : -1, rise: sheet),
      HelpFinger(
        s: s,
        taps: const [2.6, 4.2],
        keys: const [
          HelpKey(0.5, Alignment(0.2, 0.7)),
          HelpKey(2.6, Alignment(0.0, -0.18)),
          HelpKey(3.6, Alignment(0.0, 0.5)),
          HelpKey(4.2, Alignment(0.0, 0.57)),
        ],
      ),
    ]);
  }
}

class _Friend extends StatelessWidget {
  final double s;
  const _Friend({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pressed = helpTap(const [2.0], s);
    final copied = helpSeg(s, 2.3, 2.6) * (1 - helpSeg(s, 4.4, 4.8));
    return Stack(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.lock_outline_rounded, size: 12, color: cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Text('zunely website', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ]),
          const SizedBox(height: 22),
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(18)),
              child: Icon(Icons.music_note_rounded, size: 32, color: cs.onPrimary),
            ),
          ),
          const SizedBox(height: 14),
          const Center(child: Text('Zunely', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.6))),
          const SizedBox(height: 20),
          Container(
            height: 38,
            transform: Matrix4.translationValues(0, 2 * pressed, 0),
            decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(13)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.download_rounded, size: 16, color: cs.onPrimary),
              const SizedBox(width: 6),
              Text('Download', style: TextStyle(color: cs.onPrimary, fontSize: 13, fontWeight: FontWeight.w800)),
            ]),
          ),
          const SizedBox(height: 18),
          const HelpSkel(150, 8),
          const SizedBox(height: 6),
          const HelpSkel(110, 8),
        ]),
      ),
      if (copied > 0)
        Positioned(
          left: 22,
          right: 22,
          bottom: 22,
          child: Opacity(
            opacity: copied,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(color: cs.onSurface, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Text('Invite code saved', style: TextStyle(color: cs.surface, fontSize: 12, fontWeight: FontWeight.w700))),
            ),
          ),
        ),
      HelpFinger(
        s: s,
        taps: const [2.0],
        keys: const [
          HelpKey(0.4, Alignment(0.2, 0.7)),
          HelpKey(2.0, Alignment(0.0, 0.24)),
        ],
      ),
    ]);
  }
}

class _Counter extends StatelessWidget {
  final double s;
  const _Counter({required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final joined = helpSeg(s, 2.6, 3.0) > 0.5 ? 1 : 0;
    final pulse = helpTap(const [2.8], s);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Invite friends', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: cs.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('YOUR CODE', style: monoStyle(size: 9.5, color: cs.onSurfaceVariant, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('K7M2X9PQ', style: monoStyle(size: 22, color: cs.onSurface, weight: FontWeight.w700)),
            const SizedBox(height: 14),
            Text('FRIENDS JOINED', style: monoStyle(size: 9.5, color: cs.onSurfaceVariant, weight: FontWeight.w700)),
            const SizedBox(height: 2),
            Transform.scale(
              alignment: Alignment.centerLeft,
              scale: 1 + 0.35 * pulse,
              child: Text('$joined', style: monoStyle(size: 30, color: cs.primary, weight: FontWeight.w700)),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        Opacity(
          opacity: helpSeg(s, 0.4, 1.0),
          child: Row(children: [
            Icon(Icons.phone_android_rounded, size: 16, color: cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Text('Friend signs in', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }
}

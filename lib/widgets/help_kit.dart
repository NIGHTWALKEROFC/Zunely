import 'package:flutter/material.dart';

typedef HelpScene = Widget Function(double s);

double helpSeg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

class HelpKey {
  final double at;
  final Alignment pos;
  const HelpKey(this.at, this.pos);
}

Alignment helpAlong(List<HelpKey> keys, double t) {
  if (t <= keys.first.at) return keys.first.pos;
  for (var i = 1; i < keys.length; i++) {
    if (t <= keys[i].at) {
      final k = Curves.easeInOut.transform(helpSeg(t, keys[i - 1].at, keys[i].at));
      return Alignment.lerp(keys[i - 1].pos, keys[i].pos, k)!;
    }
  }
  return keys.last.pos;
}

double helpTap(List<double> taps, double t) {
  var best = 0.0;
  for (final x in taps) {
    final d = (t - x).abs();
    if (d < 0.28) best = best > 1 - d / 0.28 ? best : 1 - d / 0.28;
  }
  return best;
}

class HelpDialog extends StatefulWidget {
  final String title;
  final List<String> captions;
  final String note;
  final List<HelpScene> scenes;
  const HelpDialog({super.key, required this.title, required this.captions, required this.note, required this.scenes});

  @override
  State<HelpDialog> createState() => _HelpDialogState();
}

class _HelpDialogState extends State<HelpDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(seconds: 5 * widget.scenes.length))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final n = widget.scenes.length;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
        child: SingleChildScrollView(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) {
              final t = _c.value * 5 * n;
              final scene = (t ~/ 5).clamp(0, n - 1).toInt();
              return Column(mainAxisSize: MainAxisSize.min, children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: 214,
                  height: 372,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: cs.outline, width: 2.2),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Stack(children: [
                        for (var i = 0; i < n; i++) HelpFade(t: t, from: i * 5.0, to: (i + 1) * 5.0, child: widget.scenes[i](t - i * 5)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < n; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: scene == i ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(color: scene == i ? cs.primary : cs.outline, borderRadius: BorderRadius.circular(4)),
                    ),
                ]),
                const SizedBox(height: 12),
                SizedBox(
                  height: 62,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: Text(
                      '${scene + 1}.  ${widget.captions[scene]}',
                      key: ValueKey(scene),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, height: 1.4, color: cs.onSurface, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                Text(widget.note, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                const SizedBox(height: 10),
                Row(children: [
                  TextButton(onPressed: () => _c.forward(from: 0).then((_) => _c.repeat()), child: const Text('Replay')),
                  const Spacer(),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
                ]),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

Future<void> showHelp(BuildContext context, {required String title, required List<String> captions, required String note, required List<HelpScene> scenes}) =>
    showDialog<void>(context: context, builder: (_) => HelpDialog(title: title, captions: captions, note: note, scenes: scenes));

class HelpFade extends StatelessWidget {
  final double t;
  final double from;
  final double to;
  final Widget child;
  const HelpFade({required this.t, required this.from, required this.to, required this.child});

  @override
  Widget build(BuildContext context) {
    final inn = helpSeg(t, from, from + 0.4);
    final out = 1 - helpSeg(t, to - 0.4, to);
    final o = from == 0 ? out : (inn < out ? inn : out);
    if (o <= 0) return const SizedBox.shrink();
    return Positioned.fill(child: Opacity(opacity: o, child: child));
  }
}

class HelpSkel extends StatelessWidget {
  final double w;
  final double h;
  final bool strong;
  const HelpSkel(this.w, this.h, {this.strong = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: strong ? cs.onSurface.withOpacity(0.28) : cs.onSurface.withOpacity(0.12),
        borderRadius: BorderRadius.circular(h / 2 > 6 ? 6 : h / 2),
      ),
    );
  }
}

class HelpFinger extends StatelessWidget {
  final List<HelpKey> keys;
  final List<double> taps;
  final double s;
  const HelpFinger({required this.keys, required this.taps, required this.s});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final show = helpSeg(s, keys.first.at - 0.3, keys.first.at) * (1 - helpSeg(s, keys.last.at + 0.2, keys.last.at + 0.6));
    final press = helpTap(taps, s);
    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: helpAlong(keys, s),
          child: Opacity(
            opacity: show,
            child: Stack(alignment: Alignment.center, children: [
              Container(
                width: 18 + 30 * press,
                height: 18 + 30 * press,
                decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary.withOpacity(0.22 * press)),
              ),
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: cs.onSurface.withOpacity(0.85),
                  border: Border.all(color: cs.surface, width: 2),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class HelpSheet extends StatelessWidget {
  final List<String> rows;
  final int hot;
  final double rise;
  const HelpSheet({required this.rows, required this.hot, required this.rise});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Positioned(
      left: 0,
      right: 0,
      bottom: -150 + 150 * Curves.easeOutCubic.transform(rise),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 30, height: 4, decoration: BoxDecoration(color: cs.outline, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 8),
          for (var i = 0; i < rows.length; i++)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                color: i == hot ? cs.primary.withOpacity(0.16) : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(rows[i], style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: i == hot ? cs.primary : cs.onSurface)),
            ),
        ]),
      ),
    );
  }
}


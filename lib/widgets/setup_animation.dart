import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'logo.dart';

class SetupAnimation extends StatefulWidget {
  const SetupAnimation({super.key});
  @override
  State<SetupAnimation> createState() => _SetupAnimationState();
}

class _SetupAnimationState extends State<SetupAnimation> with SingleTickerProviderStateMixin {
  static const _lines = [
    'Learning your taste',
    'Finding songs you will love',
    'Building your daily mixes',
    'Tuning your home screen',
    'Almost ready',
  ];

  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  Timer? _t;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (mounted) setState(() => _i = min(_i + 1, _lines.length - 1));
    });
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
    return Scaffold(
      body: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          return Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1 + 2 * t, -1),
                end: Alignment(1 - 2 * t, 1),
                colors: [cs.primary.withOpacity(0.28), Theme.of(context).scaffoldBackgroundColor, cs.primary.withOpacity(0.12)],
              ),
            ),
            child: SafeArea(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox(
                  width: 190,
                  height: 190,
                  child: Stack(alignment: Alignment.center, children: [
                    for (var k = 0; k < 3; k++)
                      Opacity(
                        opacity: (1 - ((t + k / 3) % 1)).clamp(0.0, 1.0) * 0.5,
                        child: Container(
                          width: 90 + 100 * ((t + k / 3) % 1),
                          height: 90 + 100 * ((t + k / 3) % 1),
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: cs.primary, width: 2)),
                        ),
                      ),
                    Transform.scale(scale: 1 + 0.06 * sin(t * 2 * pi), child: const ZunelyLogo(size: 92)),
                  ]),
                ),
                const SizedBox(height: 36),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  child: Text(_lines[_i],
                      key: ValueKey(_i), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: 180,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(minHeight: 4, value: (_i + 1) / _lines.length, backgroundColor: cs.surfaceContainerHighest),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

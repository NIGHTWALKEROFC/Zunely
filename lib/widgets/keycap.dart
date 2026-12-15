import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

const springCurve = Cubic(0.34, 1.56, 0.64, 1);
const easeOutCurve = Cubic(0.22, 1, 0.36, 1);

class Stagger {
  static final epoch = ValueNotifier<int>(0);
  static void replay() => epoch.value++;
}

class EnterStagger extends StatefulWidget {
  final int index;
  final Widget child;
  const EnterStagger({super.key, required this.index, required this.child});

  @override
  State<EnterStagger> createState() => _EnterStaggerState();
}

class _EnterStaggerState extends State<EnterStagger> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: springCurve);
  bool _alive = true;

  @override
  void initState() {
    super.initState();
    Stagger.epoch.addListener(_play);
    _play();
  }

  Future<void> _play() async {
    _c.value = 0;
    final delay = Duration(milliseconds: 50 * widget.index.clamp(0, 14));
    await Future.delayed(delay);
    if (_alive && mounted) _c.forward();
  }

  @override
  void dispose() {
    _alive = false;
    Stagger.epoch.removeListener(_play);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final v = _t.value;
          final o = (_c.value * 1.6).clamp(0.0, 1.0);
          return Opacity(
            opacity: o,
            child: Transform.translate(
              offset: Offset(0, 18 * (1 - v)),
              child: Transform.scale(scale: 0.97 + 0.03 * v, child: child),
            ),
          );
        },
      );
}

class Keycap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double? width;
  final double? height;
  final double radius;
  final bool accent;
  final EdgeInsetsGeometry padding;
  const Keycap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.width,
    this.height,
    this.radius = 14,
    this.accent = false,
    this.padding = EdgeInsets.zero,
  });

  @override
  State<Keycap> createState() => _KeycapState();
}

class _KeycapState extends State<Keycap> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = Sonic.of(context);
    final enabled = widget.onTap != null;
    final shadows = widget.accent
        ? [BoxShadow(color: const Color(0x66000000), offset: Offset(0, _down ? 0 : 3)), BoxShadow(color: const Color(0x33000000), blurRadius: _down ? 2 : 10, offset: Offset(0, _down ? 1 : 5))]
        : (_down ? s.keycapPress : s.keycapRest);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedContainer(
        duration: Duration(milliseconds: _down ? 70 : 220),
        curve: _down ? Curves.easeOut : springCurve,
        transform: Matrix4.translationValues(0, _down ? 3 : 0, 0)..scale(_down ? 0.97 : 1.0),
        transformAlignment: Alignment.center,
        width: widget.width,
        height: widget.height,
        padding: widget.padding,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.accent ? cs.primary : cs.surface,
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.accent ? null : Border.all(color: cs.outlineVariant),
          boxShadow: shadows,
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: widget.accent ? cs.onPrimary : cs.onSurface, fontWeight: FontWeight.w800),
          child: IconTheme.merge(
            data: IconThemeData(color: widget.accent ? cs.onPrimary : cs.onSurface),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.985});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: Duration(milliseconds: _down ? 80 : 200),
          curve: _down ? Curves.easeOut : springCurve,
          child: widget.child,
        ),
      );
}

class EqBars extends StatefulWidget {
  final bool running;
  final double height;
  const EqBars({super.key, this.running = true, this.height = 16});

  @override
  State<EqBars> createState() => _EqBarsState();
}

class _EqBarsState extends State<EqBars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Sonic.of(context).eq;
    return SizedBox(
      width: 16,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 3; i++)
              Builder(builder: (_) {
                final phase = (_c.value + i * 0.28) % 1.0;
                final wave = widget.running ? (phase < 0.5 ? phase * 2 : (1 - phase) * 2) : 0.0;
                return Container(
                  width: 3,
                  height: 4 + (widget.height - 4) * wave,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class Scrubber extends StatefulWidget {
  final Stream<Duration> position;
  final Duration? Function() duration;
  final ValueChanged<Duration> onSeek;
  final bool compact;
  const Scrubber({super.key, required this.position, required this.duration, required this.onSeek, this.compact = false});

  @override
  State<Scrubber> createState() => _ScrubberState();
}

class _ScrubberState extends State<Scrubber> {
  double? _drag;

  String _fmt(double ms) {
    final s = (ms / 1000).round();
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return StreamBuilder<Duration>(
      stream: widget.position,
      builder: (_, s) {
        final dur = (widget.duration() ?? Duration.zero).inMilliseconds.toDouble();
        final pos = (s.data ?? Duration.zero).inMilliseconds.toDouble();
        final max = dur > 0 ? dur : 1.0;
        final value = (_drag ?? pos).clamp(0.0, max);
        final label = monoStyle(size: widget.compact ? 10.5 : 12, color: cs.onSurfaceVariant);
        final bar = SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: widget.compact ? 3 : 5,
            activeTrackColor: cs.primary,
            inactiveTrackColor: cs.onSurface.withOpacity(0.14),
            thumbColor: cs.primary,
            overlayShape: SliderComponentShape.noOverlay,
            trackShape: const RoundedRectSliderTrackShape(),
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: widget.compact ? 0 : 7, elevation: 0, pressedElevation: 0),
          ),
          child: Slider(
            value: value,
            max: max,
            onChanged: (v) => setState(() => _drag = v),
            onChangeEnd: (v) {
              widget.onSeek(Duration(milliseconds: v.round()));
              setState(() => _drag = null);
            },
          ),
        );
        if (widget.compact) {
          return Row(children: [
            SizedBox(width: 34, child: Text(_fmt(value), style: label)),
            Expanded(child: SizedBox(height: 18, child: bar)),
            SizedBox(width: 34, child: Text(_fmt(dur), textAlign: TextAlign.right, style: label)),
          ]);
        }
        return Column(children: [
          bar,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(_fmt(value), style: label),
              Text(_fmt(dur), style: label),
            ]),
          ),
        ]);
      },
    );
  }
}

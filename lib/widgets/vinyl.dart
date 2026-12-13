import 'dart:math';
import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';
import 'common.dart';

class Vinyl extends StatefulWidget {
  final String art;
  final double size;
  final bool spinning;
  const Vinyl({super.key, required this.art, required this.size, required this.spinning});

  @override
  State<Vinyl> createState() => _VinylState();
}

class _VinylState extends State<Vinyl> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  late final Animation<double> _speed = _c.drive(Tween(begin: 0, end: 1));
  double _turns = 0;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _rate = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      final dt = (d - _last).inMicroseconds / 1e6;
      _last = d;
      final target = widget.spinning ? 1.0 : 0.0;
      _rate += (target - _rate) * min(1.0, dt * 3.2);
      if (_rate < 0.002 && !widget.spinning) {
        _rate = 0;
      }
      _turns += dt * _rate / 9;
      _c.value = _turns % 1;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final label = s * 0.64;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 34, offset: Offset(0, 16))],
            gradient: const RadialGradient(colors: [Color(0xFF2A2A2E), Color(0xFF111113)], stops: [0.0, 0.7]),
          ),
        ),
        RotationTransition(
          turns: _speed,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(size: Size(s, s), painter: _Grooves()),
            Cover(widget.art, size: label, radius: label / 2),
          ]),
        ),
        Container(
          width: s * 0.1,
          height: s * 0.1,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: const Color(0xFF333338), width: 3),
          ),
        ),
      ]),
    );
  }
}

class _Grooves extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0x14FFFFFF);
    for (var r = size.width * 0.35; r < size.width * 0.495; r += 4.2) {
      canvas.drawCircle(c, r, paint);
    }
    final shine = Paint()
      ..shader = SweepGradient(colors: const [
        Color(0x00FFFFFF),
        Color(0x16FFFFFF),
        Color(0x00FFFFFF),
        Color(0x16FFFFFF),
        Color(0x00FFFFFF),
      ]).createShader(Rect.fromCircle(center: c, radius: size.width / 2));
    canvas.drawCircle(c, size.width / 2, shine);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

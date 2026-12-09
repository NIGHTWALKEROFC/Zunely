import 'package:flutter/material.dart';

class ZunelyLogo extends StatelessWidget {
  final double size;
  final bool tile;
  const ZunelyLogo({super.key, this.size = 84, this.tile = true});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LogoPainter(tile)),
      );
}

class _LogoPainter extends CustomPainter {
  final bool tile;
  const _LogoPainter(this.tile);

  static const _parts = <List<Offset>>[
    [Offset(30, 30), Offset(78, 30), Offset(78, 41), Offset(30, 41)],
    [Offset(30, 67), Offset(78, 67), Offset(78, 78), Offset(30, 78)],
    [Offset(61, 41), Offset(78, 41), Offset(47, 67), Offset(30, 67)],
    [Offset(30, 30), Offset(41, 30), Offset(41, 56), Offset(30, 56)],
    [Offset(67, 52), Offset(78, 52), Offset(78, 78), Offset(67, 78)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 108;
    if (tile) {
      final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.24));
      canvas.drawRRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF22102C), Color(0xFF09090E)],
          ).createShader(Offset.zero & size),
      );
    }
    final path = Path();
    for (final p in _parts) {
      path.moveTo(p.first.dx * k, p.first.dy * k);
      for (final o in p.skip(1)) {
        path.lineTo(o.dx * k, o.dy * k);
      }
      path.close();
    }
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: const [Color(0xFFFF9632), Color(0xFFFF326E)],
        ).createShader(Rect.fromLTWH(30 * k, 30 * k, 48 * k, 48 * k)),
    );
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.tile != tile;
}

void paintZunelyMark(Canvas canvas, Rect rect) {
  canvas.save();
  canvas.translate(rect.left, rect.top);
  const _LogoPainter(false).paint(canvas, rect.size);
  canvas.restore();
}

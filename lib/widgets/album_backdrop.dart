import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/download_service.dart';

class AlbumBackdrop extends StatelessWidget {
  final String art;
  final Widget child;
  final double veil;

  const AlbumBackdrop({super.key, required this.art, required this.child, this.veil = 0.0});

  Widget _image(Color bg) {
    if (art.isEmpty) return ColoredBox(color: bg);
    final local = DownloadService.i.artFor(art);
    final provider = local != null
        ? ResizeImage(FileImage(File(local)), width: 160)
        : ResizeImage(NetworkImage(art), width: 160);
    return Image(
      image: provider,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.low,
      errorBuilder: (_, __, ___) => ColoredBox(color: bg),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = theme.scaffoldBackgroundColor;
    final dark = theme.brightness == Brightness.dark;
    final top = dark ? 0.42 + veil : 0.55 + veil;
    final mid = dark ? 0.72 + veil : 0.80 + veil;
    return Stack(fit: StackFit.expand, children: [
      ColoredBox(color: bg),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 700),
        child: SizedBox.expand(
          key: ValueKey(art),
          child: ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 46, sigmaY: 46, tileMode: TileMode.clamp),
              child: Transform.scale(scale: 1.5, child: _image(bg)),
            ),
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              bg.withOpacity(top.clamp(0.0, 1.0)),
              bg.withOpacity(mid.clamp(0.0, 1.0)),
              bg.withOpacity(0.96),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),
      ),
      child,
    ]);
  }
}

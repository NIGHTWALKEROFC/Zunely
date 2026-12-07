import 'package:flutter/material.dart';
import '../models/track.dart';
import '../screens/collection_screen.dart';
import 'common.dart';

const _pairs = <List<Color>>[
  [Color(0xFFFF6B35), Color(0xFFB4235A)],
  [Color(0xFF1FD6A4), Color(0xFF0B6E8A)],
  [Color(0xFF8B5CF6), Color(0xFF3B1E8F)],
  [Color(0xFFF43F5E), Color(0xFF7A1230)],
  [Color(0xFF38BDF8), Color(0xFF1D4ED8)],
  [Color(0xFFF5B301), Color(0xFFC2410C)],
  [Color(0xFF34D399), Color(0xFF166534)],
  [Color(0xFFEC4899), Color(0xFF6D28D9)],
];

List<Color> gradientFor(int i) => _pairs[i % _pairs.length];

class GradientTile extends StatelessWidget {
  final String title;
  final int index;
  final double? width;
  final double height;
  final IconData icon;
  final VoidCallback onTap;
  const GradientTile({
    super.key,
    required this.title,
    required this.index,
    required this.onTap,
    this.width,
    this.height = 148,
    this.icon = Icons.music_note_rounded,
  });

  @override
  Widget build(BuildContext context) {
    final g = gradientFor(index);
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
          ),
          child: Stack(children: [
            Positioned(
              right: -14,
              bottom: -10,
              child: Transform.rotate(
                angle: 0.35,
                child: Icon(icon, size: height * 0.62, color: Colors.white.withOpacity(0.22)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3, height: 1.1)),
            ),
          ]),
        ),
      ),
    );
  }
}

class MixRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<String> labels;
  final Future<List<Track>> Function(String) loader;
  final String suffix;
  final int offset;
  const MixRow({
    super.key,
    required this.title,
    required this.labels,
    required this.loader,
    this.subtitle,
    this.suffix = 'mix',
    this.offset = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionTitle(title, subtitle: subtitle),
        SizedBox(
          height: 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: labels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => GradientTile(
              title: '${labels[i]} $suffix',
              index: i + offset,
              width: 148,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CollectionScreen(
                    title: '${labels[i]} $suffix',
                    subtitle: 'Made for you',
                    loader: () => loader(labels[i]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

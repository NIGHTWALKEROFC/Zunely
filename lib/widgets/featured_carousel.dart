import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import 'common.dart';

class FeaturedCarousel extends StatefulWidget {
  const FeaturedCarousel({super.key});
  @override
  State<FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<FeaturedCarousel> {
  late final Future<List<Track>> _f = MusicApi.trending();
  final _c = PageController(viewportFraction: 0.88);
  Timer? _t;
  int _i = 0;
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!SettingsService.i.autoSlide || _count < 2 || !_c.hasClients) return;
      final next = (_i + 1) % _count;
      _c.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeInOutCubic);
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
    return FutureBuilder<List<Track>>(
      future: _f,
      builder: (_, s) {
        final all = s.data ?? [];
        if (all.isEmpty) return const SizedBox(height: 8);
        final list = all.take(min(all.length, 8)).toList();
        _count = list.length;
        return Padding(
          padding: const EdgeInsets.only(bottom: 26),
          child: Column(children: [
            SizedBox(
              height: 232,
              child: PageView.builder(
                controller: _c,
                itemCount: list.length,
                onPageChanged: (i) => setState(() => _i = i),
                itemBuilder: (_, i) {
                  final t = list[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: GestureDetector(
                      onTap: () => PlayerService.i.play(list, i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(fit: StackFit.expand, children: [
                          Container(color: cs.surfaceContainerHighest),
                          if (t.art.isNotEmpty)
                            Image.network(t.art,
                                fit: BoxFit.cover, cacheWidth: 900, errorBuilder: (_, __, ___) => const SizedBox()),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x00000000), Color(0xE6000000)],
                                stops: [0.35, 1],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 18,
                            right: 18,
                            bottom: 16,
                            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(20)),
                                    child: Text('TRENDING #${i + 1}',
                                        style: TextStyle(
                                            fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1, color: cs.onPrimary)),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: Colors.white)),
                                  const SizedBox(height: 2),
                                  Text(t.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 14, color: Color(0xCCFFFFFF))),
                                ]),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                                child: Icon(Icons.play_arrow_rounded, size: 30, color: cs.onPrimary),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < list.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _i ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _i ? cs.primary : cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ]),
          ]),
        );
      },
    );
  }
}

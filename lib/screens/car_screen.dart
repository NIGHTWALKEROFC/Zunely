import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import '../services/player_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/keycap.dart';

class CarScreen extends StatefulWidget {
  const CarScreen({super.key});
  @override
  State<CarScreen> createState() => _CarScreenState();
}

class _CarScreenState extends State<CarScreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ps = PlayerService.i;
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0F),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: ps,
          builder: (_, __) {
            final t = ps.current;
            return OrientationBuilder(
              builder: (_, o) {
                final wide = o == Orientation.landscape;
                final art = t == null
                    ? const SizedBox.shrink()
                    : Cover(t.art, size: wide ? MediaQuery.of(context).size.height * 0.6 : MediaQuery.of(context).size.width * 0.62, radius: 28);
                final info = Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t?.title ?? 'Nothing playing',
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.9)),
                  const SizedBox(height: 6),
                  Text(t?.artist ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF9D9D96), fontSize: 18)),
                  const SizedBox(height: 18),
                  Scrubber(position: ps.player.positionStream, duration: () => ps.player.duration, onSeek: ps.player.seek),
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    Keycap(
                      width: 84,
                      height: 84,
                      radius: 26,
                      onTap: () => ps.player.hasPrevious ? ps.player.seekToPrevious() : ps.player.seek(Duration.zero),
                      child: const Icon(Icons.skip_previous_rounded, size: 46),
                    ),
                    StreamBuilder<PlayerState>(
                      stream: ps.player.playerStateStream,
                      builder: (_, s) => Keycap(
                        accent: true,
                        width: 112,
                        height: 112,
                        radius: 34,
                        onTap: ps.toggle,
                        child: Icon(s.data?.playing == true ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 64),
                      ),
                    ),
                    Keycap(
                      width: 84,
                      height: 84,
                      radius: 26,
                      onTap: () => ps.player.hasNext ? ps.player.seekToNext() : null,
                      child: const Icon(Icons.skip_next_rounded, size: 46),
                    ),
                  ]),
                ]);
                return Stack(children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: wide
                        ? Row(children: [Expanded(child: Center(child: art)), const SizedBox(width: 24), Expanded(child: Center(child: info))])
                        : Column(mainAxisAlignment: MainAxisAlignment.center, children: [art, const SizedBox(height: 26), info]),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                      iconSize: 32,
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: cs.onSurfaceVariant),
                    ),
                  ),
                ]);
              },
            );
          },
        ),
      ),
    );
  }
}

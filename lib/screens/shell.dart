import 'package:flutter/material.dart';
import 'dart:async';
import 'package:app_links/app_links.dart';
import '../services/player_service.dart';
import '../services/shared_playlists.dart';
import '../services/settings_service.dart';
import '../services/update_service.dart';
import '../widgets/download_banner.dart';
import '../widgets/mini_player.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'search_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    PlayerService.i.notice.addListener(_notice);
    _links();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppEvents.run(context);
      _offlinePrompt();
    });
  }

  StreamSubscription<Uri>? _linkSub;

  Future<void> _links() async {
    final links = AppLinks();
    try {
      final first = await links.getInitialLink();
      if (first != null) _open(first);
    } catch (_) {}
    _linkSub = links.uriLinkStream.listen(_open);
  }

  void _open(Uri uri) {
    final id = SharedPlaylists.parse(uri.toString());
    if (id != null && mounted) SharedPlaylists.open(context, id);
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    PlayerService.i.notice.removeListener(_notice);
    super.dispose();
  }

  void _notice() {
    final m = PlayerService.i.notice.value;
    if (m == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    PlayerService.i.notice.value = null;
  }

  Future<void> _offlinePrompt() async {
    final s = SettingsService.i;
    if (s.offlinePrompted) return;
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    final on = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) {
        final cs = Theme.of(sheet).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: cs.primary.withOpacity(0.15), shape: BoxShape.circle),
                child: Icon(Icons.offline_pin_rounded, color: cs.primary),
              ),
              const SizedBox(height: 16),
              const Text('Listen offline', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              Text('Save the songs you play on this phone, so they keep playing when you have no internet.',
                  style: TextStyle(color: cs.onSurfaceVariant, height: 1.45)),
              const SizedBox(height: 22),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(sheet, true), child: const Text('Turn on'))),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: TextButton(onPressed: () => Navigator.pop(sheet, false), child: const Text('Not now')),
              ),
            ]),
          ),
        );
      },
    );
    await s.setOfflinePrompted();
    if (on == true) await s.setOfflineMode(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: IndexedStack(index: tab, children: const [HomeScreen(), SearchScreen(), LibraryScreen()]),
        ),
        const DownloadBanner(),
        const MiniPlayer(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.search_rounded), selectedIcon: Icon(Icons.search_rounded), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music_rounded), label: 'Library'),
        ],
      ),
    );
  }
}

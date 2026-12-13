import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../services/download_service.dart';
import '../services/settings_service.dart';
import '../services/update_service.dart';
import '../services/user_service.dart';
import '../widgets/donate_sheet.dart';
import '../widgets/keycap.dart';
import '../widgets/settings_parts.dart';
import 'about_screen.dart';
import 'download_settings_screen.dart';
import 'invite_screen.dart';
import 'history_screen.dart';
import 'settings_pages.dart';
import 'stats_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((p) {
      if (mounted) setState(() => version = '${p.version} (${p.buildNumber})');
    });
  }

  void _go(Widget page) => Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Future<void> _checkUpdate() async {
    final info = await UpdateService.check(fresh: true);
    if (!mounted) return;
    if (info == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("You're on the latest version.")));
    } else {
      showUpdateDialog(context, info);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = UserService.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: StreamBuilder(
        stream: UserService.doc.snapshots(),
        builder: (_, snap) {
          final name = '${snap.data?.data()?['name'] ?? ''}';
          return ListenableBuilder(
            listenable: Listenable.merge([SettingsService.i, DownloadService.i]),
            builder: (_, __) {
              final s = SettingsService.i;
              final groups = <Widget>[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: cs.primary.withOpacity(0.15),
                      backgroundImage: (u.photoURL ?? '').isEmpty ? null : NetworkImage(u.photoURL!),
                      child: (u.photoURL ?? '').isEmpty
                          ? Text((name.isEmpty ? 'L' : name[0]).toUpperCase(), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: cs.primary))
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name.isEmpty ? 'Listener' : name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                        const SizedBox(height: 2),
                        Text(u.email ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                      ]),
                    ),
                  ]),
                ),
                SettingsGroup(title: 'Account', children: [
                  SettingsNavRow(icon: Icons.person_rounded, title: 'Account', subtitle: 'Name, taste, log out', onTap: () => _go(const AccountSettingsScreen())),
                ]),
                SettingsGroup(title: 'Preferences', children: [
                  SettingsNavRow(icon: Icons.palette_rounded, title: 'Appearance', subtitle: 'Theme, accent colour, home', onTap: () => _go(const AppearanceSettingsScreen())),
                  SettingsNavRow(icon: Icons.graphic_eq_rounded, title: 'Playback', subtitle: 'Quality, crossfade, loudness, equalizer', onTap: () => _go(const PlaybackSettingsScreen())),
                  SettingsNavRow(
                    icon: Icons.download_rounded,
                    title: 'Downloads',
                    subtitle: s.offlineMode ? 'Offline mode on' : 'Offline mode off',
                    onTap: () => _go(const DownloadSettingsScreen()),
                  ),
                ]),
                SettingsGroup(title: 'Activity', children: [
                  SettingsNavRow(icon: Icons.history_rounded, title: 'Listening history', subtitle: 'Everything you played', onTap: () => _go(const HistoryScreen())),
                  SettingsNavRow(icon: Icons.bar_chart_rounded, title: 'Listening stats', subtitle: 'Your time and favourites', onTap: () => _go(const StatsScreen())),
                ]),
                SettingsGroup(title: 'Connect', children: [
                  SettingsNavRow(icon: Icons.directions_car_rounded, title: 'Car and Bluetooth', subtitle: 'Auto-play, car mode', onTap: () => _go(const CarSettingsScreen())),
                  SettingsNavRow(icon: Icons.group_add_rounded, title: 'Invite friends', subtitle: 'Share your link and see who joined', onTap: () => _go(const InviteScreen())),
                ]),
                SettingsGroup(title: 'Privacy', children: [
                  SettingsNavRow(icon: Icons.shield_rounded, title: 'Privacy and data', subtitle: 'Clear history, policies', onTap: () => _go(const PrivacySettingsScreen())),
                ]),
                SettingsGroup(title: 'App', children: [
                  SettingsNavRow(icon: Icons.system_update_rounded, title: 'App updates', subtitle: version.isEmpty ? 'Check for a new version' : 'Version $version', onTap: _checkUpdate),
                                  SettingsNavRow(icon: Icons.favorite_rounded, title: 'Support Zunely', subtitle: 'Donate through UPI', onTap: () => showDonateSheet(context)),
                  SettingsNavRow(icon: Icons.info_rounded, title: 'About Zunely', subtitle: 'Developer, credits and contact', onTap: () => _go(const AboutScreen())),
                ]),
              ];
              return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
                for (var i = 0; i < groups.length; i++) EnterStagger(index: i, child: groups[i]),
              ]);
            },
          );
        },
      ),
    );
  }
}

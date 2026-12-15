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
import 'equalizer_screen.dart';
import 'storage_screen.dart';
import 'invite_screen.dart';
import 'history_screen.dart';
import 'settings_pages.dart';
import 'stats_screen.dart';
import '../widgets/toast.dart';

class _Hit {
  final String title;
  final String where;
  final String words;
  final IconData icon;
  final Widget Function() page;
  const _Hit(this.title, this.where, this.words, this.icon, this.page);
}

final List<_Hit> _index = [
  _Hit('Name', 'Account', 'profile username display', Icons.person_rounded, () => const AccountSettingsScreen()),
  _Hit('Email', 'Account', 'mail address google', Icons.person_rounded, () => const AccountSettingsScreen()),
  _Hit('Your taste', 'Account', 'languages genres artists onboarding preferences', Icons.person_rounded, () => const AccountSettingsScreen()),
  _Hit('Log out', 'Account', 'sign out session', Icons.person_rounded, () => const AccountSettingsScreen()),
  _Hit('Delete account', 'Account', 'remove erase data', Icons.person_rounded, () => const AccountSettingsScreen()),
  _Hit('Theme', 'Appearance', 'dark light system mode', Icons.palette_rounded, () => const AppearanceSettingsScreen()),
  _Hit('Accent colour', 'Appearance', 'color colours highlight', Icons.palette_rounded, () => const AppearanceSettingsScreen()),
  _Hit('Time of day mixes', 'Appearance', 'home morning evening night', Icons.palette_rounded, () => const AppearanceSettingsScreen()),
  _Hit('Auto-scroll trending', 'Appearance', 'slide carousel home', Icons.palette_rounded, () => const AppearanceSettingsScreen()),
  _Hit('Audio quality', 'Playback', 'bitrate streaming kbps', Icons.graphic_eq_rounded, () => const PlaybackSettingsScreen()),
  _Hit('Data saver', 'Playback', 'mobile data lower quality', Icons.graphic_eq_rounded, () => const PlaybackSettingsScreen()),
  _Hit('Autoplay', 'Playback', 'similar songs queue end', Icons.graphic_eq_rounded, () => const PlaybackSettingsScreen()),
  _Hit('Crossfade', 'Playback', 'fade between songs gapless', Icons.graphic_eq_rounded, () => const PlaybackSettingsScreen()),
  _Hit('Loudness boost', 'Playback', 'volume louder gain', Icons.graphic_eq_rounded, () => const PlaybackSettingsScreen()),
  _Hit('Equalizer', 'Playback', 'bass treble eq sound', Icons.graphic_eq_rounded, () => const EqualizerScreen()),
  _Hit('Offline mode', 'Downloads', 'save played songs cache', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Keep liked songs', 'Downloads', 'favourites smart download', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Keep my playlists', 'Downloads', 'smart download offline', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Download over Wi-Fi only', 'Downloads', 'network mobile data wifi', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Big downloads only on charger', 'Downloads', 'battery charging power', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Keep long downloads running', 'Downloads', 'background battery optimisation restriction', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Remove songs not played in 60 days', 'Downloads', 'cleanup old delete automatic', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Download quality', 'Downloads', 'bitrate size kbps', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Ask before downloading', 'Downloads', 'confirm prompt', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Storage limit', 'Downloads', 'space size gb mb', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Storage', 'Downloads', 'space used cache clean up temporary files', Icons.download_rounded, () => const StorageScreen()),
  _Hit('Delete all downloads', 'Downloads', 'remove clear', Icons.download_rounded, () => const DownloadSettingsScreen()),
  _Hit('Play when a car or Bluetooth device connects', 'Car and Bluetooth', 'auto play headphones earbuds', Icons.directions_car_rounded, () => const CarSettingsScreen()),
  _Hit('Pause when it disconnects', 'Car and Bluetooth', 'stop bluetooth', Icons.directions_car_rounded, () => const CarSettingsScreen()),
  _Hit('Car mode', 'Car and Bluetooth', 'driving large controls', Icons.directions_car_rounded, () => const CarSettingsScreen()),
  _Hit('Invite friends', 'Connect', 'referral code link share', Icons.group_add_rounded, () => const InviteScreen()),
  _Hit('Listening history', 'Activity', 'recent played songs', Icons.history_rounded, () => const HistoryScreen()),
  _Hit('Listening stats', 'Activity', 'time favourite top', Icons.bar_chart_rounded, () => const StatsScreen()),
  _Hit('Clear listening history', 'Privacy and data', 'delete stats taste', Icons.shield_rounded, () => const PrivacySettingsScreen()),
  _Hit('Clear search history', 'Privacy and data', 'recent searches', Icons.shield_rounded, () => const PrivacySettingsScreen()),
  _Hit('Privacy policy', 'Privacy and data', 'terms copyright legal', Icons.shield_rounded, () => const PrivacySettingsScreen()),
  _Hit('Terms of use', 'Privacy and data', 'legal policy', Icons.shield_rounded, () => const PrivacySettingsScreen()),
  _Hit('Copyright policy', 'Privacy and data', 'legal dmca', Icons.shield_rounded, () => const PrivacySettingsScreen()),
  _Hit('About Zunely', 'App', 'developer credits contact version', Icons.info_rounded, () => const AboutScreen()),
];

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String version = '';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<_Hit> _hits(String q) {
    final words = q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return [
      for (final h in _index)
        if (words.every((w) => '${h.title} ${h.where} ${h.words}'.toLowerCase().contains(w))) h,
    ];
  }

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
      ScaffoldMessenger.of(context).toast(const SnackBar(content: Text("You're on the latest version.")));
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
              final query = _search.text.trim();
              final field = Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search settings',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
              );
              if (query.isNotEmpty) {
                final hits = _hits(query);
                return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
                  field,
                  if (hits.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Nothing matches "$query".', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                    )
                  else
                    SettingsGroup(children: [
                      for (final h in hits) SettingsNavRow(icon: h.icon, title: h.title, subtitle: h.where, onTap: () => _go(h.page())),
                    ]),
                ]);
              }
              return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
                field,
                for (var i = 0; i < groups.length; i++) EnterStagger(index: i, child: groups[i]),
              ]);
            },
          );
        },
      ),
    );
  }
}

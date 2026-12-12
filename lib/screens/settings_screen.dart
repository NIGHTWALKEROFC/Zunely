import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../services/history_service.dart';
import '../services/stats_service.dart';
import '../services/taste_service.dart';
import '../services/settings_service.dart';
import '../services/update_service.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/donate_sheet.dart';
import '../widgets/choice_sheet.dart';
import '../widgets/settings_parts.dart';
import '../widgets/track_actions.dart';
import 'about_screen.dart';
import 'download_settings_screen.dart';
import 'equalizer_screen.dart';
import 'onboarding_screen.dart';
import 'history_screen.dart';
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

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _editName(String current) async {
    final name = await askName(context, title: 'Your name', initial: current, hint: 'Name', action: 'Save');
    if (name != null) await UserService.doc.update({'name': name});
  }

  Future<void> _checkUpdate() async {
    final info = await UpdateService.check();
    if (!mounted) return;
    if (info == null) {
      _snack("You're on the latest version.");
    } else {
      showUpdateDialog(context, info);
    }
  }

  Future<void> _signOut() async {
    final ok = await _confirm('Sign out?', 'Your data stays saved. Sign back in anytime to pick up where you left off.', 'Sign out');
    if (ok != true) return;
    await AuthService.signOut();
    if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  Future<void> _delete() async {
    final ok = await _confirm(
        'Delete account?',
        'This removes your profile, liked songs, playlists and backup from Zunely, and clears what this account saved on this phone. It cannot be undone. You will be asked to confirm with Google.',
        'Delete');
    if (ok != true) return;
    try {
      final done = await AuthService.deleteAccount();
      if (done && mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (_) {
      _snack('Could not delete the account. Try again.');
    }
  }

  Future<bool?> _confirm(String title, String body, String action) => showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(action)),
          ],
        ),
      );

  void _pickQuality() {
    final s = SettingsService.i;
    showChoiceSheet(
      context,
      title: 'Audio quality',
      labels: SettingsService.qualityNames,
      hints: [for (var i = 0; i < SettingsService.qualityNames.length; i++) i == 0 ? 'Matches your connection' : '${SettingsService.qualityRates[i]} kbps'],
      selected: s.quality,
      onPick: s.setQuality,
    );
  }

  void _pickCrossfade() {
    final s = SettingsService.i;
    showChoiceSheet(
      context,
      title: 'Crossfade',
      labels: const ['Off', '3 seconds', '6 seconds', '9 seconds', '12 seconds'],
      selected: s.crossfade ~/ 3,
      onPick: (i) => s.setCrossfade(i * 3),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final u = UserService.user;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings', style: TextStyle(fontSize: 18))),
      body: StreamBuilder(
        stream: UserService.doc.snapshots(),
        builder: (_, snap) {
          final m = snap.data?.data() ?? {};
          final name = '${m['name'] ?? ''}';
          return ListenableBuilder(
            listenable: Listenable.merge([SettingsService.i, DownloadService.i, ThemeController.i]),
            builder: (_, __) {
              final s = SettingsService.i;
              return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                InkWell(
                  onTap: () => _editName(name),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: cs.surfaceContainerHighest,
                        backgroundImage: (u.photoURL ?? '').isEmpty ? null : NetworkImage(u.photoURL!),
                        child: (u.photoURL ?? '').isEmpty ? const Icon(Icons.person_rounded) : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name.isEmpty ? 'Listener' : name,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(u.email ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                        ]),
                      ),
                      Icon(Icons.edit_outlined, size: 20, color: cs.onSurfaceVariant),
                    ]),
                  ),
                ),
                const SettingsHeader('Account'),
                SettingsRow('Your taste',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingScreen(editing: true)))),
                SettingsRow('Listening history',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen()))),
                SettingsRow('Listening stats',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StatsScreen()))),
                const SettingsHeader('Playback'),
                SettingsRow('Audio quality', value: SettingsService.qualityNames[s.quality], onTap: _pickQuality),
                SettingsSwitch('Data saver', s.dataSaver, s.setDataSaver, hint: 'Lower quality on mobile data'),
                SettingsSwitch('Autoplay', s.autoplay, s.setAutoplay, hint: 'Keep playing similar songs'),
                SettingsSwitch('Skip silence', s.skipSilence, (v) async {
                  await s.setSkipSilence(v);
                  PlayerService.i.applySettings();
                }),
                SettingsRow('Crossfade', value: s.crossfade == 0 ? 'Off' : '${s.crossfade} s', onTap: _pickCrossfade),
                SettingsRow('Equalizer',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EqualizerScreen()))),
                const SettingsHeader('Downloads'),
                SettingsRow(
                  'Download settings',
                  value: s.offlineMode ? 'Offline mode on' : 'Offline mode off',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadSettingsScreen())),
                ),
                const SettingsHeader('Home'),
                SettingsSwitch('Time of day mixes', s.timeMixes, s.setTimeMixes),
                SettingsSwitch('Auto-scroll trending', s.autoSlide, s.setAutoSlide),
                const SettingsHeader('Appearance'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                      ButtonSegment(value: ThemeMode.system, label: Text('System')),
                    ],
                    selected: {ThemeController.i.mode},
                    onSelectionChanged: (x) => ThemeController.i.set(x.first),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                  child: Row(children: [
                    for (var i = 0; i < accents.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: GestureDetector(
                          onTap: () => ThemeController.i.setAccent(i),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: accents.values.elementAt(i),
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: ThemeController.i.accentIndex == i ? cs.onSurface : Colors.transparent, width: 2.2),
                            ),
                            child: ThemeController.i.accentIndex == i
                                ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                                : null,
                          ),
                        ),
                      ),
                  ]),
                ),
                const SettingsHeader('Privacy'),
                SettingsRow('Clear listening history', onTap: () async {
                  await RecentStore.clear();
                  await StatsStore.clear();
                  await HistoryService.clear();
                  await TasteService.i.clear();
                  _snack('Listening history cleared');
                }),
                SettingsRow('Clear search history', onTap: () async {
                  await SearchHistory.clear();
                  _snack('Search history cleared');
                }),
                const SettingsHeader('About'),
                SettingsRow('Check for updates', value: version, onTap: _checkUpdate),
                SettingsRow('Donate', onTap: () => showDonateSheet(context)),
                SettingsRow('About Zunely',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()))),
                const SizedBox(height: 14),
                SettingsRow('Log out', onTap: _signOut),
                SettingsRow('Delete account', color: cs.error, onTap: _delete),
              ]);
            },
          );
        },
      ),
    );
  }
}

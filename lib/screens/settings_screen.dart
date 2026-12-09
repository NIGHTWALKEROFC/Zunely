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
import '../widgets/track_actions.dart';
import 'about_screen.dart';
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

  Future<void> _deleteDownloads() async {
    final ok = await _confirm('Delete all downloads?', 'Downloaded songs will be removed from this phone.', 'Delete');
    if (ok == true) {
      await DownloadService.i.removeAll();
      _snack('Downloads deleted');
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
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListenableBuilder(
          listenable: SettingsService.i,
          builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Audio quality', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
            for (var i = 0; i < SettingsService.qualityNames.length; i++)
              ListTile(
                title: Text(SettingsService.qualityNames[i], style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(i == 0 ? 'Matches your connection' : '${SettingsService.qualityRates[i]} kbps'),
                trailing: SettingsService.i.quality == i
                    ? Icon(Icons.check_circle_rounded, color: Theme.of(context).colorScheme.primary)
                    : null,
                onTap: () async {
                  await SettingsService.i.setQuality(i);
                  if (sheet.mounted) Navigator.pop(sheet);
                },
              ),
          ]),
        ),
      ),
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
        child: Text(t.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );

  Widget _card(List<Widget> children) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(20), child: Column(children: children)),
    );
  }

  Widget _icon(IconData i, Color c) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: c.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
        child: Icon(i, color: c, size: 21),
      );

  Widget _tile(IconData i, String t, {String? sub, VoidCallback? onTap, Color? color, Widget? trailing}) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.primary;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: _icon(i, c),
      title: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
      subtitle: sub == null || sub.isEmpty ? null : Text(sub),
      trailing: trailing ?? (onTap == null ? null : Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant)),
      onTap: onTap,
    );
  }

  Widget _switch(IconData i, String t, String sub, bool v, ValueChanged<bool> on) {
    final cs = Theme.of(context).colorScheme;
    return SwitchListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
      secondary: _icon(i, cs.primary),
      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: sub.isEmpty ? null : Text(sub),
      value: v,
      onChanged: on,
    );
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
          final m = snap.data?.data() ?? {};
          final name = '${m['name'] ?? ''}';
          return ListenableBuilder(
            listenable: Listenable.merge([SettingsService.i, DownloadService.i, ThemeController.i]),
            builder: (_, __) {
              final s = SettingsService.i;
              final ds = DownloadService.i;
              return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [cs.primary.withOpacity(0.3), cs.surface],
                    ),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: cs.surfaceContainerHighest,
                      backgroundImage: (u.photoURL ?? '').isEmpty ? null : NetworkImage(u.photoURL!),
                      child: (u.photoURL ?? '').isEmpty ? const Icon(Icons.person_rounded, size: 28) : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name.isEmpty ? 'Listener' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                        const SizedBox(height: 2),
                        Text(u.email ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                      ]),
                    ),
                    IconButton(onPressed: () => _editName(name), icon: const Icon(Icons.edit_outlined)),
                  ]),
                ),
                _head('Account'),
                _card([
                  _tile(Icons.tune_rounded, 'Your taste',
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => const OnboardingScreen(editing: true)))),
                  _tile(Icons.history_rounded, 'Listening history',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen()))),
                  _tile(Icons.insights_rounded, 'Listening stats',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StatsScreen()))),
                ]),
                _head('Playback'),
                _card([
                  _tile(Icons.graphic_eq_rounded, 'Audio quality',
                      sub: s.quality == 0 ? 'Auto' : SettingsService.qualityNames[s.quality], onTap: _pickQuality),
                  _switch(Icons.all_inclusive_rounded, 'Autoplay', 'Keep playing similar songs', s.autoplay, s.setAutoplay),
                  _switch(Icons.fast_forward_rounded, 'Skip silence', '', s.skipSilence, (v) async {
                    await s.setSkipSilence(v);
                    PlayerService.i.applySettings();
                  }),
                  _tile(Icons.equalizer_rounded, 'Equalizer',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EqualizerScreen()))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Expanded(child: Text('Crossfade', style: TextStyle(fontWeight: FontWeight.w700))),
                        Text(s.crossfade == 0 ? 'Off' : '${s.crossfade} s', style: TextStyle(color: cs.onSurfaceVariant)),
                      ]),
                      Slider(
                        value: s.crossfade.toDouble(),
                        min: 0,
                        max: 12,
                        divisions: 12,
                        onChanged: (v) => s.setCrossfade(v.round()),
                      ),
                    ]),
                  ),
                ]),
                _head('Downloads'),
                _card([
                  _switch(Icons.offline_pin_rounded, 'Offline mode', 'Save songs you play to this device', s.offlineMode,
                      s.setOfflineMode),
                  _switch(Icons.favorite_border_rounded, 'Keep liked songs', 'Always available offline', s.keepLiked,
                      s.setKeepLiked),
                  _switch(Icons.queue_music_rounded, 'Keep playlists', 'Always available offline', s.keepPlaylists,
                      s.setKeepPlaylists),
                  _switch(Icons.wifi_rounded, 'Wi-Fi only', 'Download only on Wi-Fi', s.wifiOnly, s.setWifiOnly),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Expanded(child: Text('Storage limit', style: TextStyle(fontWeight: FontWeight.w700))),
                        Text(s.storageLimitMb >= 1024 ? '${(s.storageLimitMb / 1024).toStringAsFixed(1)} GB' : '${s.storageLimitMb} MB',
                            style: TextStyle(color: cs.onSurfaceVariant)),
                      ]),
                      Slider(
                        value: s.storageLimitMb.clamp(256, 8192).toDouble(),
                        min: 256,
                        max: 8192,
                        divisions: 31,
                        onChanged: (v) => s.setStorageLimit(((v / 256).round() * 256)),
                      ),
                    ]),
                  ),
                  _tile(Icons.delete_sweep_outlined, 'Delete downloads',
                      sub: '${ds.tracks.length} songs, ${(ds.totalBytes / 1048576).toStringAsFixed(0)} MB',
                      onTap: ds.tracks.isEmpty ? null : _deleteDownloads),
                ]),
                _head('Appearance'),
                _card([
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                          ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                          ButtonSegment(value: ThemeMode.system, label: Text('System')),
                        ],
                        selected: {ThemeController.i.mode},
                        onSelectionChanged: (x) => ThemeController.i.set(x.first),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                    child: Row(children: [
                      for (var i = 0; i < accents.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: GestureDetector(
                            onTap: () => ThemeController.i.setAccent(i),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: accents.values.elementAt(i),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: ThemeController.i.accentIndex == i ? cs.onSurface : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                              child: ThemeController.i.accentIndex == i
                                  ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
                                  : null,
                            ),
                          ),
                        ),
                    ]),
                  ),
                  _switch(Icons.view_carousel_rounded, 'Auto-scroll trending', '', s.autoSlide, s.setAutoSlide),
                  _switch(Icons.wb_twilight_rounded, 'Time of day mixes', 'Calm mornings, energetic afternoons, relaxed nights', s.timeMixes, s.setTimeMixes),
                ]),
                _head('Privacy'),
                _card([
                  _tile(Icons.history_rounded, 'Clear listening history', onTap: () async {
                    await RecentStore.clear();
                    await StatsStore.clear();
                    await HistoryService.clear();
                    await TasteService.i.clear();
                    _snack('Listening history cleared');
                  }),
                  _tile(Icons.search_off_rounded, 'Clear search history', onTap: () async {
                    await SearchHistory.clear();
                    _snack('Search history cleared');
                  }),
                ]),
                _head('More'),
                _card([
                  _tile(Icons.system_update_alt_rounded, 'Check for updates', sub: version, onTap: _checkUpdate),
                  _tile(Icons.favorite_rounded, 'Donate', color: const Color(0xFFF43F5E), onTap: () => showDonateSheet(context)),
                  _tile(Icons.info_outline_rounded, 'About',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()))),
                ]),
                _head('Account'),
                _card([
                  _tile(Icons.logout_rounded, 'Sign out', onTap: _signOut),
                  _tile(Icons.delete_outline_rounded, 'Delete account', color: cs.error, onTap: _delete),
                ]),
              ]);
            },
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../services/settings_service.dart';
import '../services/update_service.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/donate_sheet.dart';
import 'about_screen.dart';
import 'equalizer_screen.dart';
import 'onboarding_screen.dart';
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
    final c = TextEditingController(text: current);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Display name'),
        content: TextField(controller: c, textCapitalization: TextCapitalization.words, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && c.text.trim().isNotEmpty) {
      await UserService.doc.update({'name': c.text.trim()});
    }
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
    final ok = await _confirm('Sign out?', 'You can sign back in with Google anytime.', 'Sign out');
    if (ok != true) return;
    await AuthService.signOut();
    if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
  }

  Future<void> _delete() async {
    final ok = await _confirm(
        'Delete account?',
        'This removes your profile, taste, liked songs and playlists from Zunely. It cannot be undone. You will be asked to confirm with Google.',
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
                child: Text('Streaming quality', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
            ),
            for (var i = 0; i < SettingsService.qualityNames.length; i++)
              ListTile(
                title: Text(SettingsService.qualityNames[i], style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${SettingsService.qualityRates[i]} kbps'),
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
      subtitle: Text(sub),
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
          final genres = List<String>.from(m['genres'] ?? []);
          final languages = List<String>.from(m['languages'] ?? []);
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
                      colors: [cs.primary.withOpacity(0.32), cs.surface],
                    ),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Row(children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: cs.surfaceContainerHighest,
                      backgroundImage: (u.photoURL ?? '').isEmpty ? null : NetworkImage(u.photoURL!),
                      child: (u.photoURL ?? '').isEmpty ? const Icon(Icons.person_rounded, size: 30) : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name.isEmpty ? 'Listener' : name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                        const SizedBox(height: 2),
                        Text(u.email ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                      ]),
                    ),
                    IconButton(onPressed: () => _editName(name), icon: const Icon(Icons.edit_rounded)),
                  ]),
                ),
                _head('Account'),
                _card([
                  _tile(Icons.tune_rounded, 'Your music taste',
                      sub: genres.isEmpty && languages.isEmpty
                          ? 'Not set'
                          : [...languages.take(2), ...genres.take(3)].join(', '),
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => const OnboardingScreen(editing: true)))),
                  _tile(Icons.insights_rounded, 'Listening stats',
                      sub: 'Your top artists and songs',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StatsScreen()))),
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
                          ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
                          ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                          ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                        ],
                        selected: {ThemeController.i.mode},
                        onSelectionChanged: (x) => ThemeController.i.set(x.first),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Accent colour', style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      Row(children: [
                        for (var i = 0; i < accents.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: GestureDetector(
                              onTap: () => ThemeController.i.setAccent(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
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
                    ]),
                  ),
                ]),
                _head('Home'),
                _card([
                  _switch(Icons.view_carousel_rounded, 'Auto-slide featured songs', 'Rotate the trending carousel on Home',
                      s.autoSlide, s.setAutoSlide),
                ]),
                _head('Playback'),
                _card([
                  _tile(Icons.graphic_eq_rounded, 'Streaming quality',
                      sub: '${SettingsService.qualityNames[s.quality]} · ${s.bitrate} kbps', onTap: _pickQuality),
                  _switch(Icons.all_inclusive_rounded, 'Autoplay similar songs', 'Keep the music going when your queue ends',
                      s.autoplay, s.setAutoplay),
                  _switch(Icons.fast_forward_rounded, 'Skip silence', 'Jump over quiet gaps in songs', s.skipSilence,
                      (v) async {
                    await s.setSkipSilence(v);
                    PlayerService.i.applySettings();
                  }),
                  _tile(Icons.equalizer_rounded, 'Equalizer',
                      sub: s.eqEnabled ? 'On' : 'Off',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EqualizerScreen()))),
                ]),
                _head('Sources'),
                _card([
                  _switch(Icons.library_music_rounded, 'JioSaavn', 'Hindi, Malayalam, Tamil and 15+ languages', s.useSaavn,
                      s.setUseSaavn),
                  _switch(Icons.play_circle_rounded, 'YouTube', 'Search fallback and music videos', s.useYoutube,
                      s.setUseYoutube),
                  _tile(Icons.lock_open_rounded, 'Open catalogues', sub: 'Audius, Jamendo and Openverse are always on'),
                ]),
                _head('Storage'),
                _card([
                  _tile(Icons.download_done_rounded, 'Delete all downloads',
                      sub: '${ds.tracks.length} songs · ${(ds.totalBytes / 1048576).toStringAsFixed(1)} MB',
                      onTap: ds.tracks.isEmpty ? null : _deleteDownloads),
                  _tile(Icons.history_rounded, 'Clear listening history', onTap: () async {
                    await RecentStore.clear();
                    _snack('Listening history cleared');
                  }),
                  _tile(Icons.search_off_rounded, 'Clear search history', onTap: () async {
                    await SearchHistory.clear();
                    _snack('Search history cleared');
                  }),
                ]),
                _head('App'),
                _card([
                  _tile(Icons.system_update_alt_rounded, 'Check for updates', sub: 'Version $version', onTap: _checkUpdate),
                  _tile(Icons.favorite_rounded, 'Support Zunely',
                      sub: 'Donate with UPI', color: const Color(0xFFF43F5E), onTap: () => showDonateSheet(context)),
                  _tile(Icons.info_rounded, 'About', sub: 'Developer, links and legal',
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()))),
                ]),
                _head('Session'),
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

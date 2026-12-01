import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/config.dart';
import '../core/legal_text.dart';
import '../services/update_service.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import 'legal_screen.dart';
import 'onboarding_screen.dart';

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

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  void _legal(String title, String body) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen(title: title, body: body)));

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
    final messenger = ScaffoldMessenger.of(context);
    final info = await UpdateService.check();
    if (!mounted) return;
    if (info == null) {
      messenger.showSnackBar(const SnackBar(content: Text("You're on the latest version.")));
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
    final ok = await _confirm('Delete account?',
        'This removes your profile, taste and liked songs from Zunely. It cannot be undone. You will be asked to confirm with Google.',
        'Delete');
    if (ok != true) return;
    try {
      final done = await AuthService.deleteAccount();
      if (done && mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not delete the account. Try again.')));
      }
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

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 6),
        child: Text(t.toUpperCase(),
            style: TextStyle(fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );

  Widget _tile(IconData i, String t, {String? sub, VoidCallback? onTap, Color? color}) => ListTile(
        leading: Icon(i, color: color),
        title: Text(t, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        subtitle: sub == null ? null : Text(sub),
        onTap: onTap,
      );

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
          return ListView(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Row(children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: cs.surfaceContainerHighest,
                  backgroundImage: (u.photoURL ?? '').isEmpty ? null : NetworkImage(u.photoURL!),
                  child: (u.photoURL ?? '').isEmpty ? const Icon(Icons.person) : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name.isEmpty ? 'Listener' : name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text(u.email ?? '', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                  ]),
                ),
              ]),
            ),
            _head('Account'),
            _tile(Icons.badge_outlined, 'Display name', sub: name, onTap: () => _editName(name)),
            _tile(Icons.tune, 'Your music taste',
                sub: genres.isEmpty ? 'Not set' : genres.take(4).join(', '),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingScreen(editing: true)))),
            _head('Appearance'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ListenableBuilder(
                listenable: ThemeController.i,
                builder: (_, __) => SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
                    ButtonSegment(value: ThemeMode.system, label: Text('System')),
                  ],
                  selected: {ThemeController.i.mode},
                  onSelectionChanged: (s) => ThemeController.i.set(s.first),
                ),
              ),
            ),
            _head('App'),
            _tile(Icons.system_update_alt, 'Check for updates', sub: 'Version $version', onTap: _checkUpdate),
            _head('About'),
            _tile(Icons.person_outline, 'Built by ${Config.creator}', sub: 'Instagram: @mohd.rinshann', onTap: () => _open(Config.instagramMain)),
            _tile(Icons.person_outline, 'Personal account', sub: 'Instagram: @rinsh.aannn', onTap: () => _open(Config.instagramPersonal)),
            _head('Legal'),
            _tile(Icons.privacy_tip_outlined, 'Privacy policy', onTap: () => _legal('Privacy policy', Legal.privacy)),
            _tile(Icons.description_outlined, 'Terms of use', onTap: () => _legal('Terms of use', Legal.terms)),
            _tile(Icons.info_outline, 'Disclaimer', onTap: () => _legal('Disclaimer', Legal.disclaimer)),
            _head('Session'),
            _tile(Icons.logout, 'Sign out', onTap: _signOut),
            _tile(Icons.delete_outline, 'Delete account', color: cs.error, onTap: _delete),
            const SizedBox(height: 30),
          ]);
        },
      ),
    );
  }
}

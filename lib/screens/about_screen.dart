import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/config.dart';
import '../core/legal_text.dart';
import '../widgets/donate_sheet.dart';
import '../widgets/logo.dart';
import 'legal_screen.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});
  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String version = '';
  String site = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((p) {
      if (mounted) setState(() => version = p.version);
    });
    FirebaseFirestore.instance.doc('config/site').get().then((d) {
      final u = '${d.data()?['websiteUrl'] ?? ''}';
      if (mounted && u.startsWith('https://')) setState(() => site = u);
    }).catchError((_) {});
  }

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  Widget _link(IconData icon, String label, String url, {bool primary = false}) {
    final style = ButtonStyle(
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 14, horizontal: 10)),
      minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
    );
    final child = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    return Expanded(
      child: primary
          ? FilledButton.icon(onPressed: () => _open(url), style: style, icon: Icon(icon, size: 19), label: child)
          : OutlinedButton.icon(onPressed: () => _open(url), style: style, icon: Icon(icon, size: 19), label: child),
    );
  }

  Widget _row(IconData icon, String title, VoidCallback onTap, {Color? tint}) {
    final cs = Theme.of(context).colorScheme;
    final c = tint ?? cs.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: c, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ]),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(20), child: Column(children: children)),
    );
  }

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 10),
        child: Text(t.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: Column(children: [
            const ZunelyLogo(size: 92),
            const SizedBox(height: 14),
            const Text(Config.appName, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -1)),
            const SizedBox(height: 2),
            Text(version.isEmpty ? '' : 'Version $version', style: TextStyle(color: cs.onSurfaceVariant)),
          ]),
        ),
        _head('Developer'),
        _card([
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Row(children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: cs.primary.withOpacity(0.16),
                child: Text('MR', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: cs.primary)),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(Config.creator, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  SizedBox(height: 2),
                  Text('Designer and developer', style: TextStyle(fontSize: 13)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(children: [
              _link(Icons.language_rounded, 'Website', Config.developerSite, primary: true),
              const SizedBox(width: 10),
              _link(Icons.camera_alt_outlined, 'Instagram', Config.instagramMain),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Row(children: [
              _link(Icons.person_outline_rounded, 'Personal', Config.instagramPersonal),
              if (site.isNotEmpty) ...[
                const SizedBox(width: 10),
                _link(Icons.public_rounded, 'Zunely site', site),
              ],
            ]),
          ),
        ]),
        _head('Support'),
        _card([
          _row(Icons.favorite_rounded, 'Donate', () => showDonateSheet(context), tint: const Color(0xFFF43F5E)),
        ]),
        _head('Legal'),
        _card([
          _row(Icons.privacy_tip_outlined, 'Privacy policy',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(title: 'Privacy policy', body: Legal.privacy)))),
          _row(Icons.description_outlined, 'Terms of use',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(title: 'Terms of use', body: Legal.terms)))),
          _row(Icons.info_outline_rounded, 'Disclaimer',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(title: 'Disclaimer', body: Legal.disclaimer)))),
        ]),
      ]),
    );
  }
}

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
      if (mounted) setState(() => version = '${p.version} (${p.buildNumber})');
    });
    FirebaseFirestore.instance.doc('config/site').get().then((d) {
      final u = '${d.data()?['websiteUrl'] ?? ''}';
      if (mounted && u.startsWith('https://')) setState(() => site = u);
    }).catchError((_) {});
  }

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  Widget _row(IconData icon, String title, String sub, VoidCallback onTap, {Color? tint}) {
    final cs = Theme.of(context).colorScheme;
    final c = tint ?? cs.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: c.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: c, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              if (sub.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(sub, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                ),
            ]),
          ),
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: cs.primary.withOpacity(0.16),
                child: Text('MR', style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary)),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(Config.creator, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  SizedBox(height: 2),
                  Text('Designer and developer of Zunely', style: TextStyle(fontSize: 13)),
                ]),
              ),
            ]),
          ),
          _row(Icons.language_rounded, 'Developer website', 'nightwalker0.blogspot.com', () => _open(Config.developerSite)),
          _row(Icons.camera_alt_rounded, 'Instagram', '@mohd.rinshann', () => _open(Config.instagramMain)),
          _row(Icons.person_rounded, 'Personal Instagram', '@rinsh.aannn', () => _open(Config.instagramPersonal)),
          if (site.isNotEmpty) _row(Icons.public_rounded, 'Zunely website', site.replaceFirst('https://', ''), () => _open(site)),
        ]),
        _head('Support'),
        _card([
          _row(Icons.favorite_rounded, 'Donate', 'Support Zunely with UPI', () => showDonateSheet(context),
              tint: const Color(0xFFF43F5E)),
        ]),
        _head('Legal'),
        _card([
          _row(Icons.privacy_tip_outlined, 'Privacy policy', '',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(title: 'Privacy policy', body: Legal.privacy)))),
          _row(Icons.description_outlined, 'Terms of use', '',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(title: 'Terms of use', body: Legal.terms)))),
          _row(Icons.info_outline_rounded, 'Disclaimer', '',
              () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(title: 'Disclaimer', body: Legal.disclaimer)))),
        ]),
      ]),
    );
  }
}

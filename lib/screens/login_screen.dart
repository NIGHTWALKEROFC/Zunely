import 'package:flutter/material.dart';
import '../core/config.dart';
import '../services/user_service.dart';
import '../core/legal_text.dart';
import 'legal_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool busy = false;

  Future<void> _google() async {
    setState(() => busy = true);
    try {
      await AuthService.signInWithGoogle();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not sign in. Check your connection and try again.')));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Spacer(flex: 3),
            Row(children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text('REC', style: TextStyle(fontSize: 11, letterSpacing: 2, color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 14),
            const Text('Zunely', style: TextStyle(fontSize: 54, fontWeight: FontWeight.w800, letterSpacing: -2, height: 1)),
            const SizedBox(height: 12),
            Text('Music for whatever you\'re in the mood for. Free, no ads, no fuss.',
                style: TextStyle(fontSize: 16, height: 1.4, color: cs.onSurfaceVariant)),
            const Spacer(flex: 4),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : _google,
                icon: busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.login, size: 20),
                label: const Text('Continue with Google', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Wrap(alignment: WrapAlignment.center, children: [
                Text('By continuing you accept the ', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                _link(context, 'Terms', 'Terms of use', Legal.terms),
                Text(' and ', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                _link(context, 'Privacy Policy', 'Privacy policy', Legal.privacy),
              ]),
            ),
            const SizedBox(height: 22),
            Center(child: Text('Built by ${Config.creator}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
            const SizedBox(height: 14),
          ]),
        ),
      ),
    );
  }

  Widget _link(BuildContext c, String label, String title, String body) => GestureDetector(
        onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => LegalScreen(title: title, body: body))),
        child: Text(label, style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.primary, fontWeight: FontWeight.w600)),
      );
}

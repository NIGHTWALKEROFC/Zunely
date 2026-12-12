import 'dart:math';
import 'package:flutter/material.dart';
import '../core/config.dart';
import '../core/legal_text.dart';
import '../services/user_service.dart';
import '../widgets/logo.dart';
import 'legal_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  bool busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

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

  Widget _feature(ColorScheme cs, IconData icon, String title, String sub) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: cs.primary.withOpacity(0.14), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: cs.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 1),
              Text(sub, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ]),
          ),
        ]),
      );

  Widget _link(BuildContext c, String label, String title, String body) => GestureDetector(
        onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => LegalScreen(title: title, body: body))),
        child: Text(label, style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.primary, fontWeight: FontWeight.w700)),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return Scaffold(
      body: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value * 2 * pi;
          return Stack(children: [
            Positioned(
              top: -120 + 30 * sin(t),
              right: -90 + 30 * cos(t),
              child: Container(
                width: 360,
                height: 360,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [cs.primary.withOpacity(0.34), cs.primary.withOpacity(0)]),
                ),
              ),
            ),
            Positioned(
              top: 220 + 24 * cos(t),
              left: -140 + 24 * sin(t),
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [const Color(0xFFFF326E).withOpacity(0.16), bg.withOpacity(0)]),
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (_, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const SizedBox(height: 56),
                        Transform.rotate(angle: 0.04 * sin(t), child: const ZunelyLogo(size: 84)),
                        const SizedBox(height: 22),
                        const Text('Zunely', style: TextStyle(fontSize: 52, fontWeight: FontWeight.w800, letterSpacing: -2, height: 1)),
                        const SizedBox(height: 12),
                        Text('Music for whatever you are in the mood for.',
                            style: TextStyle(fontSize: 17, height: 1.35, color: cs.onSurfaceVariant)),
                        const SizedBox(height: 40),
                        _feature(cs, Icons.auto_awesome_rounded, 'Made for you', 'Mixes that learn what you love'),
                        _feature(cs, Icons.lyrics_outlined, 'Lyrics that follow along', 'Sing with every line'),
                        _feature(cs, Icons.offline_pin_rounded, 'Listen offline', 'Your music, even without internet'),
                        _feature(cs, Icons.favorite_border_rounded, 'Free, no ads', 'Just music'),
                        const SizedBox(height: 36),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: FilledButton.icon(
                            onPressed: busy ? null : _google,
                            icon: busy
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Icon(Icons.login_rounded, size: 20),
                            label: const Text('Continue with Google', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: Wrap(alignment: WrapAlignment.center, children: [
                            Text('By continuing you accept the ', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                            _link(context, 'Terms', 'Terms of use', Legal.terms),
                            Text(', ', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                            _link(context, 'Privacy Policy', 'Privacy policy', Legal.privacy),
                            Text(' and ', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                            _link(context, 'Copyright Policy', 'Copyright policy', Legal.copyright),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        Center(child: Text('Built by ${Config.creator}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
                        const SizedBox(height: 18),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

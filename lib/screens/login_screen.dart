import 'dart:math';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/config.dart';
import '../core/legal_text.dart';
import '../services/user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/keycap.dart';
import '../widgets/logo.dart';
import 'legal_screen.dart';
import '../widgets/toast.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  final List<TapGestureRecognizer> _taps = [];
  bool busy = false;
  bool agreed = false;
  bool warn = false;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 3; i++) {
      _taps.add(TapGestureRecognizer());
    }
    _taps[0].onTap = () => _open('Terms of use', Legal.terms);
    _taps[1].onTap = () => _open('Privacy policy', Legal.privacy);
    _taps[2].onTap = () => _open('Copyright policy', Legal.copyright);
  }

  @override
  void dispose() {
    _spin.dispose();
    _shake.dispose();
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  void _open(String title, String body) => Navigator.push(context, MaterialPageRoute(builder: (_) => LegalScreen(title: title, body: body)));

  Future<void> _google() async {
    if (!agreed) {
      setState(() => warn = true);
      _shake.forward(from: 0);
      return;
    }
    setState(() => busy = true);
    try {
      await AuthService.signInWithGoogle();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Could not sign in. Check your connection and try again.')));
      }
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _spec(ColorScheme cs, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.outline),
        ),
        child: Text(text, style: monoStyle(size: 11, color: cs.onSurfaceVariant, weight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sonic = Sonic.of(context);
    final size = MediaQuery.of(context).size;
    final disc = size.width * 1.05;
    final linkStyle = TextStyle(color: cs.primary, fontWeight: FontWeight.w800);
    return Scaffold(
      body: Stack(children: [
        Positioned(
          top: -disc * 0.34,
          right: -disc * 0.4,
          child: AnimatedBuilder(
            animation: _spin,
            builder: (_, __) => Transform.rotate(
              angle: _spin.value * 2 * pi,
              child: CustomPaint(size: Size(disc, disc), painter: _Record(cs.primary)),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              EnterStagger(
                index: 0,
                child: Row(children: [
                  const ZunelyLogo(size: 38),
                  const SizedBox(width: 12),
                  Text('ZUNELY', style: monoStyle(size: 14, weight: FontWeight.w700, color: cs.onSurface)),
                ]),
              ),
              const Spacer(),
              EnterStagger(
                index: 1,
                child: const Text('Every song\nyou love,\nin one place.',
                    style: TextStyle(fontSize: 44, height: 1.04, fontWeight: FontWeight.w800, letterSpacing: -1.8)),
              ),
              const SizedBox(height: 16),
              EnterStagger(
                index: 2,
                child: Text('Stream in any language, keep what you like offline, and read the lyrics as they play.',
                    style: TextStyle(fontSize: 16, height: 1.45, color: cs.onSurfaceVariant)),
              ),
              const SizedBox(height: 18),
              EnterStagger(
                index: 3,
                child: Wrap(spacing: 8, runSpacing: 8, children: [_spec(cs, 'FREE'), _spec(cs, 'NO ADS'), _spec(cs, 'OFFLINE'), _spec(cs, 'SYNCED LYRICS')]),
              ),
              const SizedBox(height: 28),
              EnterStagger(
                index: 4,
                child: AnimatedBuilder(
                  animation: _shake,
                  builder: (_, child) => Transform.translate(offset: Offset(sin(_shake.value * pi * 6) * 7 * (1 - _shake.value), 0), child: child),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: warn && !agreed ? cs.error : cs.outlineVariant),
                      boxShadow: sonic.deck,
                    ),
                    child: Column(children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() {
                          agreed = !agreed;
                          warn = false;
                        }),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: springCurve,
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: agreed ? cs.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: agreed ? cs.primary : (warn ? cs.error : cs.outline), width: 1.6),
                            ),
                            child: AnimatedScale(
                              scale: agreed ? 1 : 0,
                              duration: const Duration(milliseconds: 240),
                              curve: springCurve,
                              child: Icon(Icons.check_rounded, size: 17, color: cs.onPrimary),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text.rich(
                              TextSpan(style: TextStyle(fontSize: 13.5, height: 1.45, color: cs.onSurfaceVariant), children: [
                                const TextSpan(text: 'I agree to the '),
                                TextSpan(text: 'Terms of use', style: linkStyle, recognizer: _taps[0]),
                                const TextSpan(text: ', '),
                                TextSpan(text: 'Privacy policy', style: linkStyle, recognizer: _taps[1]),
                                const TextSpan(text: ' and '),
                                TextSpan(text: 'Copyright policy', style: linkStyle, recognizer: _taps[2]),
                                const TextSpan(text: '.'),
                              ]),
                            ),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      AnimatedOpacity(
                        opacity: agreed ? 1 : 0.5,
                        duration: const Duration(milliseconds: 200),
                        child: Keycap(
                          accent: true,
                          height: 56,
                          radius: 18,
                          onTap: busy ? null : _google,
                          child: busy
                              ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: cs.onPrimary))
                              : const Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.login_rounded, size: 20),
                                  SizedBox(width: 10),
                                  Text('Continue with Google', style: TextStyle(fontSize: 15.5)),
                                ]),
                        ),
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        child: warn && !agreed
                            ? Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text('Tick the box to accept the policies first.', style: TextStyle(color: cs.error, fontSize: 12.5, fontWeight: FontWeight.w600)),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(child: Text('Built by ${Config.creator}', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Record extends CustomPainter {
  final Color accent;
  _Record(this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF111113));
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0x1AFFFFFF);
    for (var g = r * 0.36; g < r * 0.97; g += 5) {
      canvas.drawCircle(c, g, groove);
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = SweepGradient(colors: const [Color(0x00FFFFFF), Color(0x20FFFFFF), Color(0x00FFFFFF), Color(0x20FFFFFF), Color(0x00FFFFFF)])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(c, r * 0.3, Paint()..color = accent);
    canvas.drawCircle(c, r * 0.3, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0x33000000));
    canvas.drawCircle(c, r * 0.04, Paint()..color = const Color(0xFF111113));
  }

  @override
  bool shouldRepaint(covariant _Record old) => old.accent != accent;
}

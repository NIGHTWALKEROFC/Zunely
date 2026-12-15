import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/referral_service.dart';
import '../services/share_service.dart';
import '../theme/app_theme.dart';
import '../widgets/invite_help.dart';
import '../widgets/keycap.dart';
import '../widgets/toast.dart';

class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key});
  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  String? _code;
  int _joined = 0;
  bool _failed = false;
  final _entry = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final code = await ReferralService.ensureCode();
      final n = await ReferralService.joined(code);
      if (mounted) setState(() {
        _code = code;
        _joined = n;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _redeem() async {
    setState(() => _busy = true);
    final ok = await ReferralService.redeem(_entry.text);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).toast(SnackBar(content: Text(ok ? 'Code accepted. Thanks!' : 'That code could not be used.')));
    if (ok) _entry.clear();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sonic = Sonic.of(context);
    final code = _code;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Invite friends'),
        actions: [IconButton(tooltip: 'How it works', onPressed: () => showInviteHelp(context), icon: const Icon(Icons.help_outline_rounded))],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 40), children: [
        EnterStagger(
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: cs.outlineVariant),
              boxShadow: sonic.deck,
            ),
            child: _failed
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Could not load your invite code.', style: TextStyle(color: cs.error, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () {
                        setState(() => _failed = false);
                        _load();
                      },
                      child: const Text('Try again'),
                    ),
                  ])
                : code == null
                    ? const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('YOUR CODE', style: monoStyle(size: 11, color: cs.onSurfaceVariant, weight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Text(code, style: monoStyle(size: 34, color: cs.onSurface, weight: FontWeight.w700)),
                        const SizedBox(height: 18),
                        Row(children: [
                          Expanded(
                            child: Keycap(
                              accent: true,
                              height: 52,
                              radius: 16,
                              onTap: () => ShareService.shareText('Listen with me on Zunely, a free music app.\n${ReferralService.link(code)}'),
                              child: const Text('Share link'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Keycap(
                            width: 52,
                            height: 52,
                            radius: 16,
                            onTap: () async {
                              await Clipboard.setData(ClipboardData(text: ReferralService.link(code)));
                              if (context.mounted) ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Link copied')));
                            },
                            child: const Icon(Icons.copy_rounded),
                          ),
                        ]),
                        const SizedBox(height: 20),
                        Text('FRIENDS JOINED', style: monoStyle(size: 11, color: cs.onSurfaceVariant, weight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('$_joined', style: monoStyle(size: 28, color: cs.primary, weight: FontWeight.w700)),
                      ]),
          ),
        ),
        const SizedBox(height: 26),
        EnterStagger(
          index: 1,
          child: Text('Have a code from a friend?', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: cs.onSurface)),
        ),
        const SizedBox(height: 10),
        EnterStagger(
          index: 2,
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _entry,
                textCapitalization: TextCapitalization.characters,
                maxLength: 8,
                style: monoStyle(size: 16, color: cs.onSurface),
                decoration: const InputDecoration(hintText: 'Code', counterText: ''),
              ),
            ),
            const SizedBox(width: 10),
            Keycap(
              height: 52,
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              onTap: _busy ? null : _redeem,
              child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Apply'),
            ),
          ]),
        ),
      ]),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/config.dart';

Future<void> showDonateSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _DonateSheet(),
    );

class _DonateSheet extends StatefulWidget {
  const _DonateSheet();
  @override
  State<_DonateSheet> createState() => _DonateSheetState();
}

class _DonateSheetState extends State<_DonateSheet> {
  static const _presets = [100, 500, 1000];
  final _custom = TextEditingController();
  int? _preset = 500;
  bool _useCustom = false;
  bool _busy = false;

  int? get _amount {
    if (_useCustom) return int.tryParse(_custom.text.trim());
    return _preset;
  }

  bool get _valid {
    final a = _amount;
    return a != null && a >= 1 && a <= 100000;
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    final a = _amount;
    if (a == null || !_valid) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final q = {
      'pa': Config.upiId,
      'pn': Config.creator,
      'am': '$a.00',
      'cu': 'INR',
      'tn': Config.donateNote,
    }.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
    final uri = Uri.parse('upi://pay?$q');
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      await Clipboard.setData(const ClipboardData(text: Config.upiId));
      messenger.showSnackBar(const SnackBar(content: Text('No UPI app found. UPI ID copied, pay from any app.')));
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(const ClipboardData(text: Config.upiId));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('UPI ID copied')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, MediaQuery.of(context).viewInsets.bottom + 22),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: cs.primary.withOpacity(0.16), shape: BoxShape.circle),
              child: Icon(Icons.favorite_rounded, color: cs.primary),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Text('Support Zunely',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
            ),
          ]),
          const SizedBox(height: 10),
          Text('Zunely is free with no ads. Your support keeps it updated and growing.',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          const SizedBox(height: 20),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final p in _presets)
              ChoiceChip(
                label: Text('₹$p'),
                selected: !_useCustom && _preset == p,
                showCheckmark: false,
                labelStyle: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: !_useCustom && _preset == p ? cs.onPrimary : cs.onSurface),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onSelected: (_) => setState(() {
                  _useCustom = false;
                  _preset = p;
                }),
              ),
            ChoiceChip(
              label: const Text('Custom'),
              selected: _useCustom,
              showCheckmark: false,
              labelStyle: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15, color: _useCustom ? cs.onPrimary : cs.onSurface),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onSelected: (_) => setState(() => _useCustom = true),
            ),
          ]),
          if (_useCustom) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _custom,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Enter amount', prefixText: '₹ '),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _valid && !_busy ? _pay : null,
              icon: const Icon(Icons.payments_rounded),
              label: Text(_valid ? 'Donate ₹${_amount!}' : 'Donate'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _copy,
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text(Config.upiId),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text('Opens your UPI apps: Google Pay, PhonePe, Paytm, BHIM and more.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
        ]),
      ),
    );
  }
}

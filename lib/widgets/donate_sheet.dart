import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/config.dart';
import 'toast.dart';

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
  final _amount = TextEditingController(text: '500');
  bool _busy = false;

  int? get _value => int.tryParse(_amount.text.trim());

  bool get _valid {
    final a = _value;
    return a != null && a >= 1 && a <= 100000;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _pick(int v) {
    _amount.text = '$v';
    _amount.selection = TextSelection.collapsed(offset: _amount.text.length);
    setState(() {});
  }

  Future<void> _pay() async {
    final a = _value;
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
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse('upi://pay?$q'), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      await Clipboard.setData(const ClipboardData(text: Config.upiId));
      messenger.toast(const SnackBar(content: Text('No UPI app found. UPI ID copied.')));
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(const ClipboardData(text: Config.upiId));
    if (mounted) ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('UPI ID copied')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final current = _value;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 0, 22, MediaQuery.of(context).viewInsets.bottom + 22),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Support Zunely', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.6)),
          const SizedBox(height: 6),
          Text('Zunely is free and has no ads. A small donation helps keep it growing.',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          const SizedBox(height: 22),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5),
            decoration: const InputDecoration(
              hintText: 'Enter amount',
              prefixText: '₹ ',
              prefixStyle: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            for (final p in _presets) ...[
              Expanded(
                child: ChoiceChip(
                  label: SizedBox(width: double.infinity, child: Text('₹$p', textAlign: TextAlign.center)),
                  selected: current == p,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15, color: current == p ? cs.onPrimary : cs.onSurface),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  onSelected: (_) => _pick(p),
                ),
              ),
              if (p != _presets.last) const SizedBox(width: 10),
            ],
          ]),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _valid && !_busy ? _pay : null,
              child: Text(_valid ? 'Donate ₹$current' : 'Enter an amount'),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: _copy,
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Copy UPI ID'),
            ),
          ),
        ]),
      ),
    );
  }
}

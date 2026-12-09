import 'package:flutter/material.dart';

class NameScreen extends StatefulWidget {
  final String title;
  final String hint;
  final String action;
  final String initial;
  const NameScreen({
    super.key,
    required this.title,
    required this.hint,
    required this.action,
    this.initial = '',
  });

  @override
  State<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends State<NameScreen> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _c.text.trim();
    if (v.isNotEmpty) Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(children: [
            const Spacer(flex: 2),
            Text(widget.title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
            const SizedBox(height: 28),
            TextField(
              controller: _c,
              autofocus: true,
              maxLength: 60,
              textAlign: TextAlign.center,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
              cursorColor: cs.primary,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.6),
              decoration: InputDecoration(
                hintText: widget.hint,
                counterText: '',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintStyle: TextStyle(color: cs.onSurfaceVariant.withOpacity(0.5), fontWeight: FontWeight.w800),
              ),
            ),
            Container(height: 2, color: cs.outlineVariant),
            const Spacer(flex: 3),
            Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? 12 : 28),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _c.text.trim().isEmpty ? null : _submit,
                  child: Text(widget.action),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

class SettingsHeader extends StatelessWidget {
  final String text;
  const SettingsHeader(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 6),
        child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
      );
}

class SettingsRow extends StatelessWidget {
  final String title;
  final String? value;
  final VoidCallback? onTap;
  final Color? color;
  const SettingsRow(this.title, {super.key, this.value, this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(children: [
          Expanded(child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: color))),
          if (value != null)
            Flexible(
              child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
            ),
        ]),
      ),
    );
  }
}

class SettingsSwitch extends StatelessWidget {
  final String title;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;
  const SettingsSwitch(this.title, this.value, this.onChanged, {super.key, this.hint});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(hint!, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.3)),
                ),
            ]),
          ),
          Switch(value: value, onChanged: onChanged),
        ]),
      ),
    );
  }
}

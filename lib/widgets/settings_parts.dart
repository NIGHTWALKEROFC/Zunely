import 'package:flutter/material.dart';
import 'keycap.dart';

class SettingsPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SettingsPage({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
          for (var i = 0; i < children.length; i++) EnterStagger(index: i, child: children[i]),
        ]),
      );
}

class SettingsHeader extends StatelessWidget {
  final String text;
  const SettingsHeader(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

class SettingsGroup extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  const SettingsGroup({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (title != null) SettingsHeader(title!) else const SizedBox(height: 14),
      Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1) Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: cs.outlineVariant),
          ],
        ]),
      ),
    ]);
  }
}

class SettingsNavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;
  const SettingsNavRow({super.key, required this.icon, required this.title, this.subtitle, required this.onTap, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tint = danger ? cs.error : cs.primary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: tint.withOpacity(0.13), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: tint),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: danger ? cs.error : null)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                ),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ]),
      ),
    );
  }
}

class SettingsRow extends StatelessWidget {
  final String title;
  final String? value;
  final String? hint;
  final VoidCallback? onTap;
  final Color? color;
  const SettingsRow(this.title, {super.key, this.value, this.hint, this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color)),
              if (hint != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(hint!, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, height: 1.3)),
                ),
            ]),
          ),
          if (value != null)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(value!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
              ),
            ),
          if (onTap != null && color == null) Icon(Icons.chevron_right_rounded, size: 20, color: cs.onSurfaceVariant),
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
        padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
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

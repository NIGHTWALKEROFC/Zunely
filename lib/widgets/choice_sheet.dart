import 'package:flutter/material.dart';

Future<void> showChoiceSheet(
  BuildContext context, {
  required String title,
  required List<String> labels,
  List<String>? hints,
  required int selected,
  required ValueChanged<int> onPick,
}) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        for (var i = 0; i < labels.length; i++)
          ListTile(
            title: Text(labels[i], style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: hints == null ? null : Text(hints[i]),
            trailing: selected == i ? Icon(Icons.check_rounded, color: Theme.of(context).colorScheme.primary) : null,
            onTap: () {
              onPick(i);
              Navigator.pop(sheet);
            },
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/collab.dart';
import '../services/collab_service.dart';
import '../services/share_service.dart';
import 'collab_help.dart';
import 'toast.dart';

String _kindName(InviteKind k) => switch (k) {
      InviteKind.once => 'One-time link',
      InviteKind.day => 'Valid for 24 hours',
      InviteKind.week => 'Valid for 7 days',
      InviteKind.forever => 'No expiry',
    };

String _kindHint(InviteKind k) => switch (k) {
      InviteKind.once => 'Stops working after one person joins',
      InviteKind.day => 'Anyone with it can join for a day',
      InviteKind.week => 'Anyone with it can join for a week',
      InviteKind.forever => 'Works until you turn it off or reset it',
    };

Future<void> showInviteSheet(BuildContext context, Collab c) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _InviteSheet(collab: c),
    );

class _InviteSheet extends StatefulWidget {
  final Collab collab;
  const _InviteSheet({required this.collab});
  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  InviteInfo? _info;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final i = await CollabService.i.currentInvite(widget.collab.id);
    if (mounted) setState(() {
      _info = i;
      _loading = false;
    });
  }

  Future<void> _make(InviteKind kind) async {
    setState(() => _busy = true);
    try {
      final i = await CollabService.i.createInvite(widget.collab.id, kind);
      if (mounted) setState(() => _info = i);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Could not create the link. Try again.')));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _off() async {
    setState(() => _busy = true);
    try {
      await CollabService.i.revokeInvite(widget.collab.id);
      if (mounted) setState(() => _info = null);
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final info = _info;
    final active = info != null && !info.expired;
    final url = active ? CollabService.link(widget.collab.id, info.token) : '';
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), children: [
          const Text('Invite to this playlist', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('People who join can add, remove and rename songs. Only you can delete the playlist, remove members and manage links.',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
          else ...[
            if (active)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_kindName(info.kind), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                      info.kind == InviteKind.forever
                          ? 'Does not expire'
                          : 'Expires ${info.expiresAt.toLocal().toString().substring(0, 16)}',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => ShareService.shareText('Join my playlist "${widget.collab.name}" on Zunely\n$url\nOr paste this code in Zunely: ${widget.collab.id}.${info.token}'),
                        child: const Text('Share link'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: url));
                        if (context.mounted) ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Link copied')));
                      },
                      icon: const Icon(Icons.copy_rounded),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Row(children: [
                    TextButton(onPressed: _busy ? null : () => _make(info.kind), child: const Text('Reset link')),
                    TextButton(onPressed: _busy ? null : _off, child: Text('Turn off', style: TextStyle(color: cs.error))),
                  ]),
                ]),
              )
            else
              Text(info != null ? 'The last link has expired.' : 'No link is active.', style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 14),
            Text(active ? 'Make a different link' : 'Create a link', style: const TextStyle(fontWeight: FontWeight.w800)),
            for (final k in InviteKind.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                enabled: !_busy,
                title: Text(_kindName(k), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(_kindHint(k)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _make(k),
              ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showCollabHelp(context),
              icon: const Icon(Icons.help_outline_rounded, size: 20),
              label: const Text('Need help?'),
            ),
          ),
        ]),
      ),
    );
  }
}

Future<void> showMembersSheet(BuildContext context, Collab c, {required VoidCallback onLeft}) {
  final me = CollabService.i.myUid;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => StatefulBuilder(
      builder: (_, set) {
        final live = CollabService.i.items[c.id] ?? c;
        final cs = Theme.of(context).colorScheme;
        final entries = live.members.entries.toList()
          ..sort((a, b) => a.key == live.ownerUid ? -1 : b.key == live.ownerUid ? 1 : a.value.toLowerCase().compareTo(b.value.toLowerCase()));
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
            child: ListView(shrinkWrap: true, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                child: Text('Members (${entries.length})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              ),
              for (final e in entries)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: cs.primary.withOpacity(0.15),
                    child: Text(e.value.isEmpty ? '?' : e.value[0].toUpperCase(), style: TextStyle(color: cs.primary, fontWeight: FontWeight.w800)),
                  ),
                  title: Text(e.key == me ? '${e.value} (you)' : e.value, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(e.key == live.ownerUid ? 'Owner' : 'Can edit songs'),
                  trailing: live.isOwner(me) && e.key != me
                      ? IconButton(
                          icon: Icon(Icons.person_remove_outlined, color: cs.error),
                          onPressed: () async {
                            await CollabService.i.removeMember(live.id, e.key);
                            set(() {});
                          },
                        )
                      : null,
                ),
              if (!live.isOwner(me))
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: OutlinedButton(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          title: const Text('Leave this playlist?'),
                          content: const Text('You can join again later with a new link.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Stay')),
                            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Leave')),
                          ],
                        ),
                      );
                      if (ok != true) return;
                      await CollabService.i.leave(live.id);
                      if (sheet.mounted) Navigator.pop(sheet);
                      onLeft();
                    },
                    child: const Text('Leave playlist'),
                  ),
                ),
            ]),
          ),
        );
      },
    ),
  );
}

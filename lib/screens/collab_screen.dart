import 'package:flutter/material.dart';
import '../models/collab.dart';
import '../models/track.dart';
import '../services/collab_service.dart';
import '../services/player_service.dart';
import '../widgets/collab_help.dart';
import '../widgets/collab_sheets.dart';
import '../widgets/common.dart';
import '../widgets/download_prompt.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_actions.dart';
import '../widgets/toast.dart';

class CollabScreen extends StatefulWidget {
  final String id;
  const CollabScreen({super.key, required this.id});
  @override
  State<CollabScreen> createState() => _CollabScreenState();
}

class _CollabScreenState extends State<CollabScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final c = await CollabService.i.fetch(widget.id);
    if (!mounted) return;
    if (c == null && !CollabService.i.has(widget.id)) {
      ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('You no longer have access to this playlist.')));
      Navigator.pop(context);
      return;
    }
    setState(() => _loading = false);
  }

  Future<void> _remove(Collab c, int index) async {
    final t = c.tracks[index];
    final messenger = ScaffoldMessenger.of(context);
    try {
      await CollabService.i.removeTrack(c.id, t.id);
    } catch (_) {
      messenger.toast(const SnackBar(content: Text('Could not remove it. Try again.')));
      return;
    }
    messenger.clearSnackBars();
    messenger.toast(SnackBar(
      content: Text('Removed ${t.title}'),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(label: 'Undo', onPressed: () => CollabService.i.insertTrack(c.id, index, t)),
    ));
  }

  Future<void> _rename(Collab c) async {
    final name = await askName(context, title: 'Rename playlist', initial: c.name, action: 'Save');
    if (name != null) {
      try {
        await CollabService.i.rename(c.id, name);
      } catch (_) {}
    }
  }

  Future<void> _delete(Collab c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete ${c.name}?'),
        content: const Text('This removes the playlist for everyone who joined. It cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete for everyone')),
        ],
      ),
    );
    if (ok != true) return;
    final nav = Navigator.of(context);
    await CollabService.i.delete(c.id);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: CollabService.i,
      builder: (_, __) {
        final c = CollabService.i.items[widget.id];
        if (c == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final owner = c.isOwner(CollabService.i.myUid);
        return Scaffold(
          bottomNavigationBar: const SafeArea(child: MiniPlayer()),
          appBar: AppBar(
            title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Members',
                onPressed: () => showMembersSheet(context, c, onLeft: () => Navigator.pop(context)),
                icon: const Icon(Icons.group_rounded),
              ),
              if (owner) IconButton(tooltip: 'Invite', onPressed: () => showInviteSheet(context, c), icon: const Icon(Icons.person_add_alt_1_rounded)),
              PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case 'rename':
                      _rename(c);
                    case 'download':
                      downloadMany(context, c.tracks);
                    case 'help':
                      showCollabHelp(context);
                    case 'leave':
                      showMembersSheet(context, c, onLeft: () => Navigator.pop(context));
                    default:
                      _delete(c);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'rename', child: Text('Rename')),
                  const PopupMenuItem(value: 'download', child: Text('Download all')),
                  const PopupMenuItem(value: 'help', child: Text('How it works')),
                  if (!owner) const PopupMenuItem(value: 'leave', child: Text('Leave playlist')),
                  if (owner) const PopupMenuItem(value: 'delete', child: Text('Delete for everyone')),
                ],
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${c.tracks.length} songs', style: mono(context, size: 13)),
                      const SizedBox(height: 2),
                      Text('Collaborative  -  ${c.members.length} ${c.members.length == 1 ? 'member' : 'members'}  -  by ${c.ownerName}',
                          style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                    ]),
                  ),
                  if (c.tracks.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () => PlayerService.i.play(c.tracks, 0),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Play'),
                    ),
                ]),
              ),
              if (_loading) const LinearProgressIndicator(minHeight: 2),
              if (c.tracks.isEmpty && !_loading)
                Padding(
                  padding: const EdgeInsets.all(36),
                  child: Text('Nothing here yet. Use Add to playlist on any song and pick ${c.name}.',
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
                ),
              for (var i = 0; i < c.tracks.length; i++)
                TrackTile(track: c.tracks[i], list: c.tracks, index: i, onRemove: () => _remove(c, i)),
              const SizedBox(height: 24),
            ]),
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/user_service.dart';
import 'common.dart';

Future<String?> askName(BuildContext context, {String title = 'New playlist', String initial = ''}) async {
  final c = TextEditingController(text: initial);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLength: 60,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Playlist name', counterText: ''),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
      ],
    ),
  );
  final name = c.text.trim();
  return ok == true && name.isNotEmpty ? name : null;
}

void showAddToPlaylist(BuildContext context, Track track) {
  final messenger = ScaffoldMessenger.of(context);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
        child: ValueListenableBuilder(
          valueListenable: UserService.playlists,
          builder: (_, lists, __) => ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Add to playlist', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('New playlist', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  final name = await askName(sheet);
                  if (name == null) return;
                  await UserService.createPlaylist(name, first: track);
                  if (sheet.mounted) Navigator.pop(sheet);
                  messenger.showSnackBar(SnackBar(content: Text('Added to $name')));
                },
              ),
              for (final p in lists)
                ListTile(
                  leading: const Icon(Icons.queue_music),
                  title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${p.tracks.length} songs'),
                  trailing: p.tracks.any((t) => t.id == track.id) ? const Icon(Icons.check) : null,
                  onTap: () async {
                    Navigator.pop(sheet);
                    await UserService.addToPlaylist(p.id, track);
                    messenger.showSnackBar(SnackBar(content: Text('Added to ${p.name}')));
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

void showTrackActions(BuildContext context, Track track, {VoidCallback? onRemove}) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          leading: Cover(track.art, size: 46),
          title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        const Divider(height: 1),
        ValueListenableBuilder<Set<String>>(
          valueListenable: UserService.likedIds,
          builder: (_, ids, __) => ListTile(
            leading: Icon(ids.contains(track.id) ? Icons.favorite : Icons.favorite_border),
            title: Text(ids.contains(track.id) ? 'Remove from liked songs' : 'Add to liked songs'),
            onTap: () {
              UserService.toggleLike(track);
              Navigator.pop(sheet);
            },
          ),
        ),
        ListTile(
          leading: const Icon(Icons.playlist_add),
          title: const Text('Add to playlist'),
          onTap: () {
            Navigator.pop(sheet);
            showAddToPlaylist(context, track);
          },
        ),
        if (onRemove != null)
          ListTile(
            leading: const Icon(Icons.remove_circle_outline),
            title: const Text('Remove from this playlist'),
            onTap: () {
              Navigator.pop(sheet);
              onRemove();
            },
          ),
      ]),
    ),
  );
}

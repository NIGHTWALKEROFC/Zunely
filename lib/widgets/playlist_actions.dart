import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/playlist.dart';
import '../screens/collab_screen.dart';
import '../services/collab_service.dart';
import '../services/playlist_tools.dart';
import '../services/share_service.dart';
import '../services/shared_playlists.dart';
import '../services/user_service.dart';
import 'track_actions.dart';

Future<void> showFolderSheet(BuildContext context, Playlist p) async {
  final folders = {for (final x in UserService.playlists.value) if (x.folder.isNotEmpty) x.folder}.toList()..sort();
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Move to folder', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: const Text('New folder'),
            onTap: () async {
              Navigator.pop(sheet);
              final name = await askName(context, title: 'Folder name', hint: 'Folder', action: 'Create');
              if (name != null) await UserService.setFolder(p.id, name);
            },
          ),
          if (p.folder.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.folder_off_outlined),
              title: const Text('Remove from folder'),
              onTap: () {
                UserService.setFolder(p.id, '');
                Navigator.pop(sheet);
              },
            ),
          for (final f in folders)
            ListTile(
              leading: Icon(p.folder == f ? Icons.folder_rounded : Icons.folder_outlined),
              title: Text(f),
              onTap: () {
                UserService.setFolder(p.id, f);
                Navigator.pop(sheet);
              },
            ),
        ]),
      ),
    ),
  );
}

Future<void> removeDuplicatesFlow(BuildContext context, Playlist p) async {
  final messenger = ScaffoldMessenger.of(context);
  final count = PlaylistTools.duplicateIndexes(p.tracks).length;
  if (count == 0) {
    messenger.showSnackBar(const SnackBar(content: Text('No repeated songs found.')));
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Merge repeated songs?'),
      content: Text('$count repeated ${count == 1 ? 'song' : 'songs'} will be removed. The first copy of each stays.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Merge')),
      ],
    ),
  );
  if (ok != true) return;
  final removed = await UserService.removeDuplicates(p.id);
  messenger.showSnackBar(SnackBar(content: Text('Removed $removed ${removed == 1 ? 'song' : 'songs'}')));
}

Future<void> showExportSheet(BuildContext context, Playlist p) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text('Export playlist', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
        ),
        ListTile(
          leading: const Icon(Icons.link_rounded),
          title: const Text('Share a link'),
          onTap: () {
            Navigator.pop(sheet);
            SharedPlaylists.share(context, p);
          },
        ),
        ListTile(
          leading: const Icon(Icons.copy_rounded),
          title: const Text('Copy song list'),
          onTap: () async {
            Navigator.pop(sheet);
            await Clipboard.setData(ClipboardData(text: PlaylistTools.asText(p.name, p.tracks)));
            messenger.showSnackBar(const SnackBar(content: Text('Song list copied')));
          },
        ),
        ListTile(
          leading: const Icon(Icons.ios_share_rounded),
          title: const Text('Share song list'),
          onTap: () {
            Navigator.pop(sheet);
            ShareService.shareText(PlaylistTools.asText(p.name, p.tracks));
          },
        ),
      ]),
    ),
  );
}

Future<String?> pickPlaylistSheet(BuildContext context, {String? exclude}) => showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: ListView(shrinkWrap: true, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, 8),
              child: Text('Move to playlist', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            for (final p in UserService.playlists.value.where((p) => p.id != exclude))
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${p.tracks.length} songs'),
                onTap: () => Navigator.pop(sheet, p.id),
              ),
          ]),
        ),
      ),
    );

Future<void> makeCollaborativeFlow(BuildContext context, Playlist p) async {
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Make it collaborative?'),
      content: const Text(
          'This turns the playlist into one that friends can edit through an invite link. It replaces your normal copy. Up to 300 songs fit in a collaborative playlist.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Make collaborative')),
      ],
    ),
  );
  if (ok != true) return;
  try {
    final id = await CollabService.i.create(p.name, p.tracks);
    await UserService.deletePlaylist(p.id);
    nav.pushReplacement(MaterialPageRoute(builder: (_) => CollabScreen(id: id)));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Could not make it collaborative. Try again.')));
  }
}

Future<void> joinCollabFlow(BuildContext context, String id, String token) async {
  final messenger = ScaffoldMessenger.of(context);
  final nav = Navigator.of(context);
  if (CollabService.i.has(id)) {
    nav.push(MaterialPageRoute(builder: (_) => CollabScreen(id: id)));
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('Join a collaborative playlist?'),
      content: const Text('Everyone in it can add, remove and rename songs. Your name will show in the member list.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Not now')),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Join')),
      ],
    ),
  );
  if (ok != true) return;
  final r = await CollabService.i.join(id, token);
  const messages = {
    'invalid': 'This link is not valid anymore.',
    'expired': 'This link has expired. Ask for a new one.',
    'used': 'This one-time link was already used.',
    'full': 'This playlist is full or the link no longer works.',
    'error': 'Could not join. Check your connection and try again.',
  };
  if (r == 'ok' || r == 'already') {
    nav.push(MaterialPageRoute(builder: (_) => CollabScreen(id: id)));
  } else {
    messenger.showSnackBar(SnackBar(content: Text(messages[r] ?? messages['error']!)));
  }
}

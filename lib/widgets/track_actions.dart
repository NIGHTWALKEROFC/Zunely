import 'package:flutter/material.dart';
import '../models/track.dart';
import '../screens/artist_screen.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/download_service.dart';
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

Future<void> toggleDownload(BuildContext context, Track track) async {
  final messenger = ScaffoldMessenger.of(context);
  final ds = DownloadService.i;
  if (ds.isDownloaded(track.id)) {
    await ds.remove(track.id);
    messenger.showSnackBar(const SnackBar(content: Text('Download removed')));
    return;
  }
  messenger.showSnackBar(SnackBar(content: Text('Downloading ${track.title}')));
  try {
    await ds.download(track);
    messenger.showSnackBar(SnackBar(content: Text('${track.title} is available offline')));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Download failed. Try again.')));
  }
}

Future<void> startRadio(BuildContext context, Track t) async {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Starting ${t.title} radio')));
  final more = await MusicApi.related(t);
  await PlayerService.i.play([t, ...more.where((x) => x.id != t.id)], 0);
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
        ListTile(
          leading: const Icon(Icons.playlist_play),
          title: const Text('Play next'),
          onTap: () {
            Navigator.pop(sheet);
            PlayerService.i.playNext(track);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Will play next')));
          },
        ),
        ListTile(
          leading: const Icon(Icons.queue),
          title: const Text('Add to queue'),
          onTap: () {
            Navigator.pop(sheet);
            PlayerService.i.addToQueue(track);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to queue')));
          },
        ),
        ListTile(
          leading: const Icon(Icons.radio),
          title: const Text('Start song radio'),
          onTap: () {
            Navigator.pop(sheet);
            startRadio(context, track);
          },
        ),
        if (track.artist.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Go to artist'),
            onTap: () {
              Navigator.pop(sheet);
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => ArtistScreen(name: track.artist, picture: track.art)));
            },
          ),
        if (DownloadService.i.canDownload(track))
          ListTile(
            leading: Icon(DownloadService.i.isDownloaded(track.id) ? Icons.download_done : Icons.download_outlined),
            title: Text(DownloadService.i.isDownloaded(track.id) ? 'Remove download' : 'Download for offline'),
            onTap: () {
              Navigator.pop(sheet);
              toggleDownload(context, track);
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

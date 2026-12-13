import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../screens/artist_screen.dart';
import '../screens/name_screen.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/collab_service.dart';
import '../services/download_service.dart';
import '../services/user_service.dart';
import '../services/ranking.dart';
import '../services/share_service.dart';
import 'common.dart';

Future<String?> askName(
  BuildContext context, {
  String title = 'Give your playlist a name',
  String initial = '',
  String hint = 'My playlist',
  String action = 'Create',
}) =>
    Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => NameScreen(title: title, hint: hint, action: action, initial: initial)),
    );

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
              for (final c in CollabService.i.list)
                ListTile(
                  leading: const Icon(Icons.group_rounded),
                  title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('Collaborative · ${c.tracks.length} songs'),
                  trailing: c.tracks.any((t) => t.id == track.id) ? const Icon(Icons.check) : null,
                  onTap: () async {
                    Navigator.pop(sheet);
                    try {
                      final n = await CollabService.i.addTracks(c.id, [track]);
                      messenger.showSnackBar(SnackBar(content: Text(n == 0 ? 'Already in ${c.name}' : 'Added to ${c.name}')));
                    } catch (_) {
                      messenger.showSnackBar(const SnackBar(content: Text('Could not add it. Try again.')));
                    }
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
  ds.enqueue([track]);
  messenger.showSnackBar(SnackBar(content: Text('Added ${track.title} to downloads')));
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
          leading: const Icon(Icons.ios_share_rounded),
          title: const Text('Share'),
          onTap: () {
            Navigator.pop(sheet);
            ShareService.shareSong(track);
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
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ArtistScreen(name: Ranking.firstArtist(track.artist), picture: '')));
            },
          ),
        if (DownloadService.i.canDownload(track))
          ListTile(
            leading: Icon(DownloadService.i.isDownloaded(track.id) ? Icons.download_done_rounded : Icons.download_rounded),
            title: Text(DownloadService.i.isDownloaded(track.id) ? 'Remove download' : 'Download'),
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

Future<void> showAddManyToPlaylist(BuildContext context, List<Track> tracks, {String name = ''}) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.7),
        child: ValueListenableBuilder<List<Playlist>>(
          valueListenable: UserService.playlists,
          builder: (_, lists, __) => ListView(shrinkWrap: true, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 0, 22, 8),
              child: Text('Add to playlist', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            ListTile(
              leading: const Icon(Icons.add_rounded),
              title: const Text('New playlist', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () async {
                final n = await askName(sheet, initial: name, action: 'Create');
                if (n == null) return;
                await UserService.createPlaylistWith(n, tracks);
                if (sheet.mounted) Navigator.pop(sheet);
                messenger.showSnackBar(SnackBar(content: Text('Saved ${tracks.length} songs to $n')));
              },
            ),
            for (final p in lists)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${p.tracks.length} songs'),
                onTap: () async {
                  final n = await UserService.addTracksToPlaylist(p.id, tracks);
                  if (sheet.mounted) Navigator.pop(sheet);
                  messenger.showSnackBar(SnackBar(content: Text('Added $n songs to ${p.name}')));
                },
              ),
            for (final c in CollabService.i.list)
              ListTile(
                leading: const Icon(Icons.group_rounded),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('Collaborative · ${c.tracks.length} songs'),
                onTap: () async {
                  try {
                    final n = await CollabService.i.addTracks(c.id, tracks);
                    if (sheet.mounted) Navigator.pop(sheet);
                    messenger.showSnackBar(SnackBar(content: Text('Added $n songs to ${c.name}')));
                  } catch (_) {
                    messenger.showSnackBar(const SnackBar(content: Text('Could not add them. Try again.')));
                  }
                },
              ),
          ]),
        ),
      ),
    ),
  );
}

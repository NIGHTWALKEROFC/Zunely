import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/follow_service.dart';
import '../services/player_service.dart';
import '../services/shared_playlists.dart';
import '../services/smart_playlists.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/download_prompt.dart';
import '../widgets/track_actions.dart';
import 'artist_screen.dart';
import 'collection_screen.dart';
import 'downloads_screen.dart';
import 'history_screen.dart';
import 'import_screen.dart';
import 'playlist_builder_screen.dart';
import 'playlist_screen.dart';
import 'smart_playlists_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  static const _filters = ['All', 'Playlists', 'Artists', 'Downloaded'];
  int filter = 0;

  void _create() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.playlist_add_rounded),
            title: const Text('New playlist', style: TextStyle(fontWeight: FontWeight.w700)),
            onTap: () async {
              Navigator.pop(sheet);
              final name = await askName(context);
              if (name != null) await UserService.createPlaylist(name);
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome_rounded),
            title: const Text('Build for me', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Pick languages, genres and size'),
            onTap: () {
              Navigator.pop(sheet);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const PlaylistBuilderScreen()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('Smart playlist', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Rules that keep it up to date'),
            onTap: () {
              Navigator.pop(sheet);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const SmartPlaylistsScreen()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.download_for_offline_outlined),
            title: const Text('Import', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Playlists from other apps, or a shared code'),
            onTap: () {
              Navigator.pop(sheet);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen()));
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _delete(Playlist p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Delete ${p.name}?'),
        content: const Text('This playlist will be removed from your library.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await UserService.deletePlaylist(p.id);
  }

  Future<void> _rename(Playlist p) async {
    final name = await askName(context, title: 'Rename playlist', initial: p.name, action: 'Save');
    if (name != null) await UserService.renamePlaylist(p.id, name);
  }

  Widget _row({required Widget leading, required String title, required String subtitle, VoidCallback? onTap, Widget? trailing}) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
        child: Row(children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ]),
          ),
          trailing ?? const SizedBox(width: 12),
        ]),
      ),
    );
  }

  Widget _pinned(IconData icon, List<Color> colors) => Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        ),
        child: Icon(icon, color: Colors.white),
      );

  Widget _playlistRow(Playlist p) {
    final smart = SmartPlaylists.specs.value.any((s) => s.playlistId == p.id);
    return _row(
      leading: p.tracks.isEmpty
          ? Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.queue_music_rounded),
            )
          : Cover(p.tracks.first.art, size: 56, radius: 8),
      title: p.name,
      subtitle: '${smart ? 'Smart playlist' : 'Playlist'} · ${p.tracks.length} songs',
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: p.id))),
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (v) {
          switch (v) {
            case 'play':
              if (p.tracks.isNotEmpty) PlayerService.i.play(p.tracks, 0);
            case 'rename':
              _rename(p);
            case 'share':
              SharedPlaylists.share(context, p);
            case 'download':
              downloadMany(context, p.tracks);
            default:
              _delete(p);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'play', child: Text('Play')),
          PopupMenuItem(value: 'rename', child: Text('Rename')),
          PopupMenuItem(value: 'share', child: Text('Share')),
          PopupMenuItem(value: 'download', child: Text('Download')),
          PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          UserService.playlists,
          UserService.likedTracks,
          SmartPlaylists.specs,
          FollowService.i,
          DownloadService.i,
        ]),
        builder: (_, __) {
          final lists = UserService.playlists.value;
          final liked = UserService.likedTracks.value;
          final artists = FollowService.i.items;
          final offline = DownloadService.i.tracks;
          final showPlaylists = filter == 0 || filter == 1;
          final children = <Widget>[];
          if (filter == 3) {
            children.add(Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Row(children: [
                Expanded(child: Text('${offline.length} songs', style: TextStyle(color: cs.onSurfaceVariant))),
                TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
                  child: const Text('Manage'),
                ),
              ]),
            ));
            if (offline.isEmpty) {
              children.add(Padding(
                padding: const EdgeInsets.all(40),
                child: Text('Downloaded songs will appear here.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
              ));
            }
            for (var i = 0; i < offline.length; i++) {
              children.add(TrackTile(track: offline[i], list: offline, index: i));
            }
          } else {
            if (showPlaylists) {
              children.add(_row(
                leading: _pinned(Icons.favorite_rounded, [cs.primary, cs.primary.withOpacity(0.4)]),
                title: 'Liked songs',
                subtitle: 'Playlist · ${liked.length} songs',
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => CollectionScreen(title: 'Liked songs', tracks: liked))),
              ));
              children.add(_row(
                leading: _pinned(Icons.download_done_rounded, const [Color(0xFF1FD6A4), Color(0xFF0B6E8A)]),
                title: 'Downloads',
                subtitle: '${offline.length} songs',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen())),
              ));
              for (final p in lists) {
                children.add(_playlistRow(p));
              }
            }
            if (filter == 0 || filter == 2) {
              for (final a in artists) {
                children.add(_row(
                  leading: Cover(a.picture, size: 56, radius: 28),
                  title: a.name,
                  subtitle: 'Artist',
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => ArtistScreen(name: a.name, picture: a.picture, id: a.id))),
                ));
              }
              if (filter == 2 && artists.isEmpty) {
                children.add(Padding(
                  padding: const EdgeInsets.all(40),
                  child: Text('Artists you follow will appear here.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                ));
              }
            }
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 6),
              child: Row(children: [
                const Expanded(child: Text('Your Library', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.6))),
                IconButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen())),
                  icon: const Icon(Icons.history_rounded),
                ),
                IconButton(onPressed: _create, icon: const Icon(Icons.add_rounded, size: 28)),
              ]),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ChoiceChip(
                  label: Text(_filters[i]),
                  selected: filter == i,
                  showCheckmark: false,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: filter == i ? cs.onPrimary : cs.onSurface),
                  onSelected: (_) => setState(() => filter = i),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: children)),
          ]);
        },
      ),
    );
  }
}

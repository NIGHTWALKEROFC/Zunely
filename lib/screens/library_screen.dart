import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/follow_service.dart';
import '../services/player_service.dart';
import '../services/smart_playlists.dart';
import '../services/user_service.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/common.dart';
import '../widgets/download_prompt.dart';
import '../widgets/playlist_actions.dart';
import '../models/collab.dart';
import '../services/collab_service.dart';
import '../services/playlist_stats.dart';
import '../services/settings_service.dart';
import 'collab_screen.dart';
import '../widgets/track_actions.dart';
import 'artist_screen.dart';
import 'collection_screen.dart';
import 'downloads_screen.dart';
import 'history_screen.dart';
import 'import_screen.dart';
import 'playlist_builder_screen.dart';
import 'playlist_screen.dart';
import 'smart_playlists_screen.dart';
import '../widgets/toast.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  static const _filters = ['All', 'Playlists', 'Artists', 'Downloaded'];
  int filter = 0;

  @override
  void initState() {
    super.initState();
    PlaylistStats.load().then((_) {
      if (mounted) setState(() {});
    });
    CollabService.i.refresh();
  }

  List<Playlist> _sorted(List<Playlist> l) {
    final out = [...l];
    switch (SettingsService.i.librarySort) {
      case 1:
        out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case 2:
        out.sort((a, b) => PlaylistStats.count(b.id).compareTo(PlaylistStats.count(a.id)));
      default:
        out.sort((a, b) => b.updatedMs.compareTo(a.updatedMs));
    }
    return out;
  }

  Widget _collabRow(Collab c) => _row(
        leading: c.tracks.isEmpty
            ? Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.group_rounded),
              )
            : Stack(children: [
                Cover(c.tracks.first.art, size: 56, radius: 8),
                Positioned(
                  right: 3,
                  bottom: 3,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, shape: BoxShape.circle),
                    child: Icon(Icons.group_rounded, size: 11, color: Theme.of(context).colorScheme.onPrimary),
                  ),
                ),
              ]),
        title: c.name,
        subtitle: 'Collaborative · ${c.tracks.length} songs · ${c.members.length} ${c.members.length == 1 ? 'member' : 'members'}',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CollabScreen(id: c.id))),
      );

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
            leading: const Icon(Icons.group_add_rounded),
            title: const Text('Collaborative playlist', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Friends can add and remove songs'),
            onTap: () async {
              Navigator.pop(sheet);
              final name = await askName(context);
              if (name == null) return;
              try {
                final id = await CollabService.i.create(name, const []);
                if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => CollabScreen(id: id)));
              } catch (_) {
                if (mounted) ScaffoldMessenger.of(context).toast(const SnackBar(content: Text('Could not create it. Try again.')));
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_awesome_rounded),
            title: const Text('Build for me', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Pick languages, artists and size'),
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
            subtitle: const Text('Paste a link from any music app'),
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
    final messenger = ScaffoldMessenger.of(context);
    await UserService.deletePlaylist(p.id);
    messenger.clearSnackBars();
    messenger.toast(SnackBar(
      content: Text('Deleted ${p.name}'),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(label: 'Undo', onPressed: () => UserService.restorePlaylist(p)),
    ));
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
      subtitle: '${p.pinned ? 'Pinned · ' : ''}${smart ? 'Smart playlist' : 'Playlist'} · ${p.tracks.length} songs',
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
              showExportSheet(context, p);
            case 'pin':
              UserService.setPinned(p.id, !p.pinned);
            case 'folder':
              showFolderSheet(context, p);
            case 'dupes':
              removeDuplicatesFlow(context, p);
            case 'download':
              downloadMany(context, p.tracks);
            default:
              _delete(p);
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'play', child: Text('Play')),
          PopupMenuItem(value: 'pin', child: Text(p.pinned ? 'Unpin' : 'Pin to top')),
          const PopupMenuItem(value: 'folder', child: Text('Move to folder')),
          const PopupMenuItem(value: 'rename', child: Text('Rename')),
          const PopupMenuItem(value: 'share', child: Text('Share or export')),
          const PopupMenuItem(value: 'dupes', child: Text('Merge repeated songs')),
          const PopupMenuItem(value: 'download', child: Text('Download')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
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
          CollabService.i,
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
              final pinnedLists = _sorted(lists.where((p) => p.pinned).toList());
              final folders = <String, List<Playlist>>{};
              final loose = <Playlist>[];
              for (final p in _sorted(lists.where((p) => !p.pinned).toList())) {
                if (p.folder.isEmpty) {
                  loose.add(p);
                } else {
                  folders.putIfAbsent(p.folder, () => []).add(p);
                }
              }
              for (final p in pinnedLists) {
                children.add(_playlistRow(p));
              }
              for (final f in (folders.keys.toList()..sort())) {
                children.add(Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
                    leading: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.folder_rounded),
                    ),
                    title: Text(f, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    subtitle: Text('Folder · ${folders[f]!.length} playlists', style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                    children: [for (final p in folders[f]!) _playlistRow(p)],
                  ),
                ));
              }
              for (final p in loose) {
                children.add(_playlistRow(p));
              }
              for (final c in CollabService.i.list) {
                children.add(_collabRow(c));
              }
            }
            if (filter == 0 || filter == 2) {
              for (final a in artists) {
                children.add(_row(
                  leading: ArtistAvatar(name: a.name, url: a.picture, size: 56),
                  title: a.name,
                  subtitle: 'Artist',
                  onTap: () => Navigator.push(
                      context, artistRoute(a.name, a.picture, id: a.id)),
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
                PopupMenuButton<int>(
                  tooltip: 'Sort playlists',
                  icon: const Icon(Icons.sort_rounded),
                  initialValue: SettingsService.i.librarySort,
                  onSelected: (v) async {
                    await SettingsService.i.setLibrarySort(v);
                    if (mounted) setState(() {});
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0, child: Text('Recent')),
                    PopupMenuItem(value: 1, child: Text('A to Z')),
                    PopupMenuItem(value: 2, child: Text('Most played')),
                  ],
                ),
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

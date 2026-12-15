import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/playlist_stats.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/download_prompt.dart';
import '../widgets/mini_player.dart';
import '../widgets/playlist_actions.dart';
import '../widgets/track_actions.dart';
import 'playlist_builder_screen.dart';
import '../widgets/toast.dart';

class PlaylistScreen extends StatefulWidget {
  final String id;
  const PlaylistScreen({super.key, required this.id});
  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  bool _selecting = false;
  final Set<int> _picked = {};

  void _undoBar(String text, VoidCallback undo) {
    final m = ScaffoldMessenger.of(context);
    m.clearSnackBars();
    m.toast(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(label: 'Undo', onPressed: undo),
    ));
  }

  Future<void> _rename(Playlist p) async {
    final name = await askName(context, title: 'Rename playlist', initial: p.name, action: 'Save');
    if (name != null) await UserService.renamePlaylist(p.id, name);
  }

  Future<void> _delete(Playlist p) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    await UserService.deletePlaylist(p.id);
    nav.pop();
    messenger.clearSnackBars();
    messenger.toast(SnackBar(
      content: Text('Deleted ${p.name}'),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(label: 'Undo', onPressed: () => UserService.restorePlaylist(p)),
    ));
  }

  void _removeOne(Playlist p, Track t) {
    final before = p.tracks;
    UserService.removeFromPlaylist(p.id, t.id);
    _undoBar('Removed ${t.title}', () => UserService.replacePlaylistTracks(p.id, before));
  }

  void _stop() => setState(() {
        _selecting = false;
        _picked.clear();
      });

  Future<void> _removePicked(Playlist p) async {
    final before = p.tracks;
    final n = _picked.length;
    await UserService.removeIndexes(p.id, {..._picked});
    _stop();
    _undoBar('Removed $n ${n == 1 ? 'song' : 'songs'}', () => UserService.replacePlaylistTracks(p.id, before));
  }

  Future<void> _movePicked(Playlist p) async {
    final messenger = ScaffoldMessenger.of(context);
    final target = await pickPlaylistSheet(context, exclude: p.id);
    if (target == null) return;
    final chosen = [for (final i in _picked.toList()..sort()) p.tracks[i]];
    await UserService.addTracksToPlaylist(target, chosen);
    await UserService.removeIndexes(p.id, {..._picked});
    _stop();
    messenger.toast(SnackBar(content: Text('Moved ${chosen.length} ${chosen.length == 1 ? 'song' : 'songs'}')));
  }

  Widget _pickRow(ColorScheme cs, Playlist p, int i) {
    final t = p.tracks[i];
    final on = _picked.contains(i);
    return InkWell(
      onTap: () => setState(() => on ? _picked.remove(i) : _picked.add(i)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: on ? cs.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: on ? cs.primary : cs.outline, width: 1.6),
            ),
            child: on ? Icon(Icons.check_rounded, size: 17, color: cs.onPrimary) : null,
          ),
          const SizedBox(width: 14),
          Cover(t.art, size: 48, radius: 8),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _selectBar(ColorScheme cs, Playlist p) {
    Widget action(IconData icon, String label, VoidCallback? onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: onTap == null ? cs.onSurfaceVariant : cs.onSurface),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: onTap == null ? cs.onSurfaceVariant : cs.onSurface)),
              ]),
            ),
          ),
        );
    final has = _picked.isNotEmpty;
    return Material(
      color: cs.surface,
      child: SafeArea(
        child: Row(children: [
          action(Icons.drive_file_move_outline, 'Move', has ? () => _movePicked(p) : null),
          action(Icons.download_rounded, 'Download', has ? () => downloadMany(context, [for (final i in _picked.toList()..sort()) p.tracks[i]]) : null),
          action(Icons.remove_circle_outline, 'Remove', has ? () => _removePicked(p) : null),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<List<Playlist>>(
      valueListenable: UserService.playlists,
      builder: (_, lists, __) {
        final p = lists.where((x) => x.id == widget.id).firstOrNull;
        if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        _picked.removeWhere((i) => i >= p.tracks.length);
        return PopScope(
          canPop: !_selecting,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _selecting) _stop();
          },
          child: Scaffold(
            bottomNavigationBar: _selecting
                ? _selectBar(cs, p)
                : const SafeArea(child: MiniPlayer()),
            appBar: AppBar(
              leading: _selecting ? IconButton(onPressed: _stop, icon: const Icon(Icons.close_rounded)) : null,
              title: Text(_selecting ? '${_picked.length} selected' : p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: _selecting
                  ? [
                      TextButton(
                        onPressed: () => setState(() {
                          if (_picked.length == p.tracks.length) {
                            _picked.clear();
                          } else {
                            _picked
                              ..clear()
                              ..addAll(List.generate(p.tracks.length, (i) => i));
                          }
                        }),
                        child: Text(_picked.length == p.tracks.length ? 'Clear' : 'Select all'),
                      ),
                    ]
                  : [
                      if (p.tracks.isNotEmpty) IconButton(tooltip: 'Select songs', onPressed: () => setState(() => _selecting = true), icon: const Icon(Icons.checklist_rounded)),
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'rename') {
                            _rename(p);
                          } else if (v == 'add') {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistBuilderScreen(targetId: p.id)));
                          } else if (v == 'share') {
                            showExportSheet(context, p);
                          } else if (v == 'pin') {
                            UserService.setPinned(p.id, !p.pinned);
                          } else if (v == 'folder') {
                            showFolderSheet(context, p);
                          } else if (v == 'collab') {
                            makeCollaborativeFlow(context, p);
                          } else if (v == 'dupes') {
                            removeDuplicatesFlow(context, p);
                          } else if (v == 'download') {
                            downloadMany(context, p.tracks);
                          } else {
                            _delete(p);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'share', child: Text('Share or export')),
                          const PopupMenuItem(value: 'collab', child: Text('Make collaborative')),
                          PopupMenuItem(value: 'pin', child: Text(p.pinned ? 'Unpin' : 'Pin to top')),
                          const PopupMenuItem(value: 'folder', child: Text('Move to folder')),
                          const PopupMenuItem(value: 'dupes', child: Text('Merge repeated songs')),
                          const PopupMenuItem(value: 'add', child: Text('Add more songs')),
                          const PopupMenuItem(value: 'download', child: Text('Download all')),
                          const PopupMenuItem(value: 'rename', child: Text('Rename')),
                          const PopupMenuItem(value: 'delete', child: Text('Delete playlist')),
                        ],
                      ),
                    ],
            ),
            body: p.tracks.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('This playlist is empty.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistBuilderScreen(targetId: p.id))),
                          child: const Text('Add songs'),
                        ),
                      ]),
                    ),
                  )
                : Column(children: [
                    if (!_selecting)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: Row(children: [
                          Expanded(child: Text('${p.tracks.length} songs', style: mono(context, size: 13))),
                          IconButton(onPressed: () => showExportSheet(context, p), icon: const Icon(Icons.ios_share_rounded)),
                          IconButton(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistBuilderScreen(targetId: p.id))),
                            icon: const Icon(Icons.playlist_add_rounded),
                          ),
                          IconButton(onPressed: () => downloadMany(context, p.tracks), icon: const Icon(Icons.download_rounded)),
                          FilledButton.icon(
                            onPressed: () {
                              PlaylistStats.bump(p.id);
                              PlayerService.i.play(p.tracks, 0);
                            },
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play'),
                          ),
                        ]),
                      ),
                    Expanded(
                      child: _selecting
                          ? ListView.builder(itemCount: p.tracks.length, itemBuilder: (_, i) => _pickRow(cs, p, i))
                          : ReorderableListView.builder(
                              buildDefaultDragHandles: false,
                              footer: _Suggestions(key: ValueKey('s-${p.tracks.length}'), playlist: p),
                              itemCount: p.tracks.length,
                              onReorder: (o, n) => UserService.reorderPlaylist(p.id, o, n),
                              itemBuilder: (_, i) {
                                final t = p.tracks[i];
                                return Row(key: ValueKey('${t.id}#$i'), children: [
                                  Expanded(
                                    child: TrackTile(
                                      track: t,
                                      list: p.tracks,
                                      index: i,
                                      onPlayed: () => PlaylistStats.bump(p.id),
                                      onRemove: () => _removeOne(p, t),
                                    ),
                                  ),
                                  ReorderableDragStartListener(
                                    index: i,
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(4, 0, 16, 0),
                                      child: Icon(Icons.drag_handle, color: cs.onSurfaceVariant),
                                    ),
                                  ),
                                ]);
                              },
                            ),
                    ),
                  ]),
          ),
        );
      },
    );
  }
}

class _Suggestions extends StatefulWidget {
  final Playlist playlist;
  const _Suggestions({super.key, required this.playlist});
  @override
  State<_Suggestions> createState() => _SuggestionsState();
}

class _SuggestionsState extends State<_Suggestions> {
  late final Future<List<Track>> _f = _load();

  Future<List<Track>> _load() async {
    final tracks = widget.playlist.tracks;
    if (tracks.isEmpty) return [];
    final have = tracks.map((t) => t.id).toSet();
    final seeds = tracks.reversed.take(2).toList();
    final lists = await Future.wait([for (final s in seeds) MusicApi.related(s)]);
    final out = <Track>[];
    for (final l in lists) {
      for (final t in l) {
        if (have.add(t.id)) out.add(t);
      }
    }
    return out.take(10).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FutureBuilder<List<Track>>(
      future: _f,
      builder: (_, s) {
        final list = s.data ?? [];
        if (list.isEmpty) return const SizedBox(height: 24);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 18),
          const SectionTitle('Suggested songs', subtitle: 'Based on this playlist'),
          for (var i = 0; i < list.length; i++)
            Row(children: [
              Expanded(child: TrackTile(track: list[i], list: list, index: i)),
              IconButton(
                onPressed: () async {
                  await UserService.addTracksToPlaylist(widget.playlist.id, [list[i]]);
                },
                icon: Icon(Icons.add_circle_outline_rounded, color: cs.primary),
              ),
            ]),
          const SizedBox(height: 24),
        ]);
      },
    );
  }
}

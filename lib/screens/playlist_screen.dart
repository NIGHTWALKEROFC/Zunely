import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/music_api.dart';
import '../services/shared_playlists.dart';
import '../services/player_service.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import 'playlist_builder_screen.dart';
import '../widgets/track_actions.dart';

class PlaylistScreen extends StatelessWidget {
  final String id;
  const PlaylistScreen({super.key, required this.id});

  Future<void> _rename(BuildContext context, Playlist p) async {
    final name = await askName(context, title: 'Rename playlist', initial: p.name, action: 'Save');
    if (name != null) await UserService.renamePlaylist(p.id, name);
  }

  Future<void> _delete(BuildContext context, Playlist p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete playlist?'),
        content: Text('"${p.name}" will be removed. Your songs are not deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await UserService.deletePlaylist(p.id);
      if (context.mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<List<Playlist>>(
      valueListenable: UserService.playlists,
      builder: (_, lists, __) {
        final p = lists.where((x) => x.id == id).firstOrNull;
        if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        return Scaffold(
          bottomNavigationBar: const SafeArea(child: MiniPlayer()),
          appBar: AppBar(
            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'rename') {
                    _rename(context, p);
                  } else if (v == 'add') {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistBuilderScreen(targetId: p.id)));
                  } else if (v == 'share') {
                    SharedPlaylists.share(context, p);
                  } else if (v == 'download') {
                    for (final t in p.tracks) {
                      DownloadService.i.cache(t);
                    }
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Downloading playlist')));
                  } else {
                    _delete(context, p);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'share', child: Text('Share')),
                  PopupMenuItem(value: 'add', child: Text('Add more songs')),
                  PopupMenuItem(value: 'download', child: Text('Download all')),
                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                  PopupMenuItem(value: 'delete', child: Text('Delete playlist')),
                ],
              ),
            ],
          ),
          body: p.tracks.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('This playlist is empty.',
                          textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => PlaylistBuilderScreen(targetId: p.id))),
                        child: const Text('Add songs'),
                      ),
                    ]),
                  ),
                )
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(children: [
                      Expanded(child: Text('${p.tracks.length} songs', style: mono(context, size: 13))),
                      OutlinedButton.icon(
                        onPressed: () => PlayerService.i.play([...p.tracks]..shuffle(), 0),
                        icon: const Icon(Icons.shuffle_rounded, size: 18),
                        label: const Text('Shuffle'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => PlayerService.i.play(p.tracks, 0),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Play'),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: ReorderableListView.builder(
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
                              onRemove: () => UserService.removeFromPlaylist(p.id, t.id),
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

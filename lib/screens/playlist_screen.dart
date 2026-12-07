import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../services/player_service.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/track_actions.dart';

class PlaylistScreen extends StatelessWidget {
  final String id;
  const PlaylistScreen({super.key, required this.id});

  Future<void> _rename(BuildContext context, Playlist p) async {
    final name = await askName(context, title: 'Rename playlist', initial: p.name);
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
          appBar: AppBar(
            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              PopupMenuButton<String>(
                onSelected: (v) => v == 'rename' ? _rename(context, p) : _delete(context, p),
                itemBuilder: (_) => const [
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
                    child: Text('Empty for now. Use the ⋮ menu on any song to add it here.',
                        textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  ),
                )
              : Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(children: [
                      Expanded(child: Text('${p.tracks.length} songs', style: mono(context, size: 13))),
                      OutlinedButton.icon(
                        onPressed: () => PlayerService.i.play([...p.tracks]..shuffle(), 0),
                        icon: const Icon(Icons.shuffle, size: 18),
                        label: const Text('Shuffle'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => PlayerService.i.play(p.tracks, 0),
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Play'),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: ReorderableListView.builder(
                      buildDefaultDragHandles: false,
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

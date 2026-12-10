import 'package:flutter/material.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/track_actions.dart';
import 'collection_screen.dart';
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
  int tab = 0;
  static const labels = ['Liked', 'Playlists', 'Downloads', 'Recent'];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
          child: Row(children: [
            const Expanded(
              child: Text('Your library', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -1)),
            ),
            IconButton(
              onPressed: () => showModalBottomSheet(
                context: context,
                showDragHandle: true,
                builder: (sheet) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    ListTile(
                      leading: const Icon(Icons.playlist_add_rounded),
                      title: const Text('New playlist', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Start with an empty playlist'),
                      onTap: () async {
                        Navigator.pop(sheet);
                        final name = await askName(context);
                        if (name != null) {
                          await UserService.createPlaylist(name);
                          if (mounted) setState(() => tab = 1);
                        }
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
                      leading: const Icon(Icons.auto_awesome_rounded),
                      title: const Text('Build for me', style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Pick languages, genres and size'),
                      onTap: () {
                        Navigator.pop(sheet);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const PlaylistBuilderScreen()));
                      },
                    ),
                  ]),
                ),
              ),
              icon: const Icon(Icons.add_rounded, size: 28),
            ),
          ]),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: labels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(labels[i]),
              selected: tab == i,
              showCheckmark: false,
              labelStyle: TextStyle(
                  fontWeight: FontWeight.w700, color: tab == i ? cs.onPrimary : cs.onSurface),
              onSelected: (_) => setState(() => tab = i),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(child: _content(cs)),
      ]),
    );
  }

  Widget _content(ColorScheme cs) {
    if (tab == 0) {
      return ValueListenableBuilder<List<Track>>(
        valueListenable: UserService.likedTracks,
        builder: (_, list, __) => _tracks(list, 'Tap the heart on any song and it lands here.', cs),
      );
    }
    if (tab == 1) return _playlists(cs);
    if (tab == 2) return _downloads(cs);
    return FutureBuilder<List<Track>>(
      future: RecentStore.load(),
      builder: (_, s) => _tracks(s.data ?? [], 'Nothing played yet.', cs),
    );
  }

  Widget _playlists(ColorScheme cs) {
    return ValueListenableBuilder<List<Playlist>>(
      valueListenable: UserService.playlists,
      builder: (_, lists, __) => ListView(children: [
        ValueListenableBuilder<List<Track>>(
          valueListenable: UserService.likedTracks,
          builder: (_, liked, __) => ListTile(
            leading: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [cs.primary, cs.primary.withOpacity(0.45)],
                ),
              ),
              child: Icon(Icons.favorite_rounded, color: cs.onPrimary),
            ),
            title: const Text('Liked songs', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${liked.length} songs'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CollectionScreen(title: 'Liked songs', tracks: liked)),
            ),
          ),
        ),
        for (final p in lists)
          ListTile(
            leading: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
              child: p.tracks.isEmpty ? const Icon(Icons.queue_music_rounded) : Cover(p.tracks.first.art, size: 52),
            ),
            title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${p.tracks.length} songs'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlaylistScreen(id: p.id))),
          ),
        if (lists.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Make a playlist and add songs from the ⋮ menu on any track.',
                textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          ),
      ]),
    );
  }

  Widget _downloads(ColorScheme cs) {
    return ListenableBuilder(
      listenable: DownloadService.i,
      builder: (_, __) {
        final ds = DownloadService.i;
        final list = ds.tracks;
        if (list.isEmpty && ds.progress.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
                'Songs from sources that allow downloads show a Download option in the ⋮ menu. They play without internet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant)),
          );
        }
        return ListView(children: [
          if (list.isNotEmpty) _playBar(list),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              '${(ds.totalBytes / 1048576).toStringAsFixed(1)} MB on this phone'
              '${ds.progress.isEmpty ? '' : ' · ${ds.progress.length} downloading'}',
              style: mono(context, size: 12),
            ),
          ),
          for (var i = 0; i < list.length; i++)
            TrackTile(track: list[i], list: list, index: i, onRemove: () => ds.remove(list[i].id)),
        ]);
      },
    );
  }

  Widget _playBar(List<Track> list) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Row(children: [
          Expanded(child: Text('${list.length} songs', style: mono(context, size: 13))),
          OutlinedButton.icon(
            onPressed: () => PlayerService.i.play([...list]..shuffle(), 0),
            icon: const Icon(Icons.shuffle_rounded, size: 18),
            label: const Text('Shuffle'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => PlayerService.i.play(list, 0),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Play'),
          ),
        ]),
      );

  Widget _tracks(List<Track> list, String empty, ColorScheme cs) {
    if (list.isEmpty) {
      return Center(child: Text(empty, style: TextStyle(color: cs.onSurfaceVariant)));
    }
    return ListView.builder(
      itemCount: list.length + 1,
      itemBuilder: (_, i) => i == 0
          ? _playBar(list)
          : TrackTile(track: list[i - 1], list: list, index: i - 1),
    );
  }
}

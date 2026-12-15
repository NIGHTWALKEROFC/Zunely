import 'dart:async';
import 'package:flutter/material.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../services/follow_service.dart';
import '../services/music_api.dart';
import '../services/player_service.dart';
import '../services/saavn_api.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/album_backdrop.dart';
import '../widgets/common.dart';
import '../widgets/keycap.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_actions.dart';

Route<void> artistRoute(String name, String picture, {String id = ''}) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => ArtistScreen(name: name, picture: picture, id: id),
      transitionsBuilder: (_, a, __, child) {
        final curved = CurvedAnimation(parent: a, curve: easeOutCurve);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved), child: child),
        );
      },
    );

class ArtistScreen extends StatefulWidget {
  final String name;
  final String picture;
  final String id;
  const ArtistScreen({super.key, required this.name, required this.picture, this.id = ''});
  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  String _id = '';
  String _name = '';
  String _picture = '';
  List<Track> _tracks = [];
  List<Collection> _albums = [];
  List<ArtistPick> _related = [];
  bool _loading = true;
  bool _all = false;

  @override
  void initState() {
    super.initState();
    _id = widget.id;
    _name = widget.name;
    _picture = widget.picture;
    Future.delayed(const Duration(milliseconds: 260), _load);
  }

  Future<void> _load() async {
    try {
      if (_id.isEmpty) {
        final found = await SaavnApi.searchArtists(widget.name);
        final want = ArtistImages.key(widget.name);
        final match = found.where((a) => ArtistImages.key(a.name) == want).firstOrNull ?? found.firstOrNull;
        if (match != null) {
          _id = match.id;
          if (!ArtistImages.usable(_picture) && ArtistImages.usable(match.picture)) _picture = match.picture;
        }
      }
      if (_id.isEmpty) {
        final t = await MusicApi.search(widget.name);
        if (mounted) setState(() {
          _tracks = t;
          _loading = false;
        });
        return;
      }
      final detail = await SaavnApi.artist(_id);
      if (!mounted) return;
      setState(() {
        if (detail != null) {
          if (detail.title.isNotEmpty) _name = detail.title;
          if (!ArtistImages.usable(_picture) && ArtistImages.usable(detail.art)) _picture = detail.art;
          _tracks = detail.tracks;
          _albums = detail.albums;
        }
        _loading = false;
      });
      unawaited(SaavnApi.similarArtists(_id).then((r) {
        if (mounted) setState(() => _related = r.where((a) => ArtistImages.key(a.name) != ArtistImages.key(_name)).take(14).toList());
      }));
      final all = await SaavnApi.artistSongs(_id, max: 400);
      if (!mounted || all.isEmpty) return;
      final seen = <String>{};
      setState(() => _tracks = [
            for (final t in [..._tracks, ...all])
              if (seen.add(t.id)) t
          ]);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _header(ColorScheme cs) {
    final list = _tracks;
    return Column(children: [
      EnterStagger(index: 0, child: Center(child: ArtistAvatar(name: _name, url: _picture, size: 168))),
      EnterStagger(
        index: 1,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Text(_name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.85)),
        ),
      ),
      EnterStagger(
        index: 2,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(list.isEmpty ? 'Artist' : 'Artist  ·  ${list.length} songs', style: TextStyle(color: cs.onSurfaceVariant)),
        ),
      ),
      if (list.isNotEmpty)
        EnterStagger(
          index: 3,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Keycap(width: 48, height: 48, radius: 16, onTap: () => showAddManyToPlaylist(context, list, name: _name), child: const Icon(Icons.playlist_add_rounded)),
            const SizedBox(width: 10),
            Keycap(width: 48, height: 48, radius: 16, onTap: () => PlayerService.i.play([...list]..shuffle(), 0), child: const Icon(Icons.shuffle_rounded)),
            if (_id.isNotEmpty) ...[
              const SizedBox(width: 10),
              ListenableBuilder(
                listenable: FollowService.i,
                builder: (_, __) {
                  final on = FollowService.i.isFollowing(_id);
                  return Keycap(
                    height: 48,
                    radius: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    onTap: () => FollowService.i.toggle(_id, _name, _picture),
                    child: Text(on ? 'Following' : 'Follow', style: TextStyle(color: on ? cs.primary : null)),
                  );
                },
              ),
            ],
            const SizedBox(width: 10),
            Keycap(
              accent: true,
              height: 48,
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              onTap: () => PlayerService.i.play(list, 0),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.play_arrow_rounded), SizedBox(width: 4), Text('Play')]),
            ),
          ]),
        ),
      const SizedBox(height: 22),
    ]);
  }

  Widget _relatedRow(ColorScheme cs) {
    if (_related.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionTitle('Fans also like'),
        SizedBox(
          height: 136,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _related.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) {
              final a = _related[i];
              return Pressable(
                scale: 0.95,
                onTap: () => Navigator.push(context, artistRoute(a.name, a.picture, id: a.id)),
                child: SizedBox(
                  width: 96,
                  child: Column(children: [
                    ArtistAvatar(name: a.name, url: a.picture, size: 96),
                    const SizedBox(height: 9),
                    Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = _tracks;
    final shown = _all ? list.length : list.length.clamp(0, 10);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: AlbumBackdrop(
        art: _picture,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(child: SizedBox(height: MediaQuery.of(context).padding.top + kToolbarHeight)),
            SliverToBoxAdapter(child: _header(cs)),
            if (_loading)
              const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())))
            else if (list.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('No songs found for this artist.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                ),
              )
            else ...[
              const SliverToBoxAdapter(child: SectionTitle('Popular')),
              SliverList.builder(
                itemCount: shown,
                itemBuilder: (_, i) => TrackTile(track: list[i], list: list, index: i, numbered: true),
              ),
              if (list.length > 10)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(onPressed: () => setState(() => _all = !_all), child: Text(_all ? 'Show less' : 'Show all ${list.length} songs')),
                    ),
                  ),
                ),
            ],
            SliverToBoxAdapter(child: _relatedRow(cs)),
            if (_albums.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(padding: const EdgeInsets.only(top: 26), child: CollectionRow(title: 'Albums', loader: () async => _albums)),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 28)),
          ],
        ),
      ),
    );
  }
}

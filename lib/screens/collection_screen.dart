import 'package:flutter/material.dart';
import '../models/collection.dart';
import '../models/track.dart';
import '../services/download_service.dart';
import '../services/player_service.dart';
import '../services/saavn_api.dart';
import '../services/user_service.dart';
import '../widgets/common.dart';
import '../widgets/mini_player.dart';
import '../widgets/track_actions.dart';

class CollectionScreen extends StatefulWidget {
  final Collection? remote;
  final String title;
  final String subtitle;
  final String art;
  final Future<List<Track>> Function()? loader;
  final List<Track>? tracks;

  const CollectionScreen({
    super.key,
    this.remote,
    this.title = '',
    this.subtitle = '',
    this.art = '',
    this.loader,
    this.tracks,
  });

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  late String title = widget.remote?.title ?? widget.title;
  late String subtitle = widget.remote?.subtitle ?? widget.subtitle;
  late String art = widget.remote?.art ?? widget.art;
  List<Track>? list;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<Track> out = [];
    final r = widget.remote;
    if (r != null) {
      final d = r.isAlbum ? await SaavnApi.album(r.id) : await SaavnApi.playlist(r.id);
      if (d != null) {
        out = d.tracks;
        if (d.title.isNotEmpty) title = d.title;
        if (d.subtitle.isNotEmpty) subtitle = d.subtitle;
        if (d.art.isNotEmpty) art = d.art;
      }
    } else if (widget.tracks != null) {
      out = widget.tracks!;
    } else if (widget.loader != null) {
      out = await widget.loader!();
    }
    if (art.isEmpty && out.isNotEmpty) art = out.first.art;
    if (!mounted) return;
    setState(() {
      list = out;
      failed = out.isEmpty;
    });
  }

  Future<void> _save() async {
    final l = list;
    if (l == null || l.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final name = await askName(context, initial: title, action: 'Save');
    if (name == null) return;
    await UserService.createPlaylistWith(name, l);
    messenger.showSnackBar(SnackBar(content: Text('Saved $name to your library')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l = list;
    final size = MediaQuery.of(context).size.width * 0.58;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: Tinted(
        art: art,
        height: 460,
        child: l == null
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
                padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + kToolbarHeight, bottom: 28),
                itemCount: l.isEmpty ? 2 : l.length + 1,
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Column(children: [
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 30, offset: Offset(0, 14))],
                        ),
                        child: Cover(art, size: size, radius: 16),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.1)),
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14)),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
                        child: Row(children: [
                          Text('${l.length} songs', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                          const Spacer(),
                          IconButton(
                            onPressed: l.isEmpty ? null : _save,
                            icon: const Icon(Icons.library_add_outlined),
                          ),
                          IconButton(
                            onPressed: l.isEmpty
                                ? null
                                : () {
                                    for (final t in l) {
                                      DownloadService.i.cache(t);
                                    }
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(const SnackBar(content: Text('Downloading songs')));
                                  },
                            icon: const Icon(Icons.download_rounded),
                          ),
                          IconButton(
                            onPressed: l.isEmpty ? null : () => PlayerService.i.play([...l]..shuffle(), 0),
                            icon: const Icon(Icons.shuffle_rounded),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                            child: IconButton(
                              onPressed: l.isEmpty ? null : () => PlayerService.i.play(l, 0),
                              iconSize: 32,
                              color: cs.onPrimary,
                              icon: const Icon(Icons.play_arrow_rounded),
                            ),
                          ),
                        ]),
                      ),
                    ]);
                  }
                  if (l.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(failed ? 'Nothing to show here right now.' : '',
                          textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                    );
                  }
                  return TrackTile(track: l[i - 1], list: l, index: i - 1);
                },
              ),
      ),
    );
  }
}

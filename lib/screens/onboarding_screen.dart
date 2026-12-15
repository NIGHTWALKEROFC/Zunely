import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../core/catalog.dart';
import '../models/track.dart';
import '../services/saavn_api.dart';
import '../services/settings_service.dart';
import 'import_screen.dart';
import '../widgets/setup_animation.dart';
import '../widgets/artist_avatar.dart';
import '../widgets/common.dart';
import '../widgets/keycap.dart';
import '../services/user_service.dart';

class OnboardingScreen extends StatefulWidget {
  final bool editing;
  const OnboardingScreen({super.key, this.editing = false});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  final Set<String> languages = {};
  final Set<String> genres = {};
  final Set<String> artists = {};
  List<ArtistPick> pool = [];
  List<ArtistPick>? found;
  final _search = TextEditingController();
  final _debounce = Debouncer(const Duration(milliseconds: 400));
  String _poolKey = '';
  bool loadingArtists = false;
  bool finishing = false;
  final Map<String, List<ArtistPick>> _similar = {};
  int step = 0;
  bool saving = false;

  late final List<String> steps =
      widget.editing
          ? ['languages', 'genres', 'artists']
          : ['name', 'languages', 'genres', 'artists', 'listening', 'offline', 'import'];

  @override
  void initState() {
    super.initState();
    _name.text = UserService.user.displayName?.split(' ').first ?? '';
    UserService.doc.get().then((d) {
      final m = d.data();
      if (m == null || !mounted) return;
      setState(() {
        if ('${m['name']}'.isNotEmpty) _name.text = '${m['name']}';
        languages.addAll(List<String>.from(m['languages'] ?? []));
        genres.addAll(List<String>.from(m['genres'] ?? []));
        artists.addAll(List<String>.from(m['artists'] ?? []));
      });
    });
    if (widget.editing) {
      Future.delayed(Duration.zero, () {
        if (mounted && steps[step] == 'artists') _loadArtists();
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    _debounce.cancel();
    super.dispose();
  }

  Future<void> _loadArtists() async {
    final key = '${(languages.toList()..sort()).join(',')}|${(genres.toList()..sort()).join(',')}';
    if (key == _poolKey && pool.isNotEmpty) return;
    _poolKey = key;
    setState(() => loadingArtists = true);
    final list = await SaavnApi.discoverArtists(languages.toList(), genres.toList());
    if (!mounted) return;
    setState(() {
      pool = list;
      loadingArtists = false;
    });
  }

  void _onSearch(String q) {
    _debounce.cancel();
    if (q.trim().isEmpty) {
      setState(() => found = null);
      return;
    }
    _debounce.run(() async {
      final r = await SaavnApi.searchArtists(q.trim());
      if (mounted) setState(() => found = r);
    });
  }

  bool get canContinue {
    switch (steps[step]) {
      case 'name':
        return _name.text.trim().isNotEmpty;
      case 'languages':
        return languages.isNotEmpty;
      case 'genres':
        return genres.length >= 3;
      default:
        return true;
    }
  }

  Future<void> _next() async {
    if (step < steps.length - 1) {
      setState(() => step++);
      if (steps[step] == 'artists') _loadArtists();
      return;
    }
    setState(() => saving = true);
    if (!widget.editing) {
      await SettingsService.i.setOfflinePrompted();
      setState(() => finishing = true);
      SaavnApi.setLanguages(languages);
      await Future.wait([
        SaavnApi.home().catchError((_) => const SaavnHome()),
        Future.delayed(const Duration(milliseconds: 4200)),
      ]);
    }
    await UserService.doc.set({
      'name': _name.text.trim(),
      'languages': languages.toList(),
      'genres': genres.toList(),
      'artists': artists.toList(),
      'onboarded': true,
    }, SetOptions(merge: true));
    if (widget.editing && mounted) Navigator.pop(context);
  }

  String _title(String s) {
    switch (s) {
      case 'name':
        return 'What should we call you?';
      case 'languages':
        return 'Which languages do you listen to?';
      case 'genres':
        return 'Pick at least 3 genres';
      case 'listening':
        return 'How do you like to listen?';
      case 'offline':
        return 'How should offline work?';
      case 'import':
        return 'Bring your playlists';
      default:
        return 'Pick some artists you like';
    }
  }

  String _hint(String s) {
    switch (s) {
      case 'name':
        return 'Shown on your home screen.';
      case 'languages':
        return 'Pick one or more. Your home screen leans toward them.';
      case 'genres':
        return 'We use these to build your mixes. You can change them later in Settings.';
      case 'listening':
        return 'You can change all of this later in Settings.';
      case 'offline':
        return 'Pick how songs are saved for when you have no internet. All of this can be changed later.';
      case 'import':
        return 'Optional. Move over playlists from other music apps, or add a friend\'s shared playlist.';
      default:
        return 'Optional, but it makes suggestions better.';
    }
  }

  Widget _chips(Iterable<String> options, Set<String> selected, ColorScheme cs) {
    return SingleChildScrollView(
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options)
          FilterChip(
            label: Text(o),
            selected: selected.contains(o),
            showCheckmark: false,
            selectedColor: cs.primary,
            labelStyle: TextStyle(
                color: selected.contains(o) ? cs.onPrimary : cs.onSurface, fontWeight: FontWeight.w600),
            side: BorderSide(color: cs.outline),
            onSelected: (v) => setState(() => v ? selected.add(o) : selected.remove(o)),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (finishing) return const SetupAnimation();
    final cs = Theme.of(context).colorScheme;
    final s = steps[step];
    final last = step == steps.length - 1;
    return Scaffold(
      appBar: widget.editing ? AppBar(title: const Text('Your music taste')) : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!widget.editing)
              Text('STEP ${step + 1} OF ${steps.length}',
                  style: TextStyle(
                      fontSize: 11, letterSpacing: 1.6, color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text(_title(s),
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.15)),
            const SizedBox(height: 6),
            Text(_hint(s), style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
            const SizedBox(height: 22),
            Expanded(child: _body(s, cs)),
            Row(children: [
              if (step > 0) ...[
                OutlinedButton(onPressed: () => setState(() => step--), child: const Text('Back')),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  onPressed: canContinue && !saving ? _next : null,
                  child: Text(last ? (widget.editing ? 'Save' : 'Start listening') : 'Continue'),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _body(String s, ColorScheme cs) {
    if (s == 'name') {
      return Align(
        alignment: Alignment.topLeft,
        child: TextField(
          controller: _name,
          onChanged: (_) => setState(() {}),
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Your name'),
        ),
      );
    }
    if (s == 'languages') return _chips(Catalog.languages, languages, cs);
    if (s == 'listening') return _listening(cs);
    if (s == 'offline') return _offline(cs);
    if (s == 'import') return _importStep(cs);
    if (s == 'genres') {
      return SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final e in Catalog.genreGroups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 10),
              child: Text(e.key, style: TextStyle(fontWeight: FontWeight.w800, color: cs.onSurfaceVariant)),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final o in e.value)
                FilterChip(
                  label: Text(o),
                  selected: genres.contains(o),
                  showCheckmark: false,
                  selectedColor: cs.primary,
                  labelStyle: TextStyle(
                      color: genres.contains(o) ? cs.onPrimary : cs.onSurface, fontWeight: FontWeight.w600),
                  onSelected: (v) => setState(() => v ? genres.add(o) : genres.remove(o)),
                ),
            ]),
            const SizedBox(height: 14),
          ],
        ]),
      );
    }
    final base = found ?? pool;
    final out = <ArtistPick>[];
    final seen = <String>{};
    void add(ArtistPick a, int depth) {
      if (!seen.add(ArtistImages.key(a.name))) return;
      out.add(a);
      if (depth < 3 && artists.contains(a.name)) {
        for (final x in (_similar[a.id] ?? const <ArtistPick>[]).take(4)) {
          add(x, depth + 1);
        }
      }
    }

    if (found == null) {
      for (final a in artists.where((a) => !pool.any((p) => p.name == a))) {
        add(ArtistPick(a, ''), 0);
      }
    }
    for (final a in base) {
      add(a, 0);
    }
    final shown = out;
    return Column(children: [
      TextField(
        controller: _search,
        onChanged: _onSearch,
        decoration: const InputDecoration(hintText: 'Search artists', prefixIcon: Icon(Icons.search_rounded)),
      ),
      const SizedBox(height: 14),
      Expanded(child: _grid(shown, cs)),
    ]);
  }

  Widget _pref(ColorScheme cs, IconData icon, String title, String sub, bool value, ValueChanged<bool> onChanged) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
        secondary: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: cs.primary.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: cs.primary, size: 21),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(sub),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  Widget _label(String t, [String? sub]) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(sub, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5)),
            ),
        ]),
      );

  Widget _chipRow(ColorScheme cs, List<String> labels, int selected, ValueChanged<int> pick) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (var i = 0; i < labels.length; i++)
        ChoiceChip(
          label: Text(labels[i]),
          selected: selected == i,
          showCheckmark: false,
          labelStyle: TextStyle(fontWeight: FontWeight.w700, color: selected == i ? cs.onPrimary : cs.onSurface),
          onSelected: (_) => pick(i),
        ),
    ]);
  }

  Widget _listening(ColorScheme cs) {
    return ListenableBuilder(
      listenable: SettingsService.i,
      builder: (_, __) {
        final st = SettingsService.i;
        return SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _pref(cs, Icons.wb_twilight_rounded, 'Time of day mixes', 'Calm mornings, energetic afternoons, relaxed nights',
                st.timeMixes, st.setTimeMixes),
            _pref(cs, Icons.all_inclusive_rounded, 'Autoplay', 'Keep playing similar songs when your queue ends',
                st.autoplay, st.setAutoplay),
            _label('Playback quality', 'Auto adjusts to your connection and is recommended'),
            _chipRow(cs, SettingsService.qualityNames, st.quality, st.setQuality),
            const SizedBox(height: 14),
            _pref(cs, Icons.data_saver_on_rounded, 'Data saver', 'Use lower quality on mobile data', st.dataSaver, st.setDataSaver),
          ]),
        );
      },
    );
  }

  Widget _offlineCard(ColorScheme cs, String title, String sub, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: on ? cs.primary.withOpacity(0.12) : cs.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? cs.primary : cs.outlineVariant, width: on ? 1.6 : 1),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 2),
              Text(sub, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, height: 1.3)),
            ]),
          ),
          Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? cs.primary : cs.onSurfaceVariant),
        ]),
      ),
    );
  }

  Widget _offline(ColorScheme cs) {
    return ListenableBuilder(
      listenable: SettingsService.i,
      builder: (_, __) {
        final st = SettingsService.i;
        final mode = st.offlineMode && (st.keepLiked || st.keepPlaylists)
            ? 2
            : st.offlineMode
                ? 0
                : (st.keepLiked || st.keepPlaylists)
                    ? 1
                    : 3;
        Future<void> set(bool played, bool kept) async {
          await st.setOfflineMode(played);
          await st.setKeepLiked(kept);
          await st.setKeepPlaylists(kept);
        }

        return SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _offlineCard(cs, 'Save songs as I play them', 'Anything you listen to is kept for offline use', mode == 0, () => set(true, false)),
            _offlineCard(cs, 'Keep my liked songs and playlists', 'Always ready offline, downloaded in the background', mode == 1, () => set(false, true)),
            _offlineCard(cs, 'Both', 'Saves what you play and keeps your library offline', mode == 2, () => set(true, true)),
            _offlineCard(cs, 'Not now', 'You can turn this on anytime in Settings', mode == 3, () => set(false, false)),
            _label('Download quality', 'You will be asked before a big download starts'),
            _chipRow(cs, SettingsService.qualityNames.sublist(1), st.downloadQuality - 1, (i) => st.setDownloadQuality(i + 1)),
            _label('Download over'),
            _chipRow(cs, const ['Wi-Fi only', 'Wi-Fi and mobile data'], st.wifiOnly ? 0 : 1, (i) => st.setWifiOnly(i == 0)),
            const SizedBox(height: 10),
            _pref(cs, Icons.help_outline_rounded, 'Ask before downloading', 'Confirm quality and network each time', st.askDownload,
                st.setAskDownload),
          ]),
        );
      },
    );
  }

  Widget _importStep(ColorScheme cs) {
    return Align(
      alignment: Alignment.topLeft,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: cs.primary.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(Icons.download_for_offline_outlined, color: cs.primary),
          ),
          const SizedBox(height: 16),
          const Text('Import a playlist', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('Paste a playlist link from another music app, or a code from a friend. You can do this anytime from Library.',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4)),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final done = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const ImportScreen()));
                if (done == true && mounted && !saving) _next();
              },
              icon: const Icon(Icons.link_rounded),
              label: const Text('Import now'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _grid(List<ArtistPick> shown, ColorScheme cs) {
    if (loadingArtists) return const Center(child: CircularProgressIndicator());
    if (shown.isEmpty) {
      return Center(
        child: Text('No artists found', style: TextStyle(color: cs.onSurfaceVariant)),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 12),
      cacheExtent: 600,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, mainAxisSpacing: 14, crossAxisSpacing: 10, childAspectRatio: 0.78),
      itemCount: shown.length,
      itemBuilder: (_, i) {
        final a = shown[i];
        final sel = artists.contains(a.name);
        return RepaintBoundary(
          key: ValueKey(ArtistImages.key(a.name)),
          child: Pressable(
            scale: 0.94,
            onTap: () {
              setState(() => sel ? artists.remove(a.name) : artists.add(a.name));
              if (!sel && a.id.isNotEmpty && !_similar.containsKey(a.id)) {
                SaavnApi.similarArtists(a.id).then((list) {
                  if (mounted && list.isNotEmpty) setState(() => _similar[a.id] = list);
                });
              }
            },
            child: Column(children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) {
                    final d = box.biggest.shortestSide;
                    return Center(
                      child: SizedBox(
                        width: d,
                        height: d,
                        child: Stack(fit: StackFit.expand, children: [
                          ArtistAvatar(name: a.name, url: a.picture, size: d),
                          AnimatedOpacity(
                            opacity: sel ? 1 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: Container(
                              decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary.withOpacity(0.78)),
                              child: AnimatedScale(
                                scale: sel ? 1 : 0.4,
                                duration: const Duration(milliseconds: 320),
                                curve: springCurve,
                                child: Icon(Icons.check_rounded, color: cs.onPrimary, size: 36),
                              ),
                            ),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              Text(a.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        );
      },
    );
  }
}

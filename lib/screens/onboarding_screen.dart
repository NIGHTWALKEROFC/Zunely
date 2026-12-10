import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../core/catalog.dart';
import '../models/track.dart';
import '../services/saavn_api.dart';
import '../services/settings_service.dart';
import 'import_screen.dart';
import '../widgets/common.dart';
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
    if (!widget.editing) await SettingsService.i.setOfflinePrompted();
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
        return 'Offline and downloads';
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
        return 'Choose what Zunely keeps on your phone for when you have no internet.';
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
    final shown = [
      if (found == null) ...artists.where((a) => !pool.any((p) => p.name == a)).map((a) => ArtistPick(a, '')),
      ...base,
    ];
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
            const SizedBox(height: 10),
            const Text('Audio quality', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < SettingsService.qualityNames.length; i++)
                ChoiceChip(
                  label: Text(SettingsService.qualityNames[i]),
                  selected: st.quality == i,
                  showCheckmark: false,
                  labelStyle: TextStyle(fontWeight: FontWeight.w700, color: st.quality == i ? cs.onPrimary : cs.onSurface),
                  onSelected: (_) => st.setQuality(i),
                ),
            ]),
            const SizedBox(height: 8),
            Text('Auto matches your connection.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
            const SizedBox(height: 18),
            Row(children: [
              const Expanded(child: Text('Crossfade', style: TextStyle(fontWeight: FontWeight.w800))),
              Text(st.crossfade == 0 ? 'Off' : '${st.crossfade} s', style: TextStyle(color: cs.onSurfaceVariant)),
            ]),
            Slider(
              value: st.crossfade.toDouble(),
              min: 0,
              max: 12,
              divisions: 12,
              onChanged: (v) => st.setCrossfade(v.round()),
            ),
          ]),
        );
      },
    );
  }

  Widget _offline(ColorScheme cs) {
    return ListenableBuilder(
      listenable: SettingsService.i,
      builder: (_, __) {
        final st = SettingsService.i;
        return SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _pref(cs, Icons.offline_pin_rounded, 'Offline mode', 'Save the songs you play on this phone', st.offlineMode,
                (v) async {
              await st.setOfflineMode(v);
              await st.setOfflinePrompted();
            }),
            _pref(cs, Icons.favorite_border_rounded, 'Keep liked songs', 'Always available offline', st.keepLiked,
                st.setKeepLiked),
            _pref(cs, Icons.queue_music_rounded, 'Keep playlists', 'Always available offline', st.keepPlaylists,
                st.setKeepPlaylists),
            _pref(cs, Icons.wifi_rounded, 'Wi-Fi only', 'Download only when connected to Wi-Fi', st.wifiOnly, st.setWifiOnly),
            const SizedBox(height: 10),
            const Text('Storage limit', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final mb in const [512, 1024, 2048, 4096])
                ChoiceChip(
                  label: Text(mb >= 1024 ? '${mb ~/ 1024} GB' : '$mb MB'),
                  selected: st.storageLimitMb == mb,
                  showCheckmark: false,
                  labelStyle:
                      TextStyle(fontWeight: FontWeight.w700, color: st.storageLimitMb == mb ? cs.onPrimary : cs.onSurface),
                  onSelected: (_) => st.setStorageLimit(mb),
                ),
            ]),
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
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ImportScreen())),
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
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, mainAxisSpacing: 14, crossAxisSpacing: 10, childAspectRatio: 0.78),
      itemCount: shown.length,
      itemBuilder: (_, i) {
        final a = shown[i];
        final sel = artists.contains(a.name);
        return GestureDetector(
          onTap: () => setState(() => sel ? artists.remove(a.name) : artists.add(a.name)),
          child: Column(children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 1,
                child: Stack(fit: StackFit.expand, children: [
                  ClipOval(
                    child: a.picture.isEmpty
                        ? Container(color: cs.surfaceContainerHighest, child: const Icon(Icons.person))
                        : Image.network(a.picture,
                            fit: BoxFit.cover,
                            cacheWidth: 200,
                            errorBuilder: (_, __, ___) => Container(color: cs.surfaceContainerHighest)),
                  ),
                  if (sel)
                    Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary.withOpacity(0.75)),
                      child: Icon(Icons.check, color: cs.onPrimary, size: 34),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Text(a.name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        );
      },
    );
  }
}

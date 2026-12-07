import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/music_api.dart';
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
  int step = 0;
  bool saving = false;

  late final List<String> steps =
      widget.editing ? ['languages', 'genres', 'artists'] : ['name', 'languages', 'genres', 'artists'];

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
    MusicApi.popularArtists().then((a) {
      if (mounted) setState(() => pool = a);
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
      return;
    }
    setState(() => saving = true);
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
    if (s == 'languages') return _chips(MusicApi.languages, languages, cs);
    if (s == 'genres') return _chips(MusicApi.genres, genres, cs);
    final shown = [
      ...artists.where((a) => !pool.any((p) => p.name == a)).map((a) => ArtistPick(a, '')),
      ...pool,
    ];
    if (shown.isEmpty) return const Center(child: CircularProgressIndicator());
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

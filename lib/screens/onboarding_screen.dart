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
  final Set<String> genres = {};
  final Set<String> artists = {};
  List<ArtistPick> pool = [];
  int step = 0;
  bool saving = false;

  late final List<String> steps = widget.editing ? ['genres', 'artists'] : ['name', 'genres', 'artists'];

  @override
  void initState() {
    super.initState();
    _name.text = UserService.user.displayName?.split(' ').first ?? '';
    UserService.doc.get().then((d) {
      final m = d.data();
      if (m == null || !mounted) return;
      setState(() {
        if ('${m['name']}'.isNotEmpty) _name.text = '${m['name']}';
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
      'genres': genres.toList(),
      'artists': artists.toList(),
      'onboarded': true,
    }, SetOptions(merge: true));
    if (widget.editing && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = steps[step];
    final last = step == steps.length - 1;
    return Scaffold(
      appBar: widget.editing
          ? AppBar(title: const Text('Your music taste'))
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (!widget.editing)
              Text('STEP ${step + 1} OF ${steps.length}',
                  style: TextStyle(fontSize: 11, letterSpacing: 1.6, color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text(
              s == 'name' ? 'What should we call you?' : s == 'genres' ? 'Pick at least 3 genres' : 'Pick some artists you like',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.15),
            ),
            const SizedBox(height: 6),
            Text(
              s == 'name'
                  ? 'Shown on your home screen.'
                  : s == 'genres'
                      ? 'We use these to build your home screen. You can change them later in Settings.'
                      : 'Optional, but it makes suggestions better.',
              style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 22),
            Expanded(child: _body(s, cs)),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: canContinue && !saving ? _next : null,
                child: Text(last ? (widget.editing ? 'Save' : 'Start listening') : 'Continue'),
              ),
            ),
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
    if (s == 'genres') {
      return SingleChildScrollView(
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in MusicApi.genres)
            FilterChip(
              label: Text(g),
              selected: genres.contains(g),
              showCheckmark: false,
              selectedColor: cs.primary,
              labelStyle: TextStyle(
                  color: genres.contains(g) ? cs.onPrimary : cs.onSurface, fontWeight: FontWeight.w600),
              side: BorderSide(color: cs.outline),
              onSelected: (v) => setState(() => v ? genres.add(g) : genres.remove(g)),
            ),
        ]),
      );
    }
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
                        : Image.network(a.picture, fit: BoxFit.cover, cacheWidth: 200, errorBuilder: (_, __, ___) => Container(color: cs.surfaceContainerHighest)),
                  ),
                  if (sel)
                    Container(
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: cs.primary.withOpacity(0.75)),
                      child: Icon(Icons.check, color: cs.onPrimary, size: 34),
                    ),
                ]),
              ),
            ),
            const SizedBox(height: 6),
            Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        );
      },
    );
  }
}

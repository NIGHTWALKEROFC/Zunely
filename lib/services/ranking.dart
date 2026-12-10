import '../models/track.dart';

class Ranking {
  static const _weights = {
    'JioSaavn': 5.0,
    'YouTube Music': 4.4,
    'YouTube': 3.5,
    'Audius': 2.0,
    'Jamendo': 2.0,
    'Archive': 1.0,
    'Openverse': 1.0,
  };

  static const _variants = [
    'karaoke', 'instrumental', 'remix', 'slowed', 'reverb', 'cover', '8d', 'nightcore',
    'sped up', 'mashup', 'lofi', 'lo fi', 'live', 'unplugged', 'version', 'tribute',
  ];

  static String norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N} ]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String baseTitle(String s) {
    var t = s
        .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'\bfrom\s+".*$', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'\s+-\s+.*$'), ' ');
    t = norm(t);
    return t.isEmpty ? norm(s) : t;
  }

  static int _distance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        cur[j] = [cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + cost].reduce((x, y) => x < y ? x : y);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static bool close(String word, String hay) {
    if (hay.contains(word)) return true;
    if (word.length < 4) return false;
    final allowed = word.length >= 8 ? 2 : 1;
    for (final h in hay.split(' ')) {
      if ((h.length - word.length).abs() > allowed) continue;
      if (_distance(word, h) <= allowed) return true;
    }
    return false;
  }

  static List<String> artistNames(String artist) => [
        for (final a in artist.split(RegExp(r'\s*(?:,|&|/|\bfeat\.?\b|\bft\.?\b| x )\s*', caseSensitive: false)))
          if (a.trim().isNotEmpty) a.trim()
      ];

  static String firstArtist(String artist) {
    final n = artistNames(artist);
    return n.isEmpty ? '' : n.first;
  }

  static String key(Track t) => '${baseTitle(t.title)}|${norm(firstArtist(t.artist))}';

  static double _quality(Track t) {
    var q = _weights[t.source] ?? 1.0;
    if (t.art.isNotEmpty) q += 0.4;
    if (t.seconds >= 60 && t.seconds <= 600) q += 0.3;
    if (t.artist.toLowerCase().startsWith('unknown')) q -= 0.8;
    return q;
  }

  static double score(String query, Track t, int position) {
    final q = norm(query);
    final tokens = q.split(' ').where((e) => e.isNotEmpty).toList();
    final title = baseTitle(t.title);
    final rawTitle = norm(t.title);
    final artist = norm(t.artist);
    final hay = '$rawTitle $artist';
    var s = 0.0;
    if (tokens.isNotEmpty) {
      var hit = 0;
      for (final w in tokens) {
        if (close(w, hay)) hit++;
      }
      s += 4.0 * hit / tokens.length;
      if (hit == tokens.length) s += 1.5;
      if (title == q) s += 4;
      else if (title.startsWith(q)) s += 2;
      else if (rawTitle.contains(q)) s += 1;
      if (artist.contains(q)) s += 1.5;
    }
    for (final v in _variants) {
      if (hay.contains(v) && !q.contains(v)) s -= 2.2;
    }
    s += _quality(t) * 0.6;
    s -= position * 0.02;
    return s;
  }

  static List<Track> dedupe(List<Track> list) {
    final best = <String, Track>{};
    final order = <String>[];
    for (final t in list) {
      final k = key(t);
      final cur = best[k];
      if (cur == null) {
        best[k] = t;
        order.add(k);
      } else if (_quality(t) > _quality(cur) + 0.5) {
        best[k] = t;
      }
    }
    return [for (final k in order) best[k]!];
  }

  static List<Track> rank(String query, List<Track> list) {
    final unique = dedupe(list);
    final scored = <MapEntry<Track, double>>[
      for (var i = 0; i < unique.length; i++) MapEntry(unique[i], score(query, unique[i], i))
    ];
    scored.sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in scored) e.key];
  }

  static List<Track> interleave(List<List<Track>> lists) {
    final out = <Track>[];
    final longest = lists.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    for (var i = 0; i < longest; i++) {
      for (final l in lists) {
        if (i < l.length) out.add(l[i]);
      }
    }
    return dedupe(out);
  }
}

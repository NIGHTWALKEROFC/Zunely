import 'dart:math';
import '../models/track.dart';
import 'music_api.dart';
import 'ranking.dart';
import 'taste_service.dart';

class PlaylistBuilder {
  static Future<List<Track>> build({
    required List<String> languages,
    required List<String> genres,
    required List<String> artists,
    required int count,
    Set<String> exclude = const {},
  }) async {
    final langs = languages.isEmpty ? ['English'] : languages;
    final jobs = <Future<List<Track>>>[];
    for (final g in genres.take(6)) {
      jobs.add(MusicApi.genreFeed(g, langs, limit: count));
    }
    for (final a in artists.take(6)) {
      jobs.add(MusicApi.artistTop(a, limit: 30));
    }
    if (jobs.isEmpty) {
      for (final l in langs.take(3)) {
        jobs.add(MusicApi.byLanguage(l));
      }
    }
    final results = await Future.wait(jobs);
    var out = _filter(Ranking.interleave(results), exclude);
    var guard = 0;
    while (out.length < count && guard < 3 && out.isNotEmpty) {
      guard++;
      final seeds = ([...out]..shuffle(Random())).take(3).toList();
      final more = await Future.wait([for (final s in seeds) MusicApi.related(s)]);
      final merged = _filter(Ranking.interleave([out, ...more]), exclude);
      if (merged.length == out.length) break;
      out = merged;
    }
    return out.take(count).toList();
  }

  static List<Track> _filter(List<Track> list, Set<String> exclude) =>
      [for (final t in list) if (!exclude.contains(t.id) && !TasteService.i.wasSkipped(t.id)) t];
}

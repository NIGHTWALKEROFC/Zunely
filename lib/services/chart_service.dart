import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';
import 'music_api.dart';
import 'ranking.dart';

class ChartService {
  static final Map<String, Future<List<Track>>> _cache = {};

  static Future<List<Track>> topSongs(String country, {int limit = 20}) =>
      _cache.putIfAbsent('$country:$limit', () => _load(country, limit));

  static Future<List<Track>> _load(String country, int limit) async {
    try {
      final r = await http
          .get(Uri.https('itunes.apple.com', '/$country/rss/topsongs/limit=$limit/json'))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return [];
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final entries = j is Map && j['feed'] is Map ? (j['feed'] as Map)['entry'] : null;
      if (entries is! List) return [];
      final wanted = <MapEntry<String, String>>[];
      for (final e in entries) {
        if (e is! Map) continue;
        final title = '${(e['im:name'] as Map?)?['label'] ?? ''}';
        final artist = '${(e['im:artist'] as Map?)?['label'] ?? ''}';
        if (title.isNotEmpty) wanted.add(MapEntry(title, artist));
      }
      final out = <Track>[];
      for (var i = 0; i < wanted.length; i += 5) {
        final chunk = wanted.skip(i).take(5).toList();
        final found = await Future.wait([
          for (final w in chunk) MusicApi.search('${w.key} ${w.value}').timeout(const Duration(seconds: 12), onTimeout: () => <Track>[])
        ]);
        for (var k = 0; k < chunk.length; k++) {
          final list = found[k];
          if (list.isEmpty) continue;
          final want = Ranking.baseTitle(chunk[k].key);
          final pick = list.where((t) => Ranking.baseTitle(t.title) == want).firstOrNull ?? list.first;
          out.add(pick);
        }
      }
      return Ranking.dedupe(out);
    } catch (_) {
      return [];
    }
  }

  static void clear() => _cache.clear();
}

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'saavn_api.dart';

class Suggestion {
  final String text;
  final String subtitle;
  final String art;
  final String kind;
  const Suggestion(this.text, {this.subtitle = '', this.art = '', this.kind = 'query'});
}

class SuggestService {
  static final Map<String, List<String>> _cache = {};

  static Future<List<String>> queries(String q) async {
    final key = q.toLowerCase().trim();
    if (key.isEmpty) return [];
    final hit = _cache[key];
    if (hit != null) return hit;
    try {
      final r = await http
          .get(Uri.https('suggestqueries.google.com', '/complete/search', {'client': 'firefox', 'ds': 'yt', 'q': key}))
          .timeout(const Duration(seconds: 4));
      if (r.statusCode != 200) return [];
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final list = j is List && j.length > 1 && j[1] is List ? [for (final s in j[1] as List) '$s'] : <String>[];
      _cache[key] = list;
      return list;
    } catch (_) {
      return [];
    }
  }

  static Future<List<String>> itunes(String q) async {
    try {
      final r = await http
          .get(Uri.https('itunes.apple.com', '/search', {'term': q, 'media': 'music', 'entity': 'song', 'limit': '6'}))
          .timeout(const Duration(seconds: 4));
      if (r.statusCode != 200) return [];
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final list = j is Map && j['results'] is List ? j['results'] as List : <dynamic>[];
      return [
        for (final m in list)
          if (m is Map && m['trackName'] != null) '${m['trackName']} ${m['artistName'] ?? ''}'.trim()
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Suggestion>> live(String q) async {
    final results = await Future.wait([queries(q), SaavnApi.autocomplete(q), itunes(q)]);
    final text = [...(results[0] as List<String>), ...(results[2] as List<String>)];
    final rich = results[1] as List<Suggestion>;
    final out = <Suggestion>[];
    final seen = <String>{};
    for (final r in rich.take(4)) {
      if (seen.add(r.text.toLowerCase())) out.add(r);
    }
    for (final t in text.take(8)) {
      if (seen.add(t.toLowerCase())) out.add(Suggestion(t));
    }
    return out;
  }

  static Future<String?> correction(String q) async {
    var list = await queries(q);
    if (list.isEmpty) list = await itunes(q);
    if (list.isEmpty) return null;
    final want = q.toLowerCase().trim();
    final first = list.first.toLowerCase().trim();
    if (first == want || first.startsWith(want) || want.startsWith(first)) return null;
    return list.first;
  }
}

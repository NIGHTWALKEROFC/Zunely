import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';

class ArtworkService {
  static final Map<String, String> _cache = {};

  static String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static bool _similar(String a, String b) {
    final x = _norm(a);
    final y = _norm(b);
    if (x.isEmpty || y.isEmpty) return false;
    return x.contains(y) || y.contains(x) || x.split(' ').first == y.split(' ').first;
  }

  static Future<String> find(String artist, String title) async {
    final key = _norm('$artist $title');
    final hit = _cache[key];
    if (hit != null) return hit;
    var url = '';
    try {
      final r = await http
          .get(Uri.https('itunes.apple.com', '/search',
              {'term': '$artist $title', 'media': 'music', 'entity': 'song', 'limit': '3'}))
          .timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final results = (jsonDecode(r.body) as Map)['results'];
        if (results is List) {
          for (final m in results) {
            if (_similar('${m['artistName']}', artist) && _similar('${m['trackName']}', title)) {
              url = '${m['artworkUrl100'] ?? ''}'.replaceAll('100x100', '600x600');
              break;
            }
          }
        }
      }
    } catch (_) {}
    _cache[key] = url;
    return url;
  }

  static Future<List<Track>> fill(List<Track> list) async {
    var budget = 12;
    final jobs = <Future<Track>>[];
    for (final t in list) {
      final lookup = t.art.isEmpty && budget > 0 && t.artist != 'Unknown artist' && t.title != 'Untitled';
      if (lookup) {
        budget--;
        jobs.add(find(t.artist, t.title).then((u) => u.isEmpty ? t : t.withArt(u)));
      } else {
        jobs.add(Future.value(t));
      }
    }
    return Future.wait(jobs);
  }
}

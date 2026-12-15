import '../models/track.dart';
import 'music_api.dart';
import 'saavn_api.dart';
import 'track_match.dart';

class TrackFallback {
  static final Map<String, int> _tries = {};

  static Future<Track?> find(Track bad) async {
    final n = _tries[bad.id] ?? 0;
    if (n >= 2 || bad.title.isEmpty) return null;
    _tries[bad.id] = n + 1;
    final query = '${bad.title} ${bad.artist}';
    final skip = {bad.id};
    try {
      final saavn = await SaavnApi.search(query, n: 10).timeout(const Duration(seconds: 8));
      final hit = TrackMatch.best(bad.title, bad.artist, saavn, exclude: skip);
      if (hit != null) return hit;
      final wide = await MusicApi.search(query).timeout(const Duration(seconds: 14));
      return TrackMatch.best(bad.title, bad.artist, wide, exclude: skip);
    } catch (_) {
      return null;
    }
  }
}

import '../models/track.dart';
import 'ranking.dart';

class TrackMatch {
  static double coverage(String title, Track t) {
    final words = Ranking.baseTitle(title).split(' ').where((w) => w.length > 1).toList();
    if (words.isEmpty) return 0;
    final hay = '${Ranking.baseTitle(t.title)} ${Ranking.norm(t.artist)}';
    final hit = words.where((w) => Ranking.close(w, hay)).length;
    return hit / words.length;
  }

  static Track? best(String title, String artist, List<Track> results, {Set<String> exclude = const {}, double min = 0.7}) {
    final artistKey = Ranking.norm(Ranking.firstArtist(artist));
    Track? pick;
    var top = 0.0;
    for (final t in results.take(10)) {
      if (t.unavailable || exclude.contains(t.id)) continue;
      var score = coverage(title, t);
      if (artistKey.isNotEmpty && Ranking.norm(t.artist).contains(artistKey)) score += 0.4;
      if (Ranking.baseTitle(t.title) == Ranking.baseTitle(title)) score += 0.3;
      if (score > top) {
        top = score;
        pick = t;
      }
    }
    return top >= min ? pick : null;
  }
}

import '../models/track.dart';
import 'ranking.dart';

class PlaylistTools {
  static List<int> duplicateIndexes(List<Track> tracks) {
    final ids = <String>{};
    final songs = <String>{};
    final out = <int>[];
    for (var i = 0; i < tracks.length; i++) {
      final t = tracks[i];
      final sameId = !ids.add(t.id);
      final sameSong = !songs.add(Ranking.key(t));
      if (sameId || sameSong) out.add(i);
    }
    return out;
  }

  static String asText(String name, List<Track> tracks) {
    final b = StringBuffer(name)..writeln();
    for (var i = 0; i < tracks.length; i++) {
      b.writeln('${i + 1}. ${tracks[i].title} - ${tracks[i].artist}');
    }
    return b.toString().trimRight();
  }
}

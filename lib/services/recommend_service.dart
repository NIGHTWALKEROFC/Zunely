import '../models/track.dart';
import 'music_api.dart';
import 'ranking.dart';
import 'taste_service.dart';

class MixSpec {
  final String title;
  final String subtitle;
  final Future<List<Track>> Function() loader;
  const MixSpec(this.title, this.subtitle, this.loader);
}

class TimeSlot {
  final String key;
  final String title;
  final String subtitle;
  final List<String> moods;
  const TimeSlot(this.key, this.title, this.subtitle, this.moods);
}

class Recommender {
  static TimeSlot slot([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h >= 5 && h < 11) return const TimeSlot('morning', 'Calm morning', 'Ease into your day', ['Morning', 'Chill']);
    if (h >= 11 && h < 17) return const TimeSlot('afternoon', 'Afternoon energy', 'Keep the momentum going', ['Workout', 'Happy']);
    if (h >= 17 && h < 21) return const TimeSlot('evening', 'Evening vibes', 'Wind down after the day', ['Road trip', 'Romantic']);
    return const TimeSlot('night', 'Night wind-down', 'Soft and slow for late hours', ['Chill', 'Sleep']);
  }

  static Future<List<Track>> timeMix(TimeSlot slot, List<String> languages) async {
    final lists = await Future.wait([for (final m in slot.moods) MusicApi.genreFeed(m, languages, limit: 30)]);
    return Ranking.interleave(lists).take(40).toList();
  }

  static List<String> artistPool(List<String> picked) {
    final out = <String>[];
    final seen = <String>{};
    for (final a in [...TasteService.i.topArtists(12), ...picked]) {
      if (seen.add(a.toLowerCase())) out.add(a);
    }
    return out;
  }

  static List<MixSpec> dailyMixes(List<String> picked, List<String> languages, List<String> genres) {
    final pool = artistPool(picked);
    final seeds = TasteService.i.seeds(10);
    final out = <MixSpec>[];
    if (pool.length >= 3) {
      final groups = pool.length >= 9 ? 3 : (pool.length / 3).floor().clamp(1, 3);
      for (var i = 0; i < groups; i++) {
        final names = pool.skip(i * 3).take(3).toList();
        final seed = i < seeds.length ? seeds[i] : null;
        out.add(MixSpec('Daily Mix ${i + 1}', names.join(', '), () => MusicApi.artistMix(names, seed: seed)));
      }
    }
    for (var i = 0; out.length < 3 && i < genres.length; i++) {
      final g = genres[i];
      out.add(MixSpec('Daily Mix ${out.length + 1}', g, () => MusicApi.genreFeed(g, languages)));
    }
    return out;
  }
}

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';
import 'cloud_backup.dart';
import 'ranking.dart';

class SongStat {
  final String title;
  final String artist;
  final int plays;
  const SongStat(this.title, this.artist, this.plays);
}

class ListeningStats {
  final int seconds;
  final int plays;
  final List<MapEntry<String, int>> topArtists;
  final List<SongStat> topSongs;
  const ListeningStats(this.seconds, this.plays, this.topArtists, this.topSongs);
}

class StatsStore {
  static const _name = 'listening_stats_v2';
  static String get _key => Account.key(_name);

  static Future<Map<String, dynamic>> _read(SharedPreferences p) async {
    final raw = p.getString(_key);
    if (raw == null) return {'seconds': 0, 'plays': 0, 'artists': {}, 'songs': {}};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> record(Track t, int heard) async {
    final p = await SharedPreferences.getInstance();
    final m = await _read(p);
    m['seconds'] = (m['seconds'] as int) + heard;
    m['plays'] = (m['plays'] as int) + 1;
    final artists = Map<String, dynamic>.from(m['artists'] as Map);
    for (final a in Ranking.artistNames(t.artist).take(3)) {
      artists[a] = ((artists[a] ?? 0) as int) + 1;
    }
    final songs = Map<String, dynamic>.from(m['songs'] as Map);
    final old = songs[t.id] as Map?;
    songs[t.id] = {'t': t.title, 'a': t.artist, 'c': ((old?['c'] ?? 0) as int) + 1};
    if (songs.length > 300) {
      final sorted = songs.entries.toList()
        ..sort((a, b) => ((b.value as Map)['c'] as int).compareTo((a.value as Map)['c'] as int));
      songs
        ..clear()
        ..addEntries(sorted.take(200));
    }
    m['artists'] = artists;
    m['songs'] = songs;
    await p.setString(_key, jsonEncode(m));
    CloudBackup.markDirty();
  }

  static Future<Map<String, dynamic>> export() async {
    final p = await SharedPreferences.getInstance();
    final m = await _read(p);
    List<MapEntry<String, dynamic>> top(Map src, int n, int Function(dynamic) by) {
      final e = Map<String, dynamic>.from(src).entries.toList()..sort((a, b) => by(b.value).compareTo(by(a.value)));
      return e.take(n).toList();
    }

    return {
      's': m['seconds'],
      'p': m['plays'],
      'a': {for (final e in top(m['artists'] as Map, 30, (v) => v as int)) e.key: e.value},
      'g': {for (final e in top(m['songs'] as Map, 30, (v) => (v as Map)['c'] as int)) e.key: e.value},
    };
  }

  static Future<void> restoreFrom(Map<String, dynamic> m) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode({
      'seconds': m['s'] ?? 0,
      'plays': m['p'] ?? 0,
      'artists': m['a'] ?? {},
      'songs': m['g'] ?? {},
    }));
  }

  static Future<ListeningStats> load() async {
    final p = await SharedPreferences.getInstance();
    final m = await _read(p);
    final artists = (Map<String, dynamic>.from(m['artists'] as Map)).entries
        .map((e) => MapEntry(e.key, e.value as int))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final songs = (Map<String, dynamic>.from(m['songs'] as Map)).values
        .map((v) => SongStat('${(v as Map)['t']}', '${v['a']}', v['c'] as int))
        .toList()
      ..sort((a, b) => b.plays.compareTo(a.plays));
    return ListeningStats(m['seconds'] as int, m['plays'] as int, artists.take(5).toList(), songs.take(5).toList());
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';

class PlayEntry {
  final Track track;
  final DateTime at;
  const PlayEntry(this.track, this.at);
}

class PlayLog {
  static String get _key => Account.key('play_log');

  static Future<void> add(Track t) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(_key) ?? [];
    final cutoff = DateTime.now().subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    final kept = <String>[];
    for (final s in list) {
      try {
        if (((jsonDecode(s) as Map)['at'] as num) > cutoff) kept.add(s);
      } catch (_) {}
    }
    kept.insert(0, jsonEncode({'t': t.toMap(), 'at': DateTime.now().millisecondsSinceEpoch}));
    await p.setStringList(_key, kept.take(60).toList());
  }

  static Future<List<PlayEntry>> lastHour() async {
    final p = await SharedPreferences.getInstance();
    final cutoff = DateTime.now().subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    final out = <PlayEntry>[];
    for (final s in p.getStringList(_key) ?? <String>[]) {
      try {
        final m = jsonDecode(s) as Map<String, dynamic>;
        final at = (m['at'] as num).toInt();
        if (at <= cutoff) continue;
        out.add(PlayEntry(Track.fromMap(Map<String, dynamic>.from(m['t'] as Map)), DateTime.fromMillisecondsSinceEpoch(at)));
      } catch (_) {}
    }
    return out;
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}

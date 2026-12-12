import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';

class HistoryEntry {
  final Track track;
  final DateTime at;
  const HistoryEntry(this.track, this.at);
}

class HistoryService {
  static const _limit = 500;

  static String get _key => Account.key('history_v1');

  static Future<void> _lock = Future.value();

  static Future<void> add(Track t) {
    final next = _lock.then((_) async {
      final p = await SharedPreferences.getInstance();
      final list = p.getStringList(_key) ?? [];
      list.insert(0, jsonEncode({'t': t.toMap(), 'a': DateTime.now().millisecondsSinceEpoch}));
      await p.setStringList(_key, list.take(_limit).toList());
    });
    _lock = next.catchError((_) {});
    return next;
  }

  static Future<List<HistoryEntry>> load() async {
    final p = await SharedPreferences.getInstance();
    final out = <HistoryEntry>[];
    for (final s in p.getStringList(_key) ?? <String>[]) {
      try {
        final m = jsonDecode(s) as Map<String, dynamic>;
        out.add(HistoryEntry(
          Track.fromMap(Map<String, dynamic>.from(m['t'] as Map)),
          DateTime.fromMillisecondsSinceEpoch(m['a'] as int),
        ));
      } catch (_) {}
    }
    return out;
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}

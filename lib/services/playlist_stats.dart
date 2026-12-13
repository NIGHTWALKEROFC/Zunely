import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';

class PlaylistStats {
  static final Map<String, int> _counts = {};
  static String _loadedFor = '';

  static String get _key => Account.key('playlist_plays');

  static Future<void> load() async {
    if (_loadedFor == Account.uid) return;
    _loadedFor = Account.uid;
    _counts.clear();
    final p = await SharedPreferences.getInstance();
    try {
      final raw = p.getString(_key);
      if (raw != null) (jsonDecode(raw) as Map).forEach((k, v) => _counts['$k'] = (v as num).toInt());
    } catch (_) {}
  }

  static int count(String id) => _counts[id] ?? 0;

  static Future<void> bump(String id) async {
    _counts[id] = count(id) + 1;
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(_counts));
  }
}

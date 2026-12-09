import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';
import 'cloud_backup.dart';
import 'ranking.dart';

class TasteService {
  TasteService._();
  static final i = TasteService._();

  static const _name = 'taste_v1';
  String get _key => Account.key(_name);
  final Map<String, double> _artists = {};
  final Map<String, String> _names = {};
  final List<Map<String, dynamic>> _seeds = [];
  final List<Map<String, String>> _recent = [];
  final Set<String> _skipped = {};
  int _events = 0;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    _artists.clear();
    _names.clear();
    _seeds.clear();
    _recent.clear();
    _skipped.clear();
    _events = 0;
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      (m['artists'] as Map? ?? {}).forEach((k, v) => _artists['$k'] = (v as num).toDouble());
      (m['names'] as Map? ?? {}).forEach((k, v) => _names['$k'] = '$v');
      _seeds.addAll([for (final s in (m['seeds'] as List? ?? [])) Map<String, dynamic>.from(s as Map)]);
      _recent.addAll([for (final s in (m['recent'] as List? ?? [])) Map<String, String>.from(s as Map)]);
      _skipped.addAll([for (final s in (m['skipped'] as List? ?? [])) '$s']);
      _events = (m['events'] ?? 0) as int;
    } catch (_) {}
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    CloudBackup.markDirty();
    await p.setString(
      _key,
      jsonEncode({
        'artists': _artists,
        'names': _names,
        'seeds': _seeds,
        'recent': _recent,
        'skipped': _skipped.toList(),
        'events': _events,
      }),
    );
  }

  void _bump(Track t, double w) {
    for (final name in Ranking.artistNames(t.artist).take(3)) {
      final k = Ranking.norm(name);
      if (k.isEmpty) continue;
      _artists[k] = (_artists[k] ?? 0) + w;
      _names[k] = name;
    }
    if (++_events % 40 == 0) {
      for (final k in _artists.keys.toList()) {
        final v = _artists[k]! * 0.9;
        if (v < 0.3) {
          _artists.remove(k);
        } else {
          _artists[k] = v;
        }
      }
    }
  }

  void _seed(Track t) {
    _seeds.removeWhere((s) => s['id'] == t.id);
    _seeds.insert(0, t.toMap());
    if (_seeds.length > 30) _seeds.removeRange(30, _seeds.length);
    final first = Ranking.firstArtist(t.artist);
    if (first.isNotEmpty) {
      _recent.removeWhere((r) => r['name'] == first);
      _recent.insert(0, {'name': first, 'art': t.art});
      if (_recent.length > 16) _recent.removeRange(16, _recent.length);
    }
  }

  Future<void> played(Track t) async {
    _bump(t, 1);
    _skipped.remove(t.id);
    _seed(t);
    await _save();
  }

  Future<void> liked(Track t) async {
    _bump(t, 3);
    _seed(t);
    await _save();
  }

  Future<void> skipped(Track t) async {
    _bump(t, -0.4);
    _skipped.add(t.id);
    if (_skipped.length > 200) _skipped.remove(_skipped.first);
    await _save();
  }

  bool wasSkipped(String id) => _skipped.contains(id);

  bool get hasHistory => _artists.isNotEmpty;

  List<String> topArtists(int n) {
    final e = _artists.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    return [for (final x in e.take(n)) _names[x.key] ?? x.key];
  }

  List<Track> seeds(int n) => [for (final s in _seeds.take(n)) Track.fromMap(s)];

  List<MapEntry<String, String>> recentArtists(int n) =>
      [for (final r in _recent.take(n)) MapEntry(r['name'] ?? '', r['art'] ?? '')];

  List<T> weightedPick<T>(List<T> items, int n, Random r) {
    final copy = [...items]..shuffle(r);
    return copy.take(n).toList();
  }

  Map<String, dynamic> export() {
    final top = _artists.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final keep = top.take(40).map((e) => e.key).toSet();
    return {
      'a': {for (final k in keep) k: double.parse(_artists[k]!.toStringAsFixed(1))},
      'n': {for (final k in keep) k: _names[k] ?? k},
      's': _seeds.take(10).toList(),
      'r': _recent.take(10).toList(),
    };
  }

  Future<void> restoreFrom(Map<String, dynamic> m) async {
    _artists.clear();
    _names.clear();
    _seeds.clear();
    _recent.clear();
    (m['a'] as Map? ?? {}).forEach((k, v) => _artists['$k'] = (v as num).toDouble());
    (m['n'] as Map? ?? {}).forEach((k, v) => _names['$k'] = '$v');
    _seeds.addAll([for (final s in (m['s'] as List? ?? [])) Map<String, dynamic>.from(s as Map)]);
    _recent.addAll([for (final s in (m['r'] as List? ?? [])) Map<String, String>.from(s as Map)]);
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode({
      'artists': _artists,
      'names': _names,
      'seeds': _seeds,
      'recent': _recent,
      'skipped': _skipped.toList(),
      'events': _events,
    }));
  }

  Future<void> clear() async {
    _artists.clear();
    _names.clear();
    _seeds.clear();
    _recent.clear();
    _skipped.clear();
    _events = 0;
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}

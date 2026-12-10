import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';
import 'cloud_backup.dart';
import 'history_service.dart';
import 'playlist_builder.dart';
import 'ranking.dart';
import 'user_service.dart';

class SmartRule {
  String field;
  String op;
  String value;
  SmartRule(this.field, this.op, this.value);

  Map<String, String> toMap() => {'f': field, 'o': op, 'v': value};

  factory SmartRule.fromMap(Map m) => SmartRule('${m['f']}', '${m['o']}', '${m['v']}');
}

class SmartGroup {
  List<SmartRule> rules;
  SmartGroup(this.rules);

  Map<String, dynamic> toMap() => {'r': [for (final r in rules) r.toMap()]};

  factory SmartGroup.fromMap(Map m) => SmartGroup([for (final r in (m['r'] as List? ?? [])) SmartRule.fromMap(r as Map)]);
}

class SmartSpec {
  String id;
  String name;
  String playlistId;
  List<String> sources;
  List<SmartGroup> groups;
  String order;
  int max;
  int everyDays;
  int lastRun;
  List<String> languages;
  List<String> genres;

  SmartSpec({
    required this.id,
    required this.name,
    this.playlistId = '',
    this.sources = const ['liked', 'played'],
    List<SmartGroup>? groups,
    this.order = 'most',
    this.max = 50,
    this.everyDays = 7,
    this.lastRun = 0,
    this.languages = const [],
    this.genres = const [],
  }) : groups = groups ?? [];

  Map<String, dynamic> toMap() => {
        'i': id,
        'n': name,
        'p': playlistId,
        's': sources,
        'g': [for (final g in groups) g.toMap()],
        'o': order,
        'm': max,
        'e': everyDays,
        'l': lastRun,
        'lg': languages,
        'gn': genres,
      };

  factory SmartSpec.fromMap(Map m) => SmartSpec(
        id: '${m['i']}',
        name: '${m['n']}',
        playlistId: '${m['p'] ?? ''}',
        sources: [for (final s in (m['s'] as List? ?? [])) '$s'],
        groups: [for (final g in (m['g'] as List? ?? [])) SmartGroup.fromMap(g as Map)],
        order: '${m['o'] ?? 'most'}',
        max: (m['m'] ?? 50) as int,
        everyDays: (m['e'] ?? 7) as int,
        lastRun: (m['l'] ?? 0) as int,
        languages: [for (final s in (m['lg'] as List? ?? [])) '$s'],
        genres: [for (final s in (m['gn'] as List? ?? [])) '$s'],
      );
}

class SmartPlaylists {
  static final specs = ValueNotifier<List<SmartSpec>>([]);
  static bool _running = false;

  static String get _key => Account.key('smart_v1');

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    var list = <SmartSpec>[];
    if (raw != null) {
      try {
        list = [for (final m in jsonDecode(raw) as List) SmartSpec.fromMap(m as Map)];
      } catch (_) {}
    }
    specs.value = list;
  }

  static Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode([for (final s in specs.value) s.toMap()]));
    CloudBackup.markDirty();
  }

  static List<Map<String, dynamic>> export() => [for (final s in specs.value) s.toMap()];

  static Future<void> restoreFrom(List list) async {
    specs.value = [for (final m in list) SmartSpec.fromMap(m as Map)];
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode([for (final s in specs.value) s.toMap()]));
  }

  static bool _passes(SmartRule r, Track t, int plays, DateTime? last, bool liked) {
    final v = r.value.trim().toLowerCase();
    switch (r.field) {
      case 'artist':
      case 'title':
        final s = (r.field == 'artist' ? t.artist : t.title).toLowerCase();
        if (r.op == 'is') return s == v;
        if (r.op == 'isnot') return s != v;
        if (r.op == 'starts') return s.startsWith(v);
        if (r.op == 'notcontains') return !s.contains(v);
        return s.contains(v);
      case 'liked':
        return (v == 'yes') == liked;
      default:
        final target = int.tryParse(v) ?? 0;
        final n = switch (r.field) {
          'plays' => plays,
          'days' => last == null ? 9999 : DateTime.now().difference(last).inDays,
          _ => (t.seconds / 60).round(),
        };
        if (r.op == 'lte') return n <= target;
        if (r.op == 'eq') return n == target;
        return n >= target;
    }
  }

  static Future<List<Track>> evaluate(SmartSpec spec) async {
    final history = await HistoryService.load();
    final plays = <String, int>{};
    final last = <String, DateTime>{};
    final pool = <String, Track>{};
    for (final e in history) {
      plays[e.track.id] = (plays[e.track.id] ?? 0) + 1;
      final cur = last[e.track.id];
      if (cur == null || e.at.isAfter(cur)) last[e.track.id] = e.at;
      if (spec.sources.contains('played')) pool[e.track.id] = e.track;
    }
    final likedIds = {for (final t in UserService.likedTracks.value) t.id};
    if (spec.sources.contains('liked')) {
      for (final t in UserService.likedTracks.value) {
        pool[t.id] = t;
      }
    }
    if (spec.sources.contains('discover')) {
      final found = await PlaylistBuilder.build(
        languages: spec.languages,
        genres: spec.genres,
        artists: const [],
        count: 80,
      );
      for (final t in found) {
        pool.putIfAbsent(t.id, () => t);
      }
    }
    var out = [
      for (final t in pool.values)
        if (spec.groups.isEmpty ||
            spec.groups.any((g) => g.rules.every((r) => _passes(r, t, plays[t.id] ?? 0, last[t.id], likedIds.contains(t.id)))))
          t
    ];
    out = Ranking.dedupe(out);
    switch (spec.order) {
      case 'recent':
        out.sort((a, b) => (last[b.id]?.millisecondsSinceEpoch ?? 0).compareTo(last[a.id]?.millisecondsSinceEpoch ?? 0));
      case 'oldest':
        out.sort((a, b) => (last[a.id]?.millisecondsSinceEpoch ?? 0).compareTo(last[b.id]?.millisecondsSinceEpoch ?? 0));
      case 'az':
        out.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      case 'shuffle':
        out.shuffle(Random());
      default:
        out.sort((a, b) => (plays[b.id] ?? 0).compareTo(plays[a.id] ?? 0));
    }
    return out.take(spec.max).toList();
  }

  static Future<String?> save(SmartSpec spec) async {
    final tracks = await evaluate(spec);
    if (tracks.isEmpty) return null;
    if (spec.playlistId.isEmpty || !UserService.playlists.value.any((p) => p.id == spec.playlistId)) {
      spec.playlistId = await UserService.createPlaylistWith(spec.name, tracks);
    } else {
      await UserService.replacePlaylistTracks(spec.playlistId, tracks);
    }
    spec.lastRun = DateTime.now().millisecondsSinceEpoch;
    final list = [...specs.value];
    final at = list.indexWhere((s) => s.id == spec.id);
    if (at < 0) {
      list.insert(0, spec);
    } else {
      list[at] = spec;
    }
    specs.value = list;
    await _save();
    return spec.playlistId;
  }

  static Future<void> remove(String id) async {
    specs.value = [for (final s in specs.value) if (s.id != id) s];
    await _save();
  }

  static Future<void> refreshDue() async {
    if (_running) return;
    _running = true;
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final s in [...specs.value]) {
        if (s.everyDays <= 0) continue;
        if (now - s.lastRun < s.everyDays * 86400000) continue;
        await save(s);
      }
    } catch (_) {}
    _running = false;
  }
}

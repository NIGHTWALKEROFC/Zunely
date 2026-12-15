import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';
import 'connectivity_service.dart';
import 'download_notifier.dart';
import 'user_service.dart';
import 'integrity.dart';
import 'settings_service.dart';
import 'saavn_api.dart';
import 'youtube_service.dart';

class DownloadService extends ChangeNotifier {
  DownloadService._();
  static final i = DownloadService._();

  final Map<String, Track> _tracks = {};
  final Map<String, String> _paths = {};
  final Map<String, String> _artById = {};
  final Map<String, String> _arts = {};
  final Set<String> _cache = {};
  final Set<String> _smart = {};
  final Map<String, double> progress = {};
  final List<Track> _queue = [];
  final List<Track> _smartQueue = [];
  final List<Track> _manual = [];
  final Set<String> _silent = {};
  int _failed = 0;
  int _finished = 0;
  final List<String> _doneTitles = [];
  int batchTotal = 0;
  int batchDone = 0;
  bool _stop = false;
  http.Client? _current;
  bool _working = false;
  Directory? _dir;
  final Map<String, int> _played = {};
  bool _charging = true;
  StreamSubscription<BatteryState>? _batterySub;

  String get _key => Account.key('downloads');

  String get _playedKey => Account.key('download_played');

  List<Track> get tracks => _tracks.values.toList().reversed.toList();

  Future<void> load() async {
    final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    _dir = Directory('${base.path}/music/${Account.uid}');
    await _dir!.create(recursive: true);
    _tracks.clear();
    _paths.clear();
    _artById.clear();
    _arts.clear();
    _cache.clear();
    _smart.clear();
    _queue.clear();
    _smartQueue.clear();
    _manual.clear();
    batchTotal = 0;
    batchDone = 0;
    final p = await SharedPreferences.getInstance();
    _played.clear();
    try {
      final raw = p.getString(_playedKey);
      if (raw != null) {
        (jsonDecode(raw) as Map).forEach((k, v) => _played['$k'] = (v as num).toInt());
      }
    } catch (_) {}
    _watchCharger();
    for (final s in p.getStringList(_key) ?? <String>[]) {
      final m = jsonDecode(s) as Map<String, dynamic>;
      final t = Track.fromMap(Map<String, dynamic>.from(m['track'] as Map));
      final path = '${m['path']}';
      if (File(path).existsSync()) {
        _tracks[t.id] = t;
        _paths[t.id] = path;
        if (m['auto'] == true) _cache.add(t.id);
        if (m['smart'] == true) _smart.add(t.id);
        final art = '${m['art'] ?? ''}';
        if (art.isNotEmpty && File(art).existsSync() && t.art.isNotEmpty) {
          _artById[t.id] = art;
          _arts[t.art] = art;
        }
      }
    }
    notifyListeners();
  }

  Future<void> _watchCharger() async {
    try {
      final b = Battery();
      final state = await b.batteryState;
      _charging = state == BatteryState.charging || state == BatteryState.full;
      _batterySub ??= b.onBatteryStateChanged.listen((s) {
        final now = s == BatteryState.charging || s == BatteryState.full;
        final started = now && !_charging;
        _charging = now;
        if (started) _drain();
      });
    } catch (_) {
      _charging = true;
    }
  }

  bool get _waitingForCharger =>
      SettingsService.i.chargerOnly && _manual.isNotEmpty && batchTotal >= 10 && !_charging;

  Future<void> _savePlayed() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_playedKey, jsonEncode(_played));
  }

  void markPlayed(String id) {
    if (!_paths.containsKey(id)) return;
    _played[id] = DateTime.now().millisecondsSinceEpoch;
    _savePlayed();
  }

  int bytesOf(String kind) {
    var n = 0;
    for (final e in _paths.entries) {
      final isCache = _cache.contains(e.key);
      final isSmart = _smart.contains(e.key);
      final match = kind == 'cache' ? isCache : kind == 'smart' ? isSmart : (!isCache && !isSmart);
      if (!match) continue;
      final f = File(e.value);
      if (f.existsSync()) n += f.lengthSync();
    }
    return n;
  }

  int countOf(String kind) => _paths.keys.where((id) {
        final isCache = _cache.contains(id);
        final isSmart = _smart.contains(id);
        return kind == 'cache' ? isCache : kind == 'smart' ? isSmart : (!isCache && !isSmart);
      }).length;

  Future<void> clearKind(String kind) async {
    for (final id in _paths.keys.toList()) {
      final isCache = _cache.contains(id);
      final isSmart = _smart.contains(id);
      final match = kind == 'cache' ? isCache : kind == 'smart' ? isSmart : (!isCache && !isSmart);
      if (match) await remove(id);
    }
  }

  Future<int> cleanupStale() async {
    if (!SettingsService.i.smartCleanup) return 0;
    final cutoff = DateTime.now().subtract(const Duration(days: 60)).millisecondsSinceEpoch;
    final keepLiked = SettingsService.i.keepLiked ? UserService.likedIds.value : <String>{};
    final keepLists = SettingsService.i.keepPlaylists
        ? {for (final p in UserService.playlists.value) ...p.tracks.map((t) => t.id)}
        : <String>{};
    var removed = 0;
    for (final id in _paths.keys.toList()) {
      final last = _played[id];
      if (last == null) {
        _played[id] = DateTime.now().millisecondsSinceEpoch;
        continue;
      }
      if (last > cutoff || keepLiked.contains(id) || keepLists.contains(id)) continue;
      await remove(id);
      _played.remove(id);
      removed++;
    }
    await _savePlayed();
    return removed;
  }

  String? pathFor(String id) => _paths[id];

  String? artFor(String url) {
    final p = _arts[url];
    if (p == null) return null;
    return File(p).existsSync() ? p : null;
  }

  Future<void> _saveArt(Track t) async {
    if (t.art.isEmpty || _arts.containsKey(t.art) || _dir == null) return;
    try {
      final r = await http.get(Uri.parse(t.art)).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return;
      final path = '${_dir!.path}/art_${t.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.jpg';
      await File(path).writeAsBytes(r.bodyBytes);
      _artById[t.id] = path;
      _arts[t.art] = path;
    } catch (_) {}
  }
  bool isDownloaded(String id) => _paths.containsKey(id);
  bool isBusy(String id) => progress.containsKey(id) && !_silent.contains(id);
  bool canDownload(Track t) => t.dl.isNotEmpty || t.url.isNotEmpty || t.id.startsWith('yt:');

  int get totalBytes {
    var n = 0;
    for (final p in _paths.values) {
      final f = File(p);
      if (f.existsSync()) n += f.lengthSync();
    }
    return n;
  }

  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, [
      for (final t in _tracks.values)
        jsonEncode({
          'track': t.toMap(),
          'path': _paths[t.id],
          'auto': _cache.contains(t.id),
          'smart': _smart.contains(t.id),
          'art': _artById[t.id] ?? '',
        })
    ]);
  }

  Future<({Uri url, String ext, Map<String, String> headers})> _target(Track t) async {
    if (t.id.startsWith('yt:')) {
      final r = await YoutubeService.resolve(t.id.substring(3), fraction: SettingsService.i.downloadFraction);
      return (url: r.url, ext: r.mime == 'audio/mp4' ? 'm4a' : 'webm', headers: {'User-Agent': YoutubeService.userAgent});
    }
    final raw = t.dl.isNotEmpty ? t.dl : t.url;
    final link = SaavnApi.withBitrate(raw, SettingsService.i.downloadBitrate);
    final ext = link.contains('.mp4') ? 'm4a' : 'mp3';
    return (url: Uri.parse(link), ext: ext, headers: const <String, String>{});
  }

  Future<void> download(Track t, {bool cache = false, bool smart = false}) async {
    if (!canDownload(t) || progress.containsKey(t.id)) return;
    if (isDownloaded(t.id)) {
      if (smart && !_smart.contains(t.id)) {
        _smart.add(t.id);
        await _persist();
      }
      return;
    }
    if (_dir == null) return;
    final silent = cache || smart;
    if (silent) _silent.add(t.id);
    progress[t.id] = 0;
    if (!silent) {
      notifyListeners();
      _announce(t, force: true, indeterminate: true);
    }
    final client = http.Client();
    _current = client;
    String? path;
    try {
      final target = await _target(t);
      path = '${_dir!.path}/${t.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.${target.ext}';
      final req = http.Request('GET', target.url)..headers.addAll(target.headers);
      final res = await client.send(req);
      if (res.statusCode != 200 && res.statusCode != 206) throw Exception('HTTP ${res.statusCode}');
      final total = res.contentLength ?? 0;
      final sink = File(path).openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          progress[t.id] = got / total;
          if (!silent) _announce(t);
        } else if (!silent) {
          _announce(t, indeterminate: true);
        }
      }
      await sink.close();
      if (got < 20000) throw Exception('too small');
      _tracks[t.id] = t;
      _paths[t.id] = path;
      _played.putIfAbsent(t.id, () => DateTime.now().millisecondsSinceEpoch);
      if (cache) _cache.add(t.id);
      if (smart) _smart.add(t.id);
      await _saveArt(t);
      await _persist();
      if (cache) await _trim();
    } catch (e) {
      if (path != null) {
        final f = File(path);
        if (f.existsSync()) f.deleteSync();
      }
      if (!cache && !smart) rethrow;
    } finally {
      client.close();
      if (identical(_current, client)) _current = null;
      progress.remove(t.id);
      _silent.remove(t.id);
      notifyListeners();
    }
  }

  void _announce(Track t, {bool force = false, bool indeterminate = false}) {
    final position = (batchDone + 1).clamp(1, batchTotal == 0 ? 1 : batchTotal);
    DownloadNotifier.progress(
      title: batchTotal > 1 ? 'Downloading $position of $batchTotal' : 'Downloading',
      body: '${t.title} - ${t.artist}',
      fraction: batchTotal > 1 ? batchProgress : (progress[t.id] ?? 0),
      indeterminate: indeterminate,
      force: force,
    );
  }

  int get queued => _manual.length + _smartQueue.length + _queue.length;

  bool get busy => progress.isNotEmpty || queued > 0;

  bool get waiting => progress.isEmpty && queued > 0 && _blocked;

  double get batchProgress {
    if (batchTotal == 0) return 0;
    final part = progress.values.fold<double>(0, (a, b) => a + b);
    return ((batchDone + part) / batchTotal).clamp(0.0, 1.0);
  }

  void enqueue(List<Track> list) {
    if (Integrity.bad) return;
    var added = 0;
    for (final t in list) {
      if (!canDownload(t) || isDownloaded(t.id) || progress.containsKey(t.id) || _manual.any((x) => x.id == t.id)) continue;
      _manual.add(t);
      added++;
    }
    if (added == 0) return;
    batchTotal += added;
    _stop = false;
    DownloadNotifier.allow();
    notifyListeners();
    _drain();
  }

  void stopAll() {
    _stop = true;
    _manual.clear();
    _smartQueue.clear();
    _queue.clear();
    batchTotal = 0;
    batchDone = 0;
    _current?.close();
    _failed = 0;
    _finished = 0;
    _doneTitles.clear();
    DownloadNotifier.cancel();
    notifyListeners();
  }

  bool get _blocked {
    final c = ConnectivityService.i;
    if (!c.online) return true;
    if (_waitingForCharger) return true;
    return SettingsService.i.wifiOnly && !c.wifi;
  }

  void cache(Track t) {
    if (isDownloaded(t.id) || progress.containsKey(t.id) || _queue.any((x) => x.id == t.id)) return;
    _queue.add(t);
    _drain();
  }

  void keep(List<Track> list) {
    for (final t in list) {
      if (!canDownload(t)) continue;
      if (isDownloaded(t.id)) {
        if (!_smart.contains(t.id)) {
          _smart.add(t.id);
          _cache.remove(t.id);
        }
        continue;
      }
      if (_smartQueue.any((x) => x.id == t.id) || progress.containsKey(t.id)) continue;
      _smartQueue.add(t);
    }
    _persist();
    _drain();
  }

  Future<void> release(Set<String> wanted) async {
    for (final id in _smart.toList()) {
      if (!wanted.contains(id)) {
        _smart.remove(id);
        _cache.add(id);
      }
    }
    _smartQueue.removeWhere((t) => !wanted.contains(t.id));
    await _persist();
    await _trim();
  }

  void resume() => _drain();

  Future<void> _drain() async {
    if (_working) return;
    _working = true;
    while (!_stop && (_manual.isNotEmpty || _smartQueue.isNotEmpty || _queue.isNotEmpty)) {
      if (_blocked) {
        if (_manual.isNotEmpty) DownloadNotifier.waiting(!ConnectivityService.i.online ? 'Waiting for a connection' : _waitingForCharger ? 'Waiting for your charger' : 'Waiting for Wi-Fi');
        break;
      }
      var manual = false;
      try {
        if (_manual.isNotEmpty) {
          manual = true;
          final item = _manual.removeAt(0);
          await download(item);
          _finished++;
          _doneTitles.add('${item.title} - ${item.artist}');
        } else if (_smartQueue.isNotEmpty) {
          await download(_smartQueue.removeAt(0), smart: true);
        } else {
          await download(_queue.removeAt(0), cache: true);
        }
      } catch (_) {
        if (manual) _failed++;
      }
      if (manual && !_stop) batchDone++;
      notifyListeners();
    }
    if (_manual.isEmpty && progress.isEmpty) {
      if (!_stop && (_finished > 0 || _failed > 0)) DownloadNotifier.finish(titles: List.of(_doneTitles), failed: _failed);
      batchTotal = 0;
      batchDone = 0;
      _finished = 0;
      _failed = 0;
      _doneTitles.clear();
    }
    _stop = false;
    _working = false;
    notifyListeners();
  }

  Future<void> _trim() async {
    final limit = SettingsService.i.storageLimitMb * 1048576;
    var used = totalBytes;
    if (used <= limit) return;
    for (final id in _tracks.keys.where(_cache.contains).toList()) {
      if (used <= limit) break;
      final f = File(_paths[id] ?? '');
      final size = f.existsSync() ? f.lengthSync() : 0;
      await remove(id);
      used -= size;
    }
  }

  Future<void> remove(String id) async {
    final path = _paths.remove(id);
    final art = _artById.remove(id);
    if (art != null) {
      _arts.removeWhere((_, v) => v == art);
      final f = File(art);
      if (f.existsSync()) f.deleteSync();
    }
    _tracks.remove(id);
    _cache.remove(id);
    _smart.remove(id);
    if (path != null) {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    }
    await _persist();
    notifyListeners();
  }

  Future<void> removeAll() async {
    stopAll();
    for (final id in _paths.keys.toList()) {
      await remove(id);
    }
  }

  Future<void> deleteAccountFiles(String uid) async {
    final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/music/$uid');
    if (d.existsSync()) d.deleteSync(recursive: true);
  }
}

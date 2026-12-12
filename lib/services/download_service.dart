import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';
import 'connectivity_service.dart';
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
  int batchTotal = 0;
  int batchDone = 0;
  bool _stop = false;
  http.Client? _current;
  bool _working = false;
  Directory? _dir;

  String get _key => Account.key('downloads');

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
  bool isBusy(String id) => progress.containsKey(id);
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
    progress[t.id] = 0;
    notifyListeners();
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
          notifyListeners();
        }
      }
      await sink.close();
      if (got < 20000) throw Exception('too small');
      _tracks[t.id] = t;
      _paths[t.id] = path;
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
      notifyListeners();
    }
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
    var added = 0;
    for (final t in list) {
      if (!canDownload(t) || isDownloaded(t.id) || progress.containsKey(t.id) || _manual.any((x) => x.id == t.id)) continue;
      _manual.add(t);
      added++;
    }
    if (added == 0) return;
    batchTotal += added;
    _stop = false;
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
    notifyListeners();
  }

  bool get _blocked {
    final c = ConnectivityService.i;
    if (!c.online) return true;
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
      if (_blocked) break;
      var manual = false;
      try {
        if (_manual.isNotEmpty) {
          manual = true;
          await download(_manual.removeAt(0));
        } else if (_smartQueue.isNotEmpty) {
          await download(_smartQueue.removeAt(0), smart: true);
        } else {
          await download(_queue.removeAt(0), cache: true);
        }
      } catch (_) {}
      if (manual && !_stop) batchDone++;
      notifyListeners();
    }
    if (_manual.isEmpty && progress.isEmpty) {
      batchTotal = 0;
      batchDone = 0;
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

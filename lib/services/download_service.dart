import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';

class DownloadService extends ChangeNotifier {
  DownloadService._();
  static final i = DownloadService._();

  static const _key = 'downloads';
  final Map<String, Track> _tracks = {};
  final Map<String, String> _paths = {};
  final Map<String, double> progress = {};
  late Directory _dir;

  List<Track> get tracks => _tracks.values.toList().reversed.toList();

  Future<void> load() async {
    final base = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
    _dir = Directory('${base.path}/music');
    await _dir.create(recursive: true);
    final p = await SharedPreferences.getInstance();
    for (final s in p.getStringList(_key) ?? <String>[]) {
      final m = jsonDecode(s) as Map<String, dynamic>;
      final t = Track.fromMap(Map<String, dynamic>.from(m['track'] as Map));
      final path = '${m['path']}';
      if (File(path).existsSync()) {
        _tracks[t.id] = t;
        _paths[t.id] = path;
      }
    }
  }

  String? pathFor(String id) => _paths[id];
  bool isDownloaded(String id) => _paths.containsKey(id);
  bool canDownload(Track t) => t.dl.isNotEmpty;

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
      for (final t in _tracks.values) jsonEncode({'track': t.toMap(), 'path': _paths[t.id]})
    ]);
  }

  Future<void> download(Track t) async {
    if (!canDownload(t) || isDownloaded(t.id) || progress.containsKey(t.id)) return;
    progress[t.id] = 0;
    notifyListeners();
    final path = '${_dir.path}/${t.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.mp3';
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', Uri.parse(t.dl)));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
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
      _tracks[t.id] = t;
      _paths[t.id] = path;
      await _persist();
    } catch (e) {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
      rethrow;
    } finally {
      client.close();
      progress.remove(t.id);
      notifyListeners();
    }
  }

  Future<void> remove(String id) async {
    final path = _paths.remove(id);
    _tracks.remove(id);
    if (path != null) {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    }
    await _persist();
    notifyListeners();
  }

  Future<void> removeAll() async {
    for (final id in _paths.keys.toList()) {
      await remove(id);
    }
  }
}

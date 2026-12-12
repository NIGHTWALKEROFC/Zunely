import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track.dart';
import 'music_api.dart';
import 'ranking.dart';
import 'youtube_service.dart';

class ImportResult {
  final String name;
  final List<Track> tracks;
  final int total;
  const ImportResult(this.name, this.tracks, this.total);
}

class ImportException implements Exception {
  final String message;
  const ImportException(this.message);
}

class ImportService {
  static const _agent =
      'Mozilla/5.0 (Linux; Android 13; SM-G981B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Mobile Safari/537.36';

  static bool isSupported(String url) {
    final u = url.toLowerCase();
    return u.contains('open.spotify.com') || u.contains('youtube.com') || u.contains('youtu.be');
  }

  static Future<ImportResult> run(String url, void Function(int done, int total) onProgress) async {
    final text = url.trim();
    final lower = text.toLowerCase();
    if (lower.contains('open.spotify.com')) return _spotify(text, onProgress);
    if (lower.contains('youtube.com') || lower.contains('youtu.be')) return _youtube(text, onProgress);
    throw const ImportException('Paste a playlist link from another music app.');
  }

  static Future<ImportResult> _youtube(String url, void Function(int, int) onProgress) async {
    final yt = YoutubeExplode();
    try {
      final listId = RegExp(r'[?&]list=([A-Za-z0-9_-]+)').firstMatch(url)?.group(1);
      if (listId == null) throw const ImportException('Paste a link that contains a playlist.');
      final id = PlaylistId(listId);
      var name = 'Imported playlist';
      try {
        name = (await yt.playlists.get(id)).title;
      } catch (_) {}
      final tracks = <Track>[];
      await for (final v in yt.playlists.getVideos(id)) {
        final t = YoutubeService.fromVideo(v);
        if (t != null) tracks.add(t);
        if (tracks.length >= 300) break;
        if (tracks.length % 10 == 0) onProgress(tracks.length, tracks.length);
      }
      if (tracks.isEmpty) throw const ImportException('No songs found. Make sure the playlist is public.');
      onProgress(tracks.length, tracks.length);
      return ImportResult(name, Ranking.dedupe(tracks), tracks.length);
    } on ImportException {
      rethrow;
    } catch (_) {
      throw const ImportException('Could not read this playlist. Make sure it is public.');
    } finally {
      yt.close();
    }
  }

  static dynamic _find(dynamic node, String key, [int depth = 0]) {
    if (depth > 12) return null;
    if (node is Map) {
      if (node.containsKey(key)) return node[key];
      for (final v in node.values) {
        final r = _find(v, key, depth + 1);
        if (r != null) return r;
      }
    } else if (node is List) {
      for (final v in node) {
        final r = _find(v, key, depth + 1);
        if (r != null) return r;
      }
    }
    return null;
  }

  static Future<ImportResult> _spotify(String url, void Function(int, int) onProgress) async {
    final m = RegExp(r'open\.spotify\.com/(?:intl-[a-z]+/)?(playlist|album)/([A-Za-z0-9]+)').firstMatch(url);
    if (m == null) throw const ImportException('Paste a playlist or album link.');
    final kind = m.group(1)!;
    final id = m.group(2)!;
    String html = '';
    for (final path in ['/embed/$kind/$id', '/embed/$kind/$id?utm_source=generator']) {
      try {
        final r = await http
            .get(Uri.parse('https://open.spotify.com$path'), headers: {'User-Agent': _agent, 'Accept-Language': 'en-US,en;q=0.9'})
            .timeout(const Duration(seconds: 15));
        if (r.statusCode == 200 && r.body.contains('__NEXT_DATA__')) {
          html = utf8.decode(r.bodyBytes);
          break;
        }
      } catch (_) {}
    }
    if (html.isEmpty) throw const ImportException('Could not load this playlist. Check the link and your connection.');
    final data = RegExp(r'<script[^>]*id="__NEXT_DATA__"[^>]*>(.*?)</script>', dotAll: true).firstMatch(html);
    if (data == null) throw const ImportException('Could not read this link. Make sure the playlist is public.');
    dynamic json;
    try {
      json = jsonDecode(data.group(1)!);
    } catch (_) {
      throw const ImportException('Could not read this link. Make sure the playlist is public.');
    }
    final list = _find(json, 'trackList');
    if (list is! List || list.isEmpty) throw const ImportException('No songs found. Make sure the playlist is public.');
    final entity = _find(json, 'entity');
    final wanted = <MapEntry<String, String>>[];
    for (final t in list) {
      if (t is! Map) continue;
      final title = '${t['title'] ?? t['name'] ?? ''}'.trim();
      final artist = '${t['subtitle'] ?? t['artists'] ?? ''}'.replaceAll('\u00a0', ' ').trim();
      if (title.isNotEmpty) wanted.add(MapEntry(title, artist));
    }
    final name = entity is Map ? '${entity['name'] ?? entity['title'] ?? 'Imported playlist'}' : 'Imported playlist';
    final found = <Track>[];
    var done = 0;
    for (var i = 0; i < wanted.length; i += 4) {
      final chunk = wanted.skip(i).take(4).toList();
      final results = await Future.wait([
        for (final w in chunk)
          MusicApi.search('${w.key} ${w.value}').timeout(const Duration(seconds: 20), onTimeout: () => <Track>[])
      ]);
      for (var k = 0; k < chunk.length; k++) {
        final pick = _match(chunk[k].key, chunk[k].value, results[k]);
        if (pick != null) found.add(pick);
      }
      done += chunk.length;
      onProgress(done, wanted.length);
    }
    if (found.isEmpty) throw const ImportException('Could not match any songs from this playlist.');
    return ImportResult(name, Ranking.dedupe(found), wanted.length);
  }

  static double _coverage(String title, Track t) {
    final words = Ranking.baseTitle(title).split(' ').where((w) => w.length > 1).toList();
    if (words.isEmpty) return 0;
    final hay = '${Ranking.baseTitle(t.title)} ${Ranking.norm(t.artist)}';
    final hit = words.where((w) => Ranking.close(w, hay)).length;
    return hit / words.length;
  }

  static Track? _match(String title, String artist, List<Track> results) {
    if (results.isEmpty) return null;
    final artistKey = Ranking.norm(Ranking.firstArtist(artist));
    Track? best;
    var bestScore = 0.0;
    for (final t in results.take(8)) {
      var score = _coverage(title, t);
      if (artistKey.isNotEmpty && Ranking.norm(t.artist).contains(artistKey)) score += 0.4;
      if (Ranking.baseTitle(t.title) == Ranking.baseTitle(title)) score += 0.3;
      if (score > bestScore) {
        bestScore = score;
        best = t;
      }
    }
    return bestScore >= 0.7 ? best : null;
  }
}

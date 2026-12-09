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
    throw const ImportException('Paste a Spotify or YouTube playlist link.');
  }

  static Future<ImportResult> _youtube(String url, void Function(int, int) onProgress) async {
    final yt = YoutubeExplode();
    try {
      final id = PlaylistId(url);
      final playlist = await yt.playlists.get(id);
      final tracks = <Track>[];
      await for (final v in yt.playlists.getVideos(id)) {
        final t = YoutubeService.fromVideo(v);
        if (t != null) tracks.add(t);
        if (tracks.length >= 300) break;
      }
      if (tracks.isEmpty) throw const ImportException('No songs found in this playlist.');
      onProgress(tracks.length, tracks.length);
      return ImportResult(playlist.title, Ranking.dedupe(tracks), tracks.length);
    } on ImportException {
      rethrow;
    } catch (_) {
      throw const ImportException('Could not read this YouTube playlist. Make sure it is public.');
    } finally {
      yt.close();
    }
  }

  static Future<ImportResult> _spotify(String url, void Function(int, int) onProgress) async {
    final m = RegExp(r'open\.spotify\.com/(?:intl-[a-z]+/)?(playlist|album)/([A-Za-z0-9]+)').firstMatch(url);
    if (m == null) throw const ImportException('Paste a Spotify playlist or album link.');
    final kind = m.group(1)!;
    final id = m.group(2)!;
    String html;
    try {
      final r = await http
          .get(Uri.https('open.spotify.com', '/embed/$kind/$id'), headers: {'User-Agent': _agent})
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) throw Exception('status');
      html = utf8.decode(r.bodyBytes);
    } catch (_) {
      throw const ImportException('Could not reach Spotify. Check your connection and try again.');
    }
    final data = RegExp(r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>', dotAll: true).firstMatch(html);
    if (data == null) throw const ImportException('Could not read this Spotify link. Make sure the playlist is public.');
    Map entity;
    try {
      final j = jsonDecode(data.group(1)!) as Map;
      final state = ((j['props'] as Map)['pageProps'] as Map)['state'] as Map;
      entity = (state['data'] as Map)['entity'] as Map;
    } catch (_) {
      throw const ImportException('Could not read this Spotify link. Make sure the playlist is public.');
    }
    final list = entity['trackList'];
    if (list is! List || list.isEmpty) throw const ImportException('No songs found in this playlist.');
    final wanted = <MapEntry<String, String>>[];
    for (final t in list) {
      if (t is! Map) continue;
      final title = '${t['title'] ?? ''}'.trim();
      final artist = '${t['subtitle'] ?? ''}'.replaceAll('\u00a0', ' ').trim();
      if (title.isNotEmpty) wanted.add(MapEntry(title, artist));
    }
    final name = '${entity['name'] ?? entity['title'] ?? 'Imported playlist'}';
    final found = <Track>[];
    var done = 0;
    for (var i = 0; i < wanted.length; i += 4) {
      final chunk = wanted.skip(i).take(4).toList();
      final results = await Future.wait([
        for (final w in chunk)
          MusicApi.search('${w.key} ${w.value}').timeout(const Duration(seconds: 15), onTimeout: () => <Track>[])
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

  static Track? _match(String title, String artist, List<Track> results) {
    if (results.isEmpty) return null;
    final want = Ranking.baseTitle(title);
    final artistKey = Ranking.norm(Ranking.firstArtist(artist));
    for (final t in results.take(6)) {
      final have = Ranking.baseTitle(t.title);
      final titleOk = have == want || have.contains(want) || want.contains(have);
      final hay = Ranking.norm(t.artist);
      final artistOk = artistKey.isEmpty || hay.contains(artistKey) || artistKey.contains(Ranking.norm(Ranking.firstArtist(t.artist)));
      if (titleOk && artistOk) return t;
    }
    for (final t in results.take(3)) {
      if (Ranking.baseTitle(t.title) == want) return t;
    }
    return null;
  }
}

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track.dart';
import 'music_api.dart';
import 'ranking.dart';
import 'saavn_api.dart';
import 'youtube_service.dart';
import 'ytmusic_service.dart';

class ImportResult {
  final String name;
  final List<Track> tracks;
  final int total;
  final String source;
  const ImportResult(this.name, this.tracks, this.total, this.source);
}

class ImportException implements Exception {
  final String message;
  const ImportException(this.message);
}

enum ImportSource { spotify, youtube, saavn, deezer, apple, unknown }

typedef ImportProgress = void Function(int done, int total);

class ImportService {
  static const _agent =
      'Mozilla/5.0 (Linux; Android 13; SM-G981B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Mobile Safari/537.36';

  static String extractLink(String input) {
    final text = input.trim();
    final spotifyUri = RegExp(r'spotify:(playlist|album):[A-Za-z0-9]+').firstMatch(text);
    if (spotifyUri != null) return spotifyUri.group(0)!;
    final url = RegExp(r'https?://[^\s<>"]+').firstMatch(text);
    return url?.group(0) ?? text;
  }

  static ImportSource detect(String input) {
    final u = extractLink(input).toLowerCase();
    if (u.contains('spotify.com') || u.contains('spotify.link') || u.startsWith('spotify:')) return ImportSource.spotify;
    if (u.contains('youtube.com') || u.contains('youtu.be')) return ImportSource.youtube;
    if (u.contains('jiosaavn.com') || u.contains('saavn.com')) return ImportSource.saavn;
    if (u.contains('deezer.com') || u.contains('deezer.page.link') || u.contains('link.deezer.com')) return ImportSource.deezer;
    if (u.contains('music.apple.com') || u.contains('itunes.apple.com')) return ImportSource.apple;
    return ImportSource.unknown;
  }

  static String label(ImportSource s) {
    switch (s) {
      case ImportSource.spotify:
        return 'Spotify';
      case ImportSource.youtube:
        return 'YouTube Music';
      case ImportSource.saavn:
        return 'JioSaavn';
      case ImportSource.deezer:
        return 'Deezer';
      case ImportSource.apple:
        return 'Apple Music';
      case ImportSource.unknown:
        return '';
    }
  }

  static bool isSupported(String input) => detect(input) != ImportSource.unknown;

  static Future<ImportResult> run(String input, ImportProgress onProgress) async {
    final link = extractLink(input);
    switch (detect(input)) {
      case ImportSource.spotify:
        return _spotify(link, onProgress);
      case ImportSource.youtube:
        return _youtube(link, onProgress);
      case ImportSource.saavn:
        return _saavn(link, onProgress);
      case ImportSource.deezer:
        return _deezer(link, onProgress);
      case ImportSource.apple:
        return _apple(link, onProgress);
      case ImportSource.unknown:
        throw const ImportException('This link is not from a supported app. Use Spotify, YouTube Music, JioSaavn, Deezer or Apple Music.');
    }
  }

  static Future<String> _resolve(String url) async {
    try {
      final client = http.Client();
      try {
        final req = http.Request('GET', Uri.parse(url))
          ..followRedirects = true
          ..maxRedirects = 6
          ..headers['User-Agent'] = _agent;
        final res = await client.send(req).timeout(const Duration(seconds: 12));
        final finalUrl = res.request?.url.toString() ?? url;
        await res.stream.drain();
        return finalUrl;
      } finally {
        client.close();
      }
    } catch (_) {
      return url;
    }
  }

  static Future<String?> _page(String url, {Map<String, String> headers = const {}}) async {
    try {
      final r = await http
          .get(Uri.parse(url), headers: {'User-Agent': _agent, 'Accept-Language': 'en-US,en;q=0.9', ...headers})
          .timeout(const Duration(seconds: 18));
      if (r.statusCode != 200) return null;
      return utf8.decode(r.bodyBytes, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  static dynamic _find(dynamic node, String key, [int depth = 0]) {
    if (depth > 14) return null;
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

  static void _collect(dynamic node, bool Function(Map) test, List<Map> out, [int depth = 0]) {
    if (depth > 16) return;
    if (node is Map) {
      if (test(node)) out.add(node);
      for (final v in node.values) {
        _collect(v, test, out, depth + 1);
      }
    } else if (node is List) {
      for (final v in node) {
        _collect(v, test, out, depth + 1);
      }
    }
  }

  static Future<ImportResult> _youtube(String url, ImportProgress onProgress) async {
    final listId = RegExp(r'[?&]list=([A-Za-z0-9_-]+)').firstMatch(url)?.group(1) ??
        RegExp(r'/browse/VL([A-Za-z0-9_-]+)').firstMatch(url)?.group(1);
    if (listId == null) {
      throw const ImportException('This looks like a single song. Paste a playlist link that contains list=.');
    }
    if (listId == 'LL' || listId == 'WL') {
      throw const ImportException('Liked and Watch later lists are private. Add the songs to a public playlist first.');
    }
    onProgress(0, 0);
    final viaMusic = await YtMusicService.playlist(listId);
    if (viaMusic != null && viaMusic.tracks.isNotEmpty) {
      final list = Ranking.dedupe(viaMusic.tracks);
      onProgress(list.length, list.length);
      return ImportResult(viaMusic.name, list, viaMusic.tracks.length, 'YouTube Music');
    }
    final yt = YoutubeExplode();
    try {
      final id = PlaylistId(listId);
      var name = 'Imported playlist';
      try {
        name = (await yt.playlists.get(id)).title;
      } catch (_) {}
      final tracks = <Track>[];
      try {
        await for (final v in yt.playlists.getVideos(id).timeout(const Duration(seconds: 40))) {
          final t = YoutubeService.fromVideo(v);
          if (t != null) tracks.add(t);
          if (tracks.length >= 500) break;
        }
      } catch (_) {}
      if (tracks.isNotEmpty) {
        onProgress(tracks.length, tracks.length);
        return ImportResult(name, Ranking.dedupe(tracks), tracks.length, 'YouTube');
      }
    } finally {
      yt.close();
    }
    final html = await _page('https://www.youtube.com/playlist?list=$listId', headers: {'Cookie': 'CONSENT=YES+1'});
    if (html != null) {
      final m = RegExp(r'ytInitialData\s*=\s*(\{.*?\});\s*</script>', dotAll: true).firstMatch(html);
      if (m != null) {
        try {
          final data = jsonDecode(m.group(1)!);
          final rows = <Map>[];
          _collect(data, (n) => n.containsKey('playlistVideoRenderer'), rows);
          final tracks = <Track>[];
          for (final row in rows) {
            final r = row['playlistVideoRenderer'];
            if (r is! Map || '${r['videoId']}'.isEmpty) continue;
            final title = '${(r['title'] as Map?)?['runs']?[0]?['text'] ?? ''}'.trim();
            if (title.isEmpty) continue;
            final artist = '${(r['shortBylineText'] as Map?)?['runs']?[0]?['text'] ?? ''}'.replaceAll(RegExp(r'\s*-\s*Topic$'), '').trim();
            tracks.add(Track(
              id: 'yt:${r['videoId']}',
              title: title,
              artist: artist.isEmpty ? 'Unknown artist' : artist,
              art: 'https://i.ytimg.com/vi/${r['videoId']}/hqdefault.jpg',
              url: '',
              seconds: int.tryParse('${r['lengthSeconds']}') ?? 0,
              source: 'YouTube',
            ));
          }
          if (tracks.isNotEmpty) {
            final name = '${_find(data, 'microformatDataRenderer') is Map ? (_find(data, 'microformatDataRenderer') as Map)['title'] : 'Imported playlist'}';
            onProgress(tracks.length, tracks.length);
            return ImportResult(name, Ranking.dedupe(tracks), tracks.length, 'YouTube');
          }
        } catch (_) {}
      }
    }
    throw const ImportException('No songs could be read. Check that the playlist is set to Public or Unlisted and try again.');
  }

  static Future<ImportResult> _spotify(String link, ImportProgress onProgress) async {
    var url = link;
    if (url.toLowerCase().contains('spotify.link')) url = await _resolve(url);
    final m = RegExp(r'(?:open\.spotify\.com/(?:intl-[a-z]+/)?(?:user/[^/]+/)?|spotify:)(playlist|album)[/:]([A-Za-z0-9]+)').firstMatch(url);
    if (m == null) throw const ImportException('Paste a Spotify playlist or album link.');
    final kind = m.group(1)!;
    final id = m.group(2)!;
    String html = '';
    for (final path in ['/embed/$kind/$id', '/embed/$kind/$id?utm_source=generator', '/embed/$kind/$id?theme=0']) {
      final body = await _page('https://open.spotify.com$path');
      if (body != null && body.contains('__NEXT_DATA__')) {
        html = body;
        break;
      }
    }
    if (html.isEmpty) throw const ImportException('Spotify did not respond. Check the link and your connection.');
    final data = RegExp(r'<script[^>]*id="__NEXT_DATA__"[^>]*>(.*?)</script>', dotAll: true).firstMatch(html);
    if (data == null) throw const ImportException('Could not read this Spotify link. Make sure the playlist is public.');
    dynamic json;
    try {
      json = jsonDecode(data.group(1)!);
    } catch (_) {
      throw const ImportException('Could not read this Spotify link. Make sure the playlist is public.');
    }
    final list = _find(json, 'trackList');
    if (list is! List || list.isEmpty) throw const ImportException('No songs found. Make sure the playlist is public, not private.');
    final entity = _find(json, 'entity');
    final wanted = <MapEntry<String, String>>[];
    for (final t in list) {
      if (t is! Map) continue;
      final title = '${t['title'] ?? t['name'] ?? ''}'.trim();
      final artist = '${t['subtitle'] ?? t['artists'] ?? ''}'.replaceAll('\u00a0', ' ').trim();
      if (title.isNotEmpty) wanted.add(MapEntry(title, artist));
    }
    final name = entity is Map ? '${entity['name'] ?? entity['title'] ?? 'Imported playlist'}' : 'Imported playlist';
    return _match(name, wanted, onProgress, 'Spotify');
  }

  static Future<ImportResult> _saavn(String link, ImportProgress onProgress) async {
    final m = RegExp(r'saavn\.com/(?:s/)?(featured|playlist|album)/[^/]+/([A-Za-z0-9_\-]+)').firstMatch(link) ??
        RegExp(r'saavn\.com/(?:s/)?(featured|playlist|album)/([A-Za-z0-9_\-]+)(?:[/?#]|$)').firstMatch(link);
    if (m == null) throw const ImportException('Paste a JioSaavn playlist or album link.');
    final type = m.group(1) == 'album' ? 'album' : 'playlist';
    final detail = await SaavnApi.byToken(m.group(2)!, type);
    if (detail == null || detail.tracks.isEmpty) throw const ImportException('No songs found in this JioSaavn link.');
    onProgress(detail.tracks.length, detail.tracks.length);
    return ImportResult(detail.title.isEmpty ? 'Imported playlist' : detail.title, Ranking.dedupe(detail.tracks), detail.tracks.length, 'JioSaavn');
  }

  static Future<ImportResult> _deezer(String link, ImportProgress onProgress) async {
    var url = link;
    if (!url.contains('deezer.com/')) url = await _resolve(url);
    final m = RegExp(r'deezer\.com/(?:[a-z]{2}(?:-[a-z]{2})?/)?(playlist|album)/(\d+)').firstMatch(url);
    if (m == null) throw const ImportException('Paste a Deezer playlist or album link.');
    final kind = m.group(1)!;
    final id = m.group(2)!;
    final head = await _page('https://api.deezer.com/$kind/$id');
    if (head == null) throw const ImportException('Deezer did not respond. Check the link and your connection.');
    final info = jsonDecode(head);
    if (info is! Map || info['error'] != null) throw const ImportException('This Deezer playlist is private or does not exist.');
    final wanted = <MapEntry<String, String>>[];
    var next = 'https://api.deezer.com/$kind/$id/tracks?limit=100';
    var guard = 0;
    while (next.isNotEmpty && wanted.length < 400 && guard++ < 6) {
      final body = await _page(next);
      if (body == null) break;
      final j = jsonDecode(body);
      if (j is! Map) break;
      for (final t in (j['data'] as List? ?? const [])) {
        if (t is! Map) continue;
        final title = '${t['title'] ?? ''}'.trim();
        final artist = '${(t['artist'] as Map?)?['name'] ?? ''}'.trim();
        if (title.isNotEmpty) wanted.add(MapEntry(title, artist));
      }
      next = '${j['next'] ?? ''}';
    }
    if (wanted.isEmpty) throw const ImportException('No songs found in this Deezer link.');
    return _match('${info['title'] ?? 'Imported playlist'}', wanted, onProgress, 'Deezer');
  }

  static Future<ImportResult> _apple(String link, ImportProgress onProgress) async {
    final html = await _page(link.replaceFirst('itunes.apple.com', 'music.apple.com'));
    if (html == null) throw const ImportException('Apple Music did not respond. Check the link and your connection.');
    final wanted = <MapEntry<String, String>>[];
    var name = 'Imported playlist';
    for (final m in RegExp(r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', dotAll: true).allMatches(html)) {
      try {
        final j = jsonDecode(m.group(1)!);
        final tracks = _find(j, 'track');
        if (j is Map && '${j['name'] ?? ''}'.isNotEmpty) name = '${j['name']}';
        if (tracks is List) {
          for (final t in tracks) {
            if (t is! Map) continue;
            final title = '${t['name'] ?? ''}'.trim();
            final by = t['byArtist'];
            final artist = by is Map ? '${by['name'] ?? ''}' : (by is List && by.isNotEmpty && by.first is Map ? '${(by.first as Map)['name'] ?? ''}' : '');
            if (title.isNotEmpty) wanted.add(MapEntry(title, artist.trim()));
          }
        }
      } catch (_) {}
    }
    if (wanted.isEmpty) {
      final blob = RegExp(r'<script[^>]*id="serialized-server-data"[^>]*>(.*?)</script>', dotAll: true).firstMatch(html);
      if (blob != null) {
        try {
          final rows = <Map>[];
          _collect(jsonDecode(blob.group(1)!), (n) => n.containsKey('artistName') && n.containsKey('title'), rows);
          for (final r in rows) {
            final title = '${r['title']}'.trim();
            if (title.isNotEmpty) wanted.add(MapEntry(title, '${r['artistName']}'.trim()));
          }
        } catch (_) {}
      }
    }
    if (wanted.isEmpty) throw const ImportException('No songs found. Make sure the Apple Music playlist is public.');
    final seen = <String>{};
    wanted.retainWhere((w) => seen.add('${w.key}|${w.value}'));
    return _match(name, wanted, onProgress, 'Apple Music');
  }

  static Future<ImportResult> _match(
      String name, List<MapEntry<String, String>> wanted, ImportProgress onProgress, String source) async {
    final found = <Track>[];
    var done = 0;
    for (var i = 0; i < wanted.length; i += 4) {
      final chunk = wanted.skip(i).take(4).toList();
      final results = await Future.wait([
        for (final w in chunk)
          MusicApi.search('${w.key} ${w.value}').timeout(const Duration(seconds: 20), onTimeout: () => <Track>[])
      ]);
      for (var k = 0; k < chunk.length; k++) {
        final pick = _best(chunk[k].key, chunk[k].value, results[k]);
        if (pick != null) found.add(pick);
      }
      done += chunk.length;
      onProgress(done, wanted.length);
    }
    if (found.isEmpty) throw const ImportException('Could not match any songs from this playlist.');
    return ImportResult(name, Ranking.dedupe(found), wanted.length, source);
  }

  static double _coverage(String title, Track t) {
    final words = Ranking.baseTitle(title).split(' ').where((w) => w.length > 1).toList();
    if (words.isEmpty) return 0;
    final hay = '${Ranking.baseTitle(t.title)} ${Ranking.norm(t.artist)}';
    final hit = words.where((w) => Ranking.close(w, hay)).length;
    return hit / words.length;
  }

  static Track? _best(String title, String artist, List<Track> results) {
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

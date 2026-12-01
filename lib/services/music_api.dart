import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config.dart';
import '../models/track.dart';

class MusicApi {
  static const _audius = 'https://api.audius.co/v1';
  static const _jamendo = 'https://api.jamendo.com/v3.0';
  static const _enough = 12;

  static const genres = [
    'Electronic', 'Hip-Hop/Rap', 'Pop', 'Rock', 'Alternative', 'Ambient',
    'Acoustic', 'Metal', 'Jazz', 'Classical', 'Country', 'R&B/Soul',
    'Reggae', 'Latin', 'Lo-Fi', 'Folk', 'Funk', 'Blues', 'Punk',
    'World', 'Devotional', 'Soundtrack', 'Dancehall',
  ];

  static Future<dynamic> _get(Uri uri) async {
    try {
      final r = await http.get(uri).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static Future<List<Track>> _audiusList(Uri uri) async {
    final j = await _get(uri);
    if (j == null || j['data'] is! List) return [];
    final out = <Track>[];
    for (final t in j['data']) {
      if (t is! Map || t['is_streamable'] == false) continue;
      final art = (t['artwork'] ?? {}) as Map;
      final user = (t['user'] ?? {}) as Map;
      out.add(Track(
        id: 'audius:${t['id']}',
        title: '${t['title'] ?? ''}',
        artist: '${user['name'] ?? ''}',
        art: '${art['480x480'] ?? art['150x150'] ?? ''}',
        url: '$_audius/tracks/${t['id']}/stream?app_name=Zunely',
        seconds: (t['duration'] ?? 0) as int,
        source: 'Audius',
      ));
    }
    return out;
  }

  static Future<List<Track>> _audiusTrending(String? genre, String time) =>
      _audiusList(Uri.parse('$_audius/tracks/trending').replace(queryParameters: {
        'app_name': 'Zunely',
        'time': time,
        'limit': '25',
        if (genre != null) 'genre': genre,
      }));

  static Future<List<Track>> _audiusSearch(String q) =>
      _audiusList(Uri.parse('$_audius/tracks/search')
          .replace(queryParameters: {'query': q, 'app_name': 'Zunely', 'limit': '25'}));

  static bool get hasJamendo => Config.jamendoClientId.isNotEmpty;

  static Future<List<Track>> _jamendoList(Map<String, String> extra) async {
    if (!hasJamendo) return [];
    final j = await _get(Uri.parse('$_jamendo/tracks/').replace(queryParameters: {
      'client_id': Config.jamendoClientId,
      'format': 'json',
      'limit': '25',
      'audioformat': 'mp32',
      ...extra,
    }));
    if (j == null || j['results'] is! List) return [];
    return [
      for (final t in j['results'])
        if ('${t['audio']}'.isNotEmpty)
          Track(
            id: 'jamendo:${t['id']}',
            title: '${t['name']}',
            artist: '${t['artist_name']}',
            art: '${t['image'] ?? ''}',
            url: '${t['audio']}',
            seconds: (t['duration'] ?? 0) as int,
            source: 'Jamendo',
          )
    ];
  }

  static Future<List<Track>> jamendoPopular() => _jamendoList({'order': 'popularity_week'});

  static Future<List<Track>> _openverse(String q) async {
    final j = await _get(Uri.https('api.openverse.org', '/v1/audio/', {'q': q, 'page_size': '25'}));
    if (j == null || j['results'] is! List) return [];
    return [
      for (final t in j['results'])
        if ('${t['url']}'.startsWith('http'))
          Track(
            id: 'openverse:${t['id']}',
            title: '${t['title'] ?? 'Untitled'}',
            artist: '${t['creator'] ?? 'Unknown artist'}',
            art: '${t['thumbnail'] ?? ''}'.replaceAll('null', ''),
            url: '${t['url']}',
            seconds: ((t['duration'] ?? 0) as int) ~/ 1000,
            source: 'Openverse',
          )
    ];
  }

  static List<Track> _merge(List<List<Track>> lists) {
    final seen = <String>{};
    final out = <Track>[];
    final longest = lists.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    for (var i = 0; i < longest; i++) {
      for (final l in lists) {
        if (i < l.length && seen.add('${l[i].title}|${l[i].artist}'.toLowerCase())) out.add(l[i]);
      }
    }
    return out;
  }

  static Future<List<Track>> trending({String? genre, String time = 'week'}) async {
    final first = await Future.wait([
      _audiusTrending(genre, time),
      if (genre != null)
        _jamendoList({'order': 'popularity_week', 'fuzzytags': genre.toLowerCase().split('/').first})
      else
        jamendoPopular(),
    ]);
    var out = _merge(first);
    if (out.length < _enough) out = _merge([out, await _openverse(genre ?? 'music')]);
    return out;
  }

  static Future<List<Track>> search(String q) async {
    final first = await Future.wait([_audiusSearch(q), _jamendoList({'search': q})]);
    var out = _merge(first);
    if (out.length < _enough) out = _merge([out, await _openverse(q)]);
    return out;
  }

  static Future<List<ArtistPick>> popularArtists() async {
    final j = await _get(Uri.parse('https://api.deezer.com/chart/0/artists?limit=36'));
    if (j == null || j['data'] is! List) return [];
    return [
      for (final a in j['data']) ArtistPick('${a['name']}', '${a['picture_medium'] ?? ''}')
    ];
  }
}

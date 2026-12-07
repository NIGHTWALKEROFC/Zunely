import 'dart:convert';
import 'package:dart_des/dart_des.dart';
import 'package:http/http.dart' as http;
import '../models/collection.dart';
import '../models/track.dart';
import 'settings_service.dart';

class SaavnHome {
  final List<Track> trending;
  final List<Collection> albums;
  final List<Collection> playlists;
  final List<Collection> charts;
  const SaavnHome({
    this.trending = const [],
    this.albums = const [],
    this.playlists = const [],
    this.charts = const [],
  });
}

class SaavnDetail {
  final String title;
  final String subtitle;
  final String art;
  final List<Track> tracks;
  final List<Collection> albums;
  const SaavnDetail({
    required this.title,
    this.subtitle = '',
    this.art = '',
    this.tracks = const [],
    this.albums = const [],
  });
}

class SaavnApi {
  static const _host = 'www.jiosaavn.com';
  static const _agent =
      'Mozilla/5.0 (Linux; Android 13; SM-G981B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Mobile Safari/537.36';
  static const supported = {
    'hindi', 'english', 'punjabi', 'tamil', 'telugu', 'marathi', 'gujarati', 'bengali',
    'kannada', 'bhojpuri', 'malayalam', 'urdu', 'haryanvi', 'rajasthani', 'odia', 'assamese',
  };

  static final _des = DES(key: utf8.encode('38346591'), mode: DESMode.ECB, paddingType: DESPaddingType.PKCS5);
  static final Map<String, Future<SaavnHome>> _homes = {};
  static List<String> languages = ['english'];

  static void setLanguages(Iterable<String> picked) {
    final l = [
      for (final p in picked)
        if (supported.contains(p.toLowerCase())) p.toLowerCase()
    ];
    languages = l.isEmpty ? ['english'] : l;
  }

  static void clearCache() => _homes.clear();

  static String _clean(Object? v) => '${v ?? ''}'
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .replaceAll('&#039;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .trim();

  static String _image(Object? v) => '${v ?? ''}'
      .replaceAll(RegExp(r'(50x50|150x150)'), '500x500')
      .replaceFirst('http://', 'https://');

  static Future<dynamic> _call(
    String call,
    Map<String, String> params, {
    String ctx = 'web6dot0',
    List<String>? langs,
  }) async {
    try {
      final uri = Uri.https(_host, '/api.php', {
        '__call': call,
        '_format': 'json',
        '_marker': '0',
        'api_version': '4',
        'ctx': ctx,
        ...params,
      });
      final cookie = (langs ?? languages).join('%2C');
      final r = await http.get(uri, headers: {
        'User-Agent': _agent,
        'Accept': 'application/json',
        'Cookie': 'L=$cookie; gdpr_acceptance=true',
      }).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static String? _decrypt(String enc) {
    try {
      final bytes = _des.decrypt(base64.decode(enc.trim()));
      return utf8.decode(bytes).replaceFirst('http://', 'https://');
    } catch (_) {
      return null;
    }
  }

  static String withQuality(String url) {
    if (!url.contains('saavncdn.com')) return url;
    final m = RegExp(r'_(12|48|96|160|320)\.mp4').firstMatch(url);
    if (m == null) return url;
    final have = int.parse(m.group(1)!);
    final want = SettingsService.i.bitrate;
    if (want >= have) return url;
    return url.replaceFirst(m.group(0)!, '_$want.mp4');
  }

  static Track? _track(Object? raw) {
    if (raw is! Map) return null;
    final more = raw['more_info'] is Map ? raw['more_info'] as Map : const {};
    final enc = '${more['encrypted_media_url'] ?? ''}';
    if (enc.isEmpty) return null;
    final base = _decrypt(enc);
    if (base == null) return null;
    final hq = '${more['320kbps']}' == 'true';
    final url = base.replaceAll(RegExp(r'_(12|48|96|160|320)\.mp4'), hq ? '_320.mp4' : '_160.mp4');
    final names = <String>[];
    final map = more['artistMap'];
    if (map is Map && map['primary_artists'] is List) {
      for (final a in map['primary_artists']) {
        if (a is Map && '${a['name']}'.isNotEmpty) names.add(_clean(a['name']));
      }
    }
    var artist = names.join(', ');
    if (artist.isEmpty) artist = _clean(more['music']);
    if (artist.isEmpty) artist = _clean(raw['subtitle']).split(' - ').first;
    final title = _clean(raw['title']);
    if (title.isEmpty) return null;
    return Track(
      id: 'saavn:${raw['id']}',
      title: title,
      artist: artist.isEmpty ? 'Unknown artist' : artist,
      art: _image(raw['image']),
      url: url,
      seconds: int.tryParse('${more['duration']}') ?? 0,
      source: 'JioSaavn',
    );
  }

  static List<Track> _tracks(Object? list) {
    if (list is! List) return [];
    final out = <Track>[];
    for (final t in list) {
      final x = _track(t);
      if (x != null) out.add(x);
    }
    return out;
  }

  static Collection? _collection(Object? raw, {String? forceKind}) {
    if (raw is! Map) return null;
    final id = '${raw['id'] ?? ''}';
    final title = _clean(raw['title'] ?? raw['name']);
    if (id.isEmpty || title.isEmpty) return null;
    final type = '${raw['type'] ?? ''}'.toLowerCase();
    final kind = forceKind ?? (type == 'album' ? 'album' : 'playlist');
    return Collection(
      id: id,
      kind: kind,
      title: title,
      subtitle: _clean(raw['subtitle'] ?? raw['header_desc']),
      art: _image(raw['image']),
    );
  }

  static List<Collection> _collections(Object? list, {String? forceKind}) {
    if (list is! List) return [];
    final out = <Collection>[];
    for (final c in list) {
      final x = _collection(c, forceKind: forceKind);
      if (x != null) out.add(x);
    }
    return out;
  }

  static Future<List<Track>> songsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final j = await _call('song.getDetails', {'pids': ids.join(',')});
    if (j is! Map) return [];
    if (j['songs'] is List) return _tracks(j['songs']);
    return _tracks(j.values.where((v) => v is Map).toList());
  }

  static Future<SaavnHome> home({List<String>? langs}) {
    final l = langs ?? languages;
    return _homes.putIfAbsent(l.join(','), () => _loadHome(l));
  }

  static Future<SaavnHome> _loadHome(List<String> langs) async {
    final j = await _call('webapi.getLaunchData', {}, langs: langs);
    if (j is! Map) return const SaavnHome();
    final trendingRaw = j['new_trending'];
    final ids = <String>[];
    final albums = <Collection>[];
    if (trendingRaw is List) {
      for (final t in trendingRaw) {
        if (t is! Map) continue;
        final type = '${t['type']}';
        if (type == 'song') {
          ids.add('${t['id']}');
        } else if (type == 'album') {
          final c = _collection(t, forceKind: 'album');
          if (c != null) albums.add(c);
        }
      }
    }
    final newAlbums = _collections(j['new_albums'], forceKind: 'album');
    final seen = albums.map((e) => e.id).toSet();
    albums.addAll(newAlbums.where((e) => seen.add(e.id)));
    final tracks = await songsByIds(ids.take(20).toList());
    return SaavnHome(
      trending: tracks,
      albums: albums,
      playlists: _collections(j['top_playlists'], forceKind: 'playlist'),
      charts: _collections(j['charts'], forceKind: 'playlist'),
    );
  }

  static Future<List<Track>> search(String q, {int n = 25}) async {
    final j = await _call('search.getResults', {'q': q, 'p': '1', 'n': '$n'});
    if (j is! Map) return [];
    return _tracks(j['results']);
  }

  static Future<List<Collection>> searchAlbums(String q) async {
    final j = await _call('search.getAlbumResults', {'q': q, 'p': '1', 'n': '15'});
    if (j is! Map) return [];
    return _collections(j['results'], forceKind: 'album');
  }

  static Future<List<Collection>> searchPlaylists(String q) async {
    final j = await _call('search.getPlaylistResults', {'q': q, 'p': '1', 'n': '15'});
    if (j is! Map) return [];
    return _collections(j['results'], forceKind: 'playlist');
  }

  static Future<List<ArtistPick>> searchArtists(String q) async {
    final j = await _call('search.getArtistResults', {'q': q, 'p': '1', 'n': '15'});
    if (j is! Map || j['results'] is! List) return [];
    return [
      for (final a in j['results'])
        if (a is Map && '${a['id']}'.isNotEmpty)
          ArtistPick(_clean(a['name']), _image(a['image']), id: '${a['id']}')
    ];
  }

  static Future<SaavnDetail?> album(String id) async {
    final j = await _call('content.getAlbumDetails', {'albumid': id});
    if (j is! Map) return null;
    return SaavnDetail(
      title: _clean(j['title'] ?? j['name']),
      subtitle: _clean(j['subtitle'] ?? j['header_desc']),
      art: _image(j['image']),
      tracks: _tracks(j['list']),
    );
  }

  static Future<SaavnDetail?> playlist(String id) async {
    final j = await _call('playlist.getDetails', {'listid': id, 'n': '100', 'p': '1'});
    if (j is! Map) return null;
    return SaavnDetail(
      title: _clean(j['title'] ?? j['listname']),
      subtitle: _clean(j['subtitle'] ?? j['header_desc']),
      art: _image(j['image']),
      tracks: _tracks(j['list']),
    );
  }

  static Future<SaavnDetail?> artist(String id) async {
    final j = await _call('artist.getArtistPageDetails', {
      'artistId': id,
      'n_song': '30',
      'n_album': '20',
      'page': '0',
      'sort_order': 'desc',
      'category': 'popularity',
    });
    if (j is! Map) return null;
    return SaavnDetail(
      title: _clean(j['name']),
      subtitle: _clean(j['subtitle']),
      art: _image(j['image']),
      tracks: _tracks(j['topSongs']),
      albums: _collections(j['topAlbums'], forceKind: 'album'),
    );
  }

  static Future<List<Track>> radio(String songId) async {
    final st = await _call(
      'webradio.createEntityStation',
      {'entity_id': jsonEncode([Uri.encodeComponent(songId)]), 'entity_type': 'queue'},
      ctx: 'android',
    );
    if (st is! Map || '${st['stationid']}'.isEmpty) return [];
    final j = await _call('webradio.getSong', {'stationid': '${st['stationid']}', 'k': '20'}, ctx: 'android');
    if (j is! Map) return [];
    final out = <Track>[];
    for (final e in j.values) {
      if (e is Map && e['song'] != null) {
        final t = _track(e['song']);
        if (t != null) out.add(t);
      }
    }
    return out;
  }

  static Future<String> lyrics(String songId) async {
    final j = await _call('lyrics.getLyrics', {'lyrics_id': songId});
    if (j is! Map) return '';
    return _clean(j['lyrics']).replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  }
}

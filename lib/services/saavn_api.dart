import 'dart:convert';
import 'package:dart_des/dart_des.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/catalog.dart';
import '../models/collection.dart';
import '../models/track.dart';
import 'settings_service.dart';
import 'connectivity_service.dart';
import 'source_health.dart';
import 'suggest_service.dart';

class SaavnHome {
  final List<Track> trending;
  final List<Collection> albums;
  final List<Collection> playlists;
  final List<Collection> charts;
  final List<ArtistPick> artists;
  const SaavnHome({
    this.trending = const [],
    this.albums = const [],
    this.playlists = const [],
    this.charts = const [],
    this.artists = const [],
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
    if (!SourceHealth.available('saavn')) return null;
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
      if (r.statusCode != 200) {
        SourceHealth.failure('saavn');
        return null;
      }
      SourceHealth.success('saavn');
      ConnectivityService.i.reportOk();
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      SourceHealth.failure('saavn');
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

  static String withQuality(String url) => withBitrate(url, SettingsService.i.bitrate);

  static String withBitrate(String url, int want) {
    if (!url.contains('saavncdn.com')) return url;
    final m = RegExp(r'_(12|48|96|160|320)\.mp4').firstMatch(url);
    if (m == null) return url;
    final have = int.parse(m.group(1)!);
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
    final k = l.join(',');
    return _homes.putIfAbsent(k, () => _homeWithDisk(k, l));
  }

  static Map<String, dynamic> _homeJson(SaavnHome h) => {
        'trending': [for (final t in h.trending) t.toMap()],
        'albums': [for (final c in h.albums) _collectionJson(c)],
        'playlists': [for (final c in h.playlists) _collectionJson(c)],
        'charts': [for (final c in h.charts) _collectionJson(c)],
        'artists': [for (final a in h.artists) {'name': a.name, 'picture': a.picture, 'id': a.id}],
      };

  static Map<String, dynamic> _collectionJson(Collection c) =>
      {'id': c.id, 'kind': c.kind, 'title': c.title, 'subtitle': c.subtitle, 'art': c.art};

  static Collection _collectionFrom(dynamic m) => Collection(
        id: '${m['id']}',
        kind: '${m['kind']}',
        title: '${m['title']}',
        subtitle: '${m['subtitle'] ?? ''}',
        art: '${m['art'] ?? ''}',
      );

  static SaavnHome _homeFrom(Map<String, dynamic> j) => SaavnHome(
        trending: [for (final t in (j['trending'] ?? []) as List) Track.fromMap(Map<String, dynamic>.from(t as Map))],
        albums: [for (final c in (j['albums'] ?? []) as List) _collectionFrom(c)],
        playlists: [for (final c in (j['playlists'] ?? []) as List) _collectionFrom(c)],
        charts: [for (final c in (j['charts'] ?? []) as List) _collectionFrom(c)],
        artists: [for (final a in (j['artists'] ?? []) as List) ArtistPick('${a['name']}', '${a['picture'] ?? ''}', id: '${a['id'] ?? ''}')],
      );

  static Future<SaavnHome> _homeWithDisk(String key, List<String> langs) async {
    final p = await SharedPreferences.getInstance();
    final slot = 'saavn_home:$key';
    SaavnHome? disk;
    final raw = p.getString(slot);
    final age = DateTime.now().millisecondsSinceEpoch - (p.getInt('$slot:at') ?? 0);
    if (raw != null) {
      try {
        disk = _homeFrom(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      } catch (_) {}
    }
    Future<SaavnHome> fresh() async {
      final h = await _loadHome(langs);
      if (h.albums.isNotEmpty || h.trending.isNotEmpty) {
        await p.setString(slot, jsonEncode(_homeJson(h)));
        await p.setInt('$slot:at', DateTime.now().millisecondsSinceEpoch);
      }
      return h;
    }

    if (disk != null && age < 12 * 3600 * 1000) {
      if (age > 20 * 60 * 1000) {
        fresh().then((h) => _homes[key] = Future.value(h)).catchError((_) => const SaavnHome());
      }
      return disk;
    }
    final h = await fresh();
    if (h.albums.isEmpty && h.trending.isEmpty && disk != null) return disk;
    return h;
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
    final recos = <ArtistPick>[];
    if (j['artist_recos'] is List) {
      for (final a in j['artist_recos']) {
        if (a is Map && '${a['id']}'.isNotEmpty) {
          recos.add(ArtistPick(_clean(a['name'] ?? a['title']), _image(a['image']), id: '${a['id']}'));
        }
      }
    }
    return SaavnHome(
      artists: recos,
      trending: tracks,
      albums: albums,
      playlists: _collections(j['top_playlists'], forceKind: 'playlist'),
      charts: _collections(j['charts'], forceKind: 'playlist'),
    );
  }

  static Future<List<Track>> search(String q, {int n = 25}) async {
    final j = await _call('search.getResults', {'q': q, 'p': '1', 'n': '$n'});
    if (j is! Map) return _mirrorSearch(q, n);
    return _tracks(j['results']);
  }

  static Future<List<Track>> _mirrorSearch(String q, int n) async {
    try {
      final r = await http
          .get(Uri.https('saavn.dev', '/api/search/songs', {'query': q, 'limit': '$n'}))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return [];
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final list = j is Map && j['data'] is Map ? (j['data'] as Map)['results'] : null;
      if (list is! List) return [];
      final out = <Track>[];
      for (final m in list) {
        if (m is! Map) continue;
        final dl = m['downloadUrl'];
        if (dl is! List || dl.isEmpty) continue;
        final url = '${(dl.last as Map)['url']}'.replaceFirst('http://', 'https://');
        final img = m['image'];
        final art = img is List && img.isNotEmpty ? '${(img.last as Map)['url']}' : '';
        final artists = m['artists'] is Map ? (m['artists'] as Map)['primary'] : null;
        final names = artists is List ? [for (final a in artists) if (a is Map) _clean(a['name'])] : <String>[];
        out.add(Track(
          id: 'saavn:${m['id']}',
          title: _clean(m['name']),
          artist: names.isEmpty ? 'Unknown artist' : names.join(', '),
          art: _image(art),
          url: url,
          seconds: int.tryParse('${m['duration']}') ?? 0,
          source: 'JioSaavn',
        ));
      }
      return out;
    } catch (_) {
      return [];
    }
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

  static Future<SaavnDetail?> byToken(String token, String type) async {
    final j = await _call('webapi.get', {'token': token, 'type': type, 'p': '1', 'n': '200'});
    if (j is! Map) return null;
    return SaavnDetail(
      title: _clean(j['title'] ?? j['name'] ?? j['listname']),
      subtitle: '',
      art: _image(j['image']),
      tracks: _tracks(j['list'] ?? j['songs']),
    );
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

  static Future<List<Suggestion>> autocomplete(String q) async {
    final j = await _call('autocomplete.get', {'query': q});
    if (j is! Map) return [];
    final out = <Suggestion>[];
    for (final key in ['topquery', 'songs', 'artists', 'albums']) {
      final sec = j[key];
      final data = sec is Map ? sec['data'] : null;
      if (data is! List) continue;
      for (final m in data.take(key == 'topquery' ? 1 : 3)) {
        if (m is! Map) continue;
        final title = _clean(m['title'] ?? m['name']);
        if (title.isEmpty) continue;
        final more = m['more_info'] is Map ? m['more_info'] as Map : const {};
        final sub = key == 'artists' ? 'Artist' : key == 'albums' ? 'Album' : _clean(more['primary_artists'] ?? m['subtitle']);
        out.add(Suggestion(title, subtitle: sub, art: _image(m['image']), kind: key == 'songs' ? 'song' : key));
      }
    }
    return out;
  }

  static Future<List<Collection>> artistLatestAlbums(String id, {int n = 3}) async {
    final j = await _call('artist.getArtistMoreAlbum', {
      'artistId': id,
      'page': '0',
      'category': 'latest',
      'sort_order': 'desc',
    });
    if (j is! Map) return [];
    final top = j['topAlbums'];
    final list = top is Map ? top['albums'] : j['albums'];
    return _collections(list, forceKind: 'album').take(n).toList();
  }

  static final Map<String, List<ArtistPick>> _similar = {};

  static Future<List<ArtistPick>> similarArtists(String id) async {
    final hit = _similar[id];
    if (hit != null) return hit;
    final j = await _call('artist.getArtistPageDetails', {
      'artistId': id,
      'n_song': '1',
      'n_album': '1',
      'page': '0',
      'sort_order': 'desc',
      'category': 'popularity',
    });
    if (j is! Map || j['similarArtists'] is! List) return [];
    final out = [
      for (final a in j['similarArtists'] as List)
        if (a is Map && '${a['id']}'.isNotEmpty && _clean(a['name'] ?? a['title']).isNotEmpty)
          ArtistPick(_clean(a['name'] ?? a['title']), _image(a['image']), id: '${a['id']}')
    ];
    if (out.isNotEmpty) _similar[id] = out;
    return out;
  }

  static Future<List<Track>> artistSongs(String id, {int max = 300}) async {
    final out = <Track>[];
    final seen = <String>{};
    var page = 0;
    while (out.length < max && page < 40) {
      final batch = await Future.wait([for (var i = 0; i < 4; i++) _artistPage(id, page + i)]);
      var added = 0;
      for (final b in batch) {
        for (final t in b) {
          if (seen.add(t.id)) {
            out.add(t);
            added++;
          }
        }
      }
      if (added == 0) break;
      page += 4;
    }
    return out;
  }

  static Future<List<Track>> _artistPage(String id, int page) async {
    final j = await _call('artist.getArtistMoreSong', {
      'artistId': id,
      'page': '$page',
      'sort_order': 'desc',
      'category': 'popularity',
    });
    if (j is! Map) return [];
    final top = j['topSongs'];
    if (top is Map) return _tracks(top['songs']);
    return _tracks(j['songs']);
  }

  static Future<List<Track>> playlistSongs(String q, {int take = 2}) async {
    final found = await searchPlaylists(q);
    if (found.isEmpty) return [];
    final words = [for (final w in q.toLowerCase().split(' ')) if (w.length > 2) w];
    final strong = found.where((c) {
      final t = c.title.toLowerCase();
      return words.every((w) => t.contains(w));
    }).toList();
    final weak = found.where((c) {
      final t = c.title.toLowerCase();
      return words.any((w) => t.contains(w));
    }).toList();
    final pick = (strong.isNotEmpty ? strong : weak.isNotEmpty ? weak : found).take(take).toList();
    final lists = await Future.wait([for (final c in pick) playlist(c.id)]);
    return [
      for (final d in lists)
        if (d != null) ...d.tracks
    ];
  }

  static Future<List<ArtistPick>> discoverArtists(List<String> langs, List<String> genres) async {
    final use = [
      for (final l in langs)
        if (supported.contains(l.toLowerCase())) l.toLowerCase()
    ];
    final picked = (use.isEmpty ? ['english'] : use).take(4).toList();
    final lists = await Future.wait([for (final l in picked) _artistsFor(l, genres)]);
    final out = <ArtistPick>[];
    final seen = <String>{};
    final longest = lists.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    for (var i = 0; i < longest; i++) {
      for (final l in lists) {
        if (i < l.length && seen.add(l[i].id)) out.add(l[i]);
      }
    }
    return out.take(45).toList();
  }

  static Future<List<ArtistPick>> _artistsFor(String lang, List<String> genres) async {
    final acc = <String, _Acc>{};
    final home = await SaavnApi.home(langs: [lang]);
    for (var i = 0; i < home.artists.length; i++) {
      final a = home.artists[i];
      acc.putIfAbsent(a.id, () => _Acc(a.id, a.name, a.picture)).w += 6.0 - i * 0.1;
    }
    final jobs = <Future<void>>[];
    for (final c in home.charts.take(2)) {
      jobs.add(() async {
        final j = await _call('playlist.getDetails', {'listid': c.id, 'n': '50', 'p': '1'}, langs: [lang]);
        if (j is Map) _collect(j['list'], acc, 1.0);
      }());
    }
    for (final g in genres.take(4)) {
      jobs.add(() async {
        final j = await _call('search.getResults', {'q': '$lang ${Catalog.query(g)}', 'p': '1', 'n': '25'});
        if (j is Map) _collect(j['results'], acc, 1.5);
      }());
    }
    await Future.wait(jobs);
    final list = acc.values.toList();
    for (final a in list) {
      if (a.image.isEmpty || a.image.contains('default')) a.w *= 0.2;
    }
    list.sort((a, b) => b.w.compareTo(a.w));
    return [for (final a in list.take(24)) ArtistPick(a.name, a.image, id: a.id)];
  }

  static void _collect(Object? list, Map<String, _Acc> acc, double w) {
    if (list is! List) return;
    for (final s in list) {
      if (s is! Map) continue;
      final more = s['more_info'] is Map ? s['more_info'] as Map : const {};
      final map = more['artistMap'];
      if (map is! Map || map['primary_artists'] is! List) continue;
      for (final a in map['primary_artists']) {
        if (a is! Map) continue;
        final id = '${a['id'] ?? ''}';
        final name = _clean(a['name']);
        if (id.isEmpty || name.isEmpty) continue;
        acc.putIfAbsent(id, () => _Acc(id, name, _image(a['image']))).w += w;
      }
    }
  }
}

class _Acc {
  final String id;
  final String name;
  final String image;
  double w = 0;
  _Acc(this.id, this.name, this.image);
}

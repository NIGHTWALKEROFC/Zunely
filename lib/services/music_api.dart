import 'dart:convert';
import 'dart:ui' as ui;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/catalog.dart';
import '../core/config.dart';
import '../models/collection.dart';
import '../models/track.dart';
import 'artwork_service.dart';
import 'connectivity_service.dart';
import 'chart_service.dart';
import 'metadata_service.dart';
import 'ranking.dart';
import 'saavn_api.dart';
import 'source_health.dart';
import 'suggest_service.dart';
import 'taste_service.dart';
import 'ytmusic_service.dart';
import 'youtube_service.dart';

class SearchBundle {
  final List<Track> tracks;
  final List<ArtistPick> artists;
  final List<Collection> albums;
  final List<Collection> playlists;
  final String? corrected;
  const SearchBundle(this.tracks, this.artists, this.albums, this.playlists, {this.corrected});

  bool get isEmpty => tracks.isEmpty && artists.isEmpty && albums.isEmpty && playlists.isEmpty;
}

class _Memo {
  final Future<List<Track>> value;
  final DateTime until;
  _Memo(this.value, this.until);
}

class MusicApi {
  static const _audius = 'https://api.audius.co/v1';
  static const _jamendo = 'https://api.jamendo.com/v3.0';
  static final Map<String, _Memo> _memo = {};
  static final Map<String, List<Track>> _lastGood = {};

  static void clearCache() {
    _memo.clear();
    SourceHealth.reset();
  }

  static Future<List<Track>> _cached(String key, Future<List<Track>> Function() load, {int minutes = 25}) {
    final hit = _memo[key];
    if (hit != null && hit.until.isAfter(DateTime.now())) return hit.value;
    final f = _withDisk(key, load, minutes);
    _memo[key] = _Memo(f, DateTime.now().add(Duration(minutes: minutes)));
    f.then((v) {
      if (v.isEmpty) _memo.remove(key);
    }).catchError((_) {
      _memo.remove(key);
    });
    return f;
  }

  static Future<List<Track>> _withDisk(String key, Future<List<Track>> Function() load, int minutes) async {
    final p = await SharedPreferences.getInstance();
    final slot = 'mc:$key';
    List<Track>? disk;
    final raw = p.getString(slot);
    final at = p.getInt('mc_at:$key') ?? 0;
    if (raw != null) {
      try {
        disk = [for (final m in jsonDecode(raw) as List) Track.fromMap(Map<String, dynamic>.from(m as Map))];
      } catch (_) {}
    }
    final age = DateTime.now().millisecondsSinceEpoch - at;
    Future<List<Track>> fresh() async {
      final v = await load();
      if (v.isNotEmpty) {
        await p.setString(slot, jsonEncode([for (final t in v) t.toMap()]));
        await p.setInt('mc_at:$key', DateTime.now().millisecondsSinceEpoch);
        final keys = p.getStringList('mc_keys') ?? <String>[];
        keys.remove(key);
        keys.add(key);
        while (keys.length > 70) {
          final old = keys.removeAt(0);
          await p.remove('mc:$old');
          await p.remove('mc_at:$old');
        }
        await p.setStringList('mc_keys', keys);
      }
      return v;
    }

    if (disk != null && disk.isNotEmpty && age < 24 * 3600 * 1000) {
      if (age >= minutes * 60 * 1000) fresh().catchError((_) => disk!);
      return disk;
    }
    try {
      final v = await fresh();
      if (v.isEmpty && disk != null) return disk;
      return v;
    } catch (_) {
      return disk ?? <Track>[];
    }
  }

  static Future<List<Track>> _safe(Future<List<Track>> f, {int seconds = 9}) =>
      f.timeout(Duration(seconds: seconds), onTimeout: () => <Track>[]).catchError((_) => <Track>[]);

  static String cleanTitle(String raw) {
    var t = raw.replaceAll(RegExp(r'\.(mp3|wav|ogg|flac|m4a)$', caseSensitive: false), '');
    t = t.replaceAll('_', ' ').replaceAll(RegExp(r'^\s*\d{1,3}\s*[-.)]\s*'), '');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.isEmpty ? 'Untitled' : t;
  }

  static String cleanArtist(String raw) {
    final a = raw.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return a.isEmpty || a.toLowerCase() == 'null' ? 'Unknown artist' : a;
  }

  static Future<dynamic> _get(Uri uri) async {
    try {
      final r = await http.get(uri).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      ConnectivityService.i.reportOk();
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
        title: cleanTitle('${t['title'] ?? ''}'),
        artist: cleanArtist('${user['name'] ?? ''}'),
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
            title: cleanTitle('${t['name']}'),
            artist: cleanArtist('${t['artist_name']}'),
            art: '${t['image'] ?? ''}',
            url: '${t['audio']}',
            seconds: (t['duration'] ?? 0) as int,
            source: 'Jamendo',
            dl: t['audiodownload_allowed'] == true ? '${t['audiodownload'] ?? ''}' : '',
          )
    ];
  }

  static Future<List<Track>> _openverse(String q) async {
    final j = await _get(Uri.https('api.openverse.org', '/v1/audio/', {'q': q, 'page_size': '30', 'category': 'music'}));
    if (j == null || j['results'] is! List) return [];
    return [
      for (final t in j['results'])
        if ('${t['url']}'.startsWith('http') && ((t['duration'] ?? 0) as int) >= 45000)
          Track(
            id: 'openverse:${t['id']}',
            title: cleanTitle('${t['title'] ?? ''}'),
            artist: cleanArtist('${t['creator'] ?? ''}'),
            art: '${t['thumbnail'] ?? ''}'.replaceAll('null', ''),
            url: '${t['url']}',
            seconds: ((t['duration'] ?? 0) as int) ~/ 1000,
            source: 'Openverse',
            dl: '${t['url']}',
          )
    ];
  }

  static Future<List<Track>> _archive(String q) async {
    final j = await _get(Uri.https('archive.org', '/advancedsearch.php', {
      'q': '($q) AND mediatype:audio',
      'fl[]': 'identifier',
      'rows': '6',
      'sort[]': 'downloads desc',
      'output': 'json',
    }));
    final docs = j is Map && j['response'] is Map ? (j['response'] as Map)['docs'] : null;
    if (docs is! List) return [];
    final jobs = <Future<Track?>>[];
    for (final d in docs.take(6)) {
      final id = '${(d as Map)['identifier']}';
      jobs.add(() async {
        final m = await _get(Uri.https('archive.org', '/metadata/$id'));
        if (m is! Map || m['files'] is! List) return null;
        final meta = m['metadata'] is Map ? m['metadata'] as Map : const {};
        for (final f in m['files']) {
          if (f is Map && '${f['name']}'.toLowerCase().endsWith('.mp3')) {
            final link = 'https://archive.org/download/$id/${Uri.encodeComponent('${f['name']}')}';
            return Track(
              id: 'archive:$id',
              title: cleanTitle('${f['title'] ?? meta['title'] ?? ''}'),
              artist: cleanArtist('${f['creator'] ?? meta['creator'] ?? ''}'),
              art: 'https://archive.org/services/img/$id',
              url: link,
              seconds: double.tryParse('${f['length']}')?.round() ?? 0,
              source: 'Archive',
              dl: link,
            );
          }
        }
        return null;
      }());
    }
    final done = await Future.wait(jobs);
    return [
      for (final t in done)
        if (t != null) t
    ];
  }

  static Future<List<Track>> searchYoutube(String q) => YoutubeService.search(q, limit: 20);

  static Future<List<Track>> trending({String? genre, String time = 'week'}) async {
    final langs = _saavnLangs(SaavnApi.languages);
    final homes = await Future.wait([
      for (final l in langs) SaavnApi.home(langs: [l]).then((h) => h.trending).catchError((_) => <Track>[])
    ]);
    var out = Ranking.interleave(homes);
    if (out.length < 6) {
      final cc = (ui.PlatformDispatcher.instance.locale.countryCode ?? 'US').toLowerCase();
      final chart = await _safe(ChartService.topSongs(cc, limit: 15), seconds: 25);
      out = Ranking.interleave([out, chart]);
    }
    if (out.length < 6) {
      final extra = await _safe(_audiusTrending(null, time));
      out = Ranking.interleave([out, extra]);
    }
    return ArtworkService.fill(out.take(20).toList());
  }

  static Future<List<Track>> search(String q, {void Function(List<Track>)? onQuick}) async {
    final saavnF = _safe(SaavnApi.search(q, n: 30), seconds: 8);
    final musicF = _safe(YtMusicService.search(q, limit: 20), seconds: 8);
    final ytF = _safe(YoutubeService.search(q, limit: 12), seconds: 8);
    final audiusF = _safe(_audiusSearch(q), seconds: 8);
    final jamendoF = _safe(_jamendoList({'search': q}), seconds: 8);
    final primary = await Future.wait([saavnF, musicF]);
    final quick = [...primary[0], ...primary[1]];
    if (onQuick != null && quick.isNotEmpty) onQuick(Ranking.rank(q, quick).take(40).toList());
    final grace = const Duration(milliseconds: 1800);
    final others = await Future.wait([
      for (final f in [ytF, audiusF, jamendoF]) f.timeout(grace, onTimeout: () => <Track>[]),
    ]);
    var all = [...quick, for (final o in others) ...o];
    if (Ranking.dedupe(all).length < 8) {
      all = [
        ...all,
        ...await _safe(_archive(q), seconds: 6),
        ...await _safe(_openverse(q), seconds: 6),
      ];
    }
    final key = Ranking.norm(q);
    if (all.isEmpty) return _lastGood[key] ?? [];
    final ranked = Ranking.rank(q, all).take(50).toList();
    final polished = await MetadataService.fill(ranked).timeout(const Duration(milliseconds: 2500), onTimeout: () => ranked).catchError((_) => ranked);
    final result = await ArtworkService.fill(polished).timeout(const Duration(milliseconds: 2500), onTimeout: () => polished).catchError((_) => polished);
    if (result.isNotEmpty) {
      _lastGood[key] = result;
      if (_lastGood.length > 40) _lastGood.remove(_lastGood.keys.first);
    }
    return result;
  }

  static bool _weak(String q, List<Track> list) {
    if (list.length < 4) return true;
    final tokens = Ranking.norm(q).split(' ').where((e) => e.isNotEmpty).toList();
    if (tokens.isEmpty) return false;
    for (final t in list.take(5)) {
      final hay = '${Ranking.norm(t.title)} ${Ranking.norm(t.artist)}';
      final hit = tokens.where((w) => hay.contains(w)).length;
      if (hit / tokens.length >= 0.6) return false;
    }
    return true;
  }

  static Future<SearchBundle> _bundle(String q, {String? corrected, void Function(SearchBundle)? onPartial}) async {
    var artists = <ArtistPick>[];
    var albums = <Collection>[];
    var playlists = <Collection>[];
    var tracks = <Track>[];
    var done = false;

    void emit() {
      if (!done && onPartial != null) onPartial(SearchBundle(tracks, artists, albums, playlists, corrected: corrected));
    }

    final artistsF = SaavnApi.searchArtists(q).then((v) {
      artists = v;
      emit();
      return v;
    }).catchError((_) => <ArtistPick>[]);
    final albumsF = SaavnApi.searchAlbums(q).then((v) {
      albums = v;
      emit();
      return v;
    }).catchError((_) => <Collection>[]);
    final playlistsF = SaavnApi.searchPlaylists(q).then((v) {
      playlists = v;
      emit();
      return v;
    }).catchError((_) => <Collection>[]);
    final tracksF = search(q, onQuick: (t) {
      tracks = t;
      emit();
    });
    final result = SearchBundle(await tracksF, await artistsF, await albumsF, await playlistsF, corrected: corrected);
    done = true;
    return result;
  }

  static Future<SearchBundle> searchAll(String q, {bool allowCorrection = true, void Function(SearchBundle)? onPartial}) async {
    final first = await _bundle(q, onPartial: onPartial);
    if (!allowCorrection || !_weak(q, first.tracks)) return first;
    final fix = await SuggestService.correction(q);
    if (fix == null) return first;
    final second = await _bundle(fix, corrected: fix);
    if (second.tracks.length >= first.tracks.length || first.isEmpty) return second;
    return first;
  }

  static Future<List<Track>> genreTrending(String genre, List<String> langs, {int limit = 30}) {
    final use = _saavnLangs(langs);
    return _cached('gtrend:$genre:${use.join(',')}', () async {
      final q = Catalog.query(genre);
      final lists = await Future.wait([
        for (final l in use) _safe(SaavnApi.playlistSongs('$l trending $q', take: 2), seconds: 14),
        for (final l in use) _safe(SaavnApi.search('$l trending $q songs', n: 20)),
        _safe(SaavnApi.playlistSongs('top $q', take: 1), seconds: 14),
      ]);
      var out = Ranking.dedupe(Ranking.interleave(lists));
      out = out.where((t) => !TasteService.i.wasSkipped(t.id)).toList();
      return ArtworkService.fill(out.take(limit).toList());
    }, minutes: 60);
  }

  static Future<List<Track>> newSongs() {
    final langs = _saavnLangs(SaavnApi.languages);
    return _cached('new-songs:${langs.join(',')}', () async {
      final homes = await Future.wait([
        for (final l in langs) SaavnApi.home(langs: [l]).then((h) => h.albums).catchError((_) => <Collection>[])
      ]);
      final albums = [for (final h in homes) ...h.take(4)];
      final details = await Future.wait([
        for (final a in albums) SaavnApi.album(a.id).catchError((_) => null),
      ]);
      final lists = [for (final d in details) if (d != null) d.tracks.take(3).toList()];
      return Ranking.dedupe(Ranking.interleave(lists)).take(30).toList();
    });
  }


  static List<String> _saavnLangs(List<String> langs) {
    final use = [
      for (final l in langs)
        if (SaavnApi.supported.contains(l.toLowerCase())) l.toLowerCase()
    ];
    return use.isEmpty ? ['english'] : use.take(3).toList();
  }

  static Future<List<Track>> genreFeed(String genre, List<String> langs, {int limit = 40}) {
    final use = _saavnLangs(langs);
    return _cached('genre:$genre:${use.join(',')}', () async {
      final q = Catalog.query(genre);
      final lists = await Future.wait([
        for (final l in use) _safe(SaavnApi.playlistSongs('$l $q', take: 2), seconds: 14),
        for (final l in use) _safe(SaavnApi.search('$l $q songs', n: 20)),
      ]);
      var out = Ranking.interleave(lists);
      if (out.length < 8) {
        out = Ranking.interleave([out, await _safe(YoutubeService.search('${use.first} $q songs', limit: 15))]);
      }
      out = out.where((t) => !TasteService.i.wasSkipped(t.id)).toList();
      return ArtworkService.fill(out.take(limit).toList());
    });
  }

  static Future<List<Track>> byLanguage(String language) async {
    final key = language.toLowerCase();
    if (SaavnApi.supported.contains(key)) {
      return _cached('lang:$key', () async {
        final h = await SaavnApi.home(langs: [key]);
        final more = await _safe(SaavnApi.search('$language top songs', n: 30));
        return Ranking.interleave([h.trending, more]).take(50).toList();
      });
    }
    return _cached('lang:$key', () => _safe(YoutubeService.search('$language songs', limit: 25), seconds: 12));
  }

  static Future<List<Track>> artistTop(String name, {int limit = 25}) {
    return _cached('artist:${Ranking.norm(name)}:$limit', () async {
      final found = await SaavnApi.searchArtists(name);
      final want = Ranking.norm(name);
      final match = found.where((a) => Ranking.norm(a.name) == want).firstOrNull ?? found.firstOrNull;
      if (match != null) {
        final songs = await SaavnApi.artistSongs(match.id, max: limit);
        if (songs.isNotEmpty) return songs.take(limit).toList();
      }
      final music = await _safe(YtMusicService.search(name, limit: limit));
      if (music.isNotEmpty) return music;
      return _safe(YoutubeService.search(name, limit: limit));
    });
  }

  static Future<List<Track>> artistMix(List<String> names, {Track? seed, int limit = 40}) async {
    final lists = await Future.wait([for (final n in names) _safe(artistTop(n, limit: 20), seconds: 14)]);
    final radio = seed == null ? <Track>[] : await _safe(related(seed), seconds: 12);
    var out = Ranking.interleave([...lists, radio]);
    out = out.where((t) => !TasteService.i.wasSkipped(t.id)).toList();
    return out.take(limit).toList();
  }

  static Future<List<Track>> _musicRadio(Track t) async {
    var video = t.id.startsWith('yt:') ? t.id.substring(3) : '';
    if (video.isEmpty) {
      final found = await _safe(YtMusicService.search('${t.title} ${Ranking.firstArtist(t.artist)}', limit: 3));
      if (found.isEmpty) return [];
      video = found.first.id.substring(3);
    }
    return _safe(YtMusicService.radio(video), seconds: 10);
  }

  static Future<List<Track>> related(Track t) async {
    var out = <Track>[];
    if (t.id.startsWith('saavn:')) out = await SaavnApi.radio(t.id.substring(6));
    if (out.length < 8) {
      final more = await _musicRadio(t);
      if (more.isNotEmpty) out = Ranking.interleave([out, more]);
    }
    if (out.length < 8) {
      final first = Ranking.firstArtist(t.artist);
      final unknown = first.isEmpty || first.toLowerCase().startsWith('unknown');
      final more = unknown ? await search(t.title) : await artistTop(first, limit: 20);
      out = Ranking.interleave([out, more]);
    }
    return out.where((x) => x.id != t.id && !TasteService.i.wasSkipped(x.id)).toList();
  }
}

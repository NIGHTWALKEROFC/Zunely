import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config.dart';
import '../models/collection.dart';
import '../models/track.dart';
import 'artwork_service.dart';
import 'saavn_api.dart';
import 'settings_service.dart';
import 'youtube_service.dart';

class SearchBundle {
  final List<Track> tracks;
  final List<ArtistPick> artists;
  final List<Collection> albums;
  final List<Collection> playlists;
  const SearchBundle(this.tracks, this.artists, this.albums, this.playlists);

  bool get isEmpty => tracks.isEmpty && artists.isEmpty && albums.isEmpty && playlists.isEmpty;
}

class MusicApi {
  static const _audius = 'https://api.audius.co/v1';
  static const _jamendo = 'https://api.jamendo.com/v3.0';
  static const _enough = 12;

  static const genres = [
    'Pop', 'Hip-Hop/Rap', 'Rock', 'Electronic', 'R&B/Soul', 'Lo-Fi', 'Acoustic', 'Alternative',
    'Indie', 'Bollywood', 'Devotional', 'Classical', 'Jazz', 'Blues', 'Country', 'Folk',
    'Reggae', 'Dancehall', 'Latin', 'Afrobeats', 'K-Pop', 'J-Pop', 'Metal', 'Punk', 'Funk',
    'Soundtrack', 'World', 'Ambient', 'House', 'Techno', 'Trance', 'Drum & Bass', 'Dubstep',
    'Trap', 'Disco', 'Synthwave', 'Instrumental', 'Gospel', 'Sufi', 'Ghazal',
  ];

  static const moods = [
    'Chill', 'Workout', 'Focus', 'Party', 'Sleep', 'Romance', 'Sad', 'Happy',
    'Road trip', 'Morning', 'Gaming', 'Study', 'Rainy day', 'Throwback',
  ];

  static const languages = [
    'English', 'Hindi', 'Malayalam', 'Tamil', 'Telugu', 'Kannada', 'Punjabi', 'Bengali',
    'Marathi', 'Gujarati', 'Bhojpuri', 'Urdu', 'Haryanvi', 'Rajasthani', 'Odia', 'Assamese',
    'Arabic', 'Spanish', 'French', 'Portuguese', 'Korean', 'Japanese',
  ];

  static const _audiusGenres = {
    'Electronic', 'Rock', 'Metal', 'Alternative', 'Hip-Hop/Rap', 'Experimental', 'Punk', 'Folk',
    'Pop', 'Ambient', 'Soundtrack', 'World', 'Jazz', 'Acoustic', 'Funk', 'R&B/Soul', 'Devotional',
    'Classical', 'Reggae', 'Country', 'Blues', 'Latin', 'Lo-Fi', 'Hyperpop', 'Dancehall',
    'Techno', 'Trap', 'House', 'Disco', 'Trance', 'Dubstep', 'Drum & Bass',
  };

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

  static Future<List<Track>> jamendoPopular() => _jamendoList({'order': 'popularity_week'});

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

  static List<Track> _priority(List<Track> first, List<List<Track>> rest) {
    final seen = <String>{};
    final out = <Track>[];
    for (final t in first) {
      if (seen.add('${t.title}|${t.artist}'.toLowerCase())) out.add(t);
    }
    for (final t in _merge(rest)) {
      if (seen.add('${t.title}|${t.artist}'.toLowerCase())) out.add(t);
    }
    return out;
  }

  static Future<List<Track>> _saavnSearch(String q) =>
      SettingsService.i.useSaavn ? SaavnApi.search(q) : Future.value(<Track>[]);

  static Future<List<Track>> searchYoutube(String q) => YoutubeService.search(q, limit: 20);

  static Future<List<Track>> trending({String? genre, String time = 'week'}) async {
    if (genre != null && !_audiusGenres.contains(genre)) return search('$genre music');
    final saavnF = SettingsService.i.useSaavn
        ? (genre == null
            ? SaavnApi.home().then((h) => h.trending)
            : SaavnApi.search('${genre.split('/').first} songs'))
        : Future.value(<Track>[]);
    final audiusF = _audiusTrending(genre, time);
    final jamendoF = genre != null
        ? _jamendoList({'order': 'popularity_week', 'fuzzytags': genre.toLowerCase().split('/').first})
        : jamendoPopular();
    final saavn = await saavnF;
    final others = [await audiusF, await jamendoF];
    var out = _priority(saavn, others);
    if (out.length < _enough) out = _merge([out, await _openverse(genre ?? 'music')]);
    return ArtworkService.fill(out);
  }

  static Future<List<Track>> search(String q) async {
    final saavnF = _saavnSearch(q);
    final audiusF = _audiusSearch(q);
    final jamendoF = _jamendoList({'search': q});
    final saavn = await saavnF;
    var out = _priority(saavn, [await audiusF, await jamendoF]);
    if (out.length < 10) {
      final yt = await YoutubeService.search(q, limit: 12);
      out = _priority(out, [yt]);
    }
    if (out.length < _enough) out = _merge([out, await _openverse(q)]);
    return ArtworkService.fill(out);
  }

  static Future<SearchBundle> searchAll(String q) async {
    final useSaavn = SettingsService.i.useSaavn;
    final tracksF = search(q);
    final artistsF = useSaavn ? SaavnApi.searchArtists(q) : Future.value(<ArtistPick>[]);
    final albumsF = useSaavn ? SaavnApi.searchAlbums(q) : Future.value(<Collection>[]);
    final playlistsF = useSaavn ? SaavnApi.searchPlaylists(q) : Future.value(<Collection>[]);
    return SearchBundle(await tracksF, await artistsF, await albumsF, await playlistsF);
  }

  static Future<List<Track>> byLanguage(String language) async {
    final key = language.toLowerCase();
    var out = <Track>[];
    if (SettingsService.i.useSaavn && SaavnApi.supported.contains(key)) {
      final h = await SaavnApi.home(langs: [key]);
      out = h.trending;
      if (out.length < 12) out = _priority(out, [await SaavnApi.search('$language songs')]);
    }
    if (out.length < 12) out = _priority(out, [await search('$language songs')]);
    return out;
  }

  static Future<List<Track>> byMood(String mood) => search('$mood songs');

  static Future<List<Track>> related(Track t) async {
    if (t.id.startsWith('saavn:')) {
      final r = await SaavnApi.radio(t.id.substring(6));
      if (r.isNotEmpty) return r;
    }
    if (t.id.startsWith('yt:')) {
      final r = await YoutubeService.related(t);
      if (r.isNotEmpty) return r;
    }
    final artist = t.artist.trim();
    final unknown = artist.isEmpty || artist.toLowerCase().startsWith('unknown');
    return search(unknown ? t.title : artist);
  }

  static Future<List<ArtistPick>> popularArtists() async {
    final j = await _get(Uri.parse('https://api.deezer.com/chart/0/artists?limit=36'));
    if (j == null || j['data'] is! List) return [];
    return [
      for (final a in j['data']) ArtistPick('${a['name']}', '${a['picture_medium'] ?? ''}')
    ];
  }
}

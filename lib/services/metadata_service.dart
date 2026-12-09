import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';
import 'ranking.dart';

class MetadataService {
  static const _agent = 'Zunely/1.0 (https://nightwalker0.blogspot.com)';
  static final Map<String, Track> _cache = {};
  static Future<void> _gate = Future.value();

  static bool _needs(Track t) {
    if (_cache.containsKey(t.id)) return false;
    return const {'Jamendo', 'Audius', 'Openverse', 'Archive', 'YouTube'}.contains(t.source);
  }

  static Future<T> _queued<T>(Future<T> Function() job) {
    final next = _gate.then((_) => job());
    _gate = next.then((_) => Future.delayed(const Duration(milliseconds: 1100)), onError: (_) => Future.delayed(const Duration(milliseconds: 1100)));
    return next;
  }

  static Future<dynamic> _json(Uri uri) async {
    try {
      final r = await http.get(uri, headers: {'User-Agent': _agent, 'Accept': 'application/json'}).timeout(const Duration(seconds: 6));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static Future<Track> _fromOdesli(Track t) async {
    final video = t.id.substring(3);
    final j = await _json(Uri.https('api.song.link', '/v1-alpha.1/links', {
      'url': 'https://www.youtube.com/watch?v=$video',
      'userCountry': 'US',
    }));
    if (j is! Map) return t;
    final id = '${j['entityUniqueId'] ?? ''}';
    final entities = j['entitiesByUniqueId'];
    if (entities is! Map) return t;
    Map? best;
    final primary = entities[id];
    if (primary is Map && '${primary['apiProvider']}' != 'youtube') best = primary;
    best ??= entities.values.whereType<Map>().where((e) => '${e['apiProvider']}' != 'youtube' && '${e['title'] ?? ''}'.isNotEmpty).firstOrNull;
    if (best == null) return t;
    final title = '${best['title'] ?? ''}'.trim();
    final artist = '${best['artistName'] ?? ''}'.trim();
    final art = '${best['thumbnailUrl'] ?? ''}'.trim();
    if (title.isEmpty || artist.isEmpty) return t;
    return t.copyWith(title: title, artist: artist, art: art.isEmpty ? null : art);
  }

  static Future<Track> _fromItunes(Track t) async {
    final title = Ranking.baseTitle(t.title);
    final artist = Ranking.firstArtist(t.artist);
    if (title.length < 2) return t;
    final j = await _json(Uri.https('itunes.apple.com', '/search', {
      'term': '$title $artist',
      'media': 'music',
      'entity': 'song',
      'limit': '5',
    }));
    if (j is! Map || j['results'] is! List) return t;
    for (final m in j['results']) {
      if (m is! Map) continue;
      final name = '${m['trackName'] ?? ''}'.trim();
      final by = '${m['artistName'] ?? ''}'.trim();
      if (name.isEmpty || by.isEmpty) continue;
      final sameTitle = Ranking.baseTitle(name) == title;
      final sameArtist = artist.isEmpty || Ranking.norm(by).contains(Ranking.norm(artist)) || Ranking.norm(artist).contains(Ranking.norm(by));
      if (!sameTitle || !sameArtist) continue;
      final art = '${m['artworkUrl100'] ?? ''}'.replaceAll('100x100bb', '600x600bb');
      return t.copyWith(title: name, artist: by, art: t.art.isEmpty && art.isNotEmpty ? art : null);
    }
    return t;
  }

  static Future<Track> _fromBrainz(Track t) async {
    final title = Ranking.baseTitle(t.title);
    final artist = Ranking.firstArtist(t.artist);
    if (title.length < 2 || artist.toLowerCase().startsWith('unknown')) return t;
    final j = await _queued(() => _json(Uri.https('musicbrainz.org', '/ws/2/recording/', {
          'query': 'recording:"$title" AND artist:"$artist"',
          'fmt': 'json',
          'limit': '3',
        })));
    if (j is! Map || j['recordings'] is! List) return t;
    for (final r in j['recordings']) {
      if (r is! Map || (r['score'] ?? 0) < 90) continue;
      final credit = r['artist-credit'];
      final names = credit is List ? [for (final c in credit) if (c is Map) '${c['name'] ?? ''}'.trim()] : <String>[];
      final fixedTitle = '${r['title'] ?? ''}'.trim();
      if (fixedTitle.isEmpty || names.isEmpty) continue;
      var art = '';
      final releases = r['releases'];
      if (t.art.isEmpty && releases is List && releases.isNotEmpty && releases.first is Map) {
        art = 'https://coverartarchive.org/release/${(releases.first as Map)['id']}/front-500';
      }
      return t.copyWith(title: fixedTitle, artist: names.where((e) => e.isNotEmpty).join(', '), art: art.isEmpty ? null : art);
    }
    return t;
  }

  static Future<Track> clean(Track t) async {
    if (!_needs(t)) return _cache[t.id] ?? t;
    Track out = t;
    try {
      if (t.id.startsWith('yt:')) {
        out = await _fromOdesli(t);
      } else {
        out = await _fromItunes(t);
        if (out.title == t.title && out.artist == t.artist) out = await _fromBrainz(t);
      }
    } catch (_) {}
    _cache[t.id] = out;
    return out;
  }

  static Future<List<Track>> fill(List<Track> list, {int budget = 4, int seconds = 4}) async {
    final targets = <int>[];
    for (var i = 0; i < list.length && targets.length < budget; i++) {
      if (_needs(list[i])) targets.add(i);
    }
    final result = [...list];
    for (var i = 0; i < result.length; i++) {
      final c = _cache[result[i].id];
      if (c != null) result[i] = c;
    }
    if (targets.isEmpty) return result;
    final jobs = [
      for (final i in targets)
        clean(list[i]).timeout(Duration(seconds: seconds), onTimeout: () => list[i]).then((t) => result[i] = t)
    ];
    await Future.wait(jobs);
    return result;
  }
}

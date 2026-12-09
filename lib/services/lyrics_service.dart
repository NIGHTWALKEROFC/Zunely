import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';
import 'ranking.dart';
import 'saavn_api.dart';

class LyricLine {
  final Duration at;
  final String text;
  const LyricLine(this.at, this.text);
}

class Lyrics {
  final List<LyricLine> synced;
  final String plain;
  const Lyrics({this.synced = const [], this.plain = ''});

  bool get isEmpty => synced.isEmpty && plain.trim().isEmpty;
}

class LyricsService {
  static const _agent = 'Zunely/1.0 (https://nightwalker0.blogspot.com)';
  static final Map<String, Lyrics> _cache = {};

  static Future<Lyrics> fetch(Track t) async {
    final hit = _cache[t.id];
    if (hit != null) return hit;
    Lyrics result = const Lyrics();
    final title = _cleanTitle(t.title);
    final artist = Ranking.firstArtist(t.artist);
    result = await _lrclibGet(title, artist, t.seconds);
    if (result.isEmpty) result = await _lrclibSearch('$title $artist');
    if (result.isEmpty && title != t.title) result = await _lrclibSearch(t.title);
    if (result.isEmpty && t.id.startsWith('saavn:')) {
      final text = await SaavnApi.lyrics(t.id.substring(6));
      if (text.trim().isNotEmpty) result = Lyrics(plain: text.trim());
    }
    if (result.isEmpty) result = await _ovh(artist, title);
    if (!result.isEmpty) _cache[t.id] = result;
    return result;
  }

  static String _cleanTitle(String s) {
    final t = s
        .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'\s+-\s+.*$'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return t.isEmpty ? s : t;
  }

  static Future<dynamic> _json(Uri uri) async {
    try {
      final r = await http.get(uri, headers: {'User-Agent': _agent}).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  static Lyrics _from(Object? m) {
    if (m is! Map) return const Lyrics();
    final synced = '${m['syncedLyrics'] ?? ''}';
    final plain = '${m['plainLyrics'] ?? ''}';
    final lines = _parse(synced);
    if (lines.isNotEmpty) return Lyrics(synced: lines, plain: plain);
    return Lyrics(plain: plain.trim());
  }

  static Future<Lyrics> _lrclibGet(String title, String artist, int seconds) async {
    if (title.isEmpty || artist.isEmpty) return const Lyrics();
    final j = await _json(Uri.https('lrclib.net', '/api/get', {
      'track_name': title,
      'artist_name': artist,
      if (seconds > 0) 'duration': '$seconds',
    }));
    return _from(j);
  }

  static Future<Lyrics> _lrclibSearch(String q) async {
    final j = await _json(Uri.https('lrclib.net', '/api/search', {'q': q}));
    if (j is! List || j.isEmpty) return const Lyrics();
    Lyrics? plainOnly;
    for (final m in j.take(8)) {
      final l = _from(m);
      if (l.synced.isNotEmpty) return l;
      if (plainOnly == null && !l.isEmpty) plainOnly = l;
    }
    return plainOnly ?? const Lyrics();
  }

  static Future<Lyrics> _ovh(String artist, String title) async {
    if (artist.isEmpty || title.isEmpty) return const Lyrics();
    final j = await _json(Uri.https('api.lyrics.ovh', '/v1/${Uri.encodeComponent(artist)}/${Uri.encodeComponent(title)}'));
    if (j is Map && '${j['lyrics'] ?? ''}'.trim().isNotEmpty) return Lyrics(plain: '${j['lyrics']}'.trim());
    return const Lyrics();
  }

  static List<LyricLine> _parse(String lrc) {
    final out = <LyricLine>[];
    final re = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\]');
    for (final line in lrc.split('\n')) {
      final matches = re.allMatches(line).toList();
      if (matches.isEmpty) continue;
      final text = line.substring(matches.last.end).trim();
      for (final m in matches) {
        final min = int.parse(m.group(1)!);
        final sec = double.parse(m.group(2)!);
        out.add(LyricLine(Duration(milliseconds: ((min * 60 + sec) * 1000).round()), text));
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }
}

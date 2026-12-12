import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../models/track.dart';
import 'settings_service.dart';
import 'source_health.dart';

class _Resolved {
  final Uri url;
  final int length;
  final String mime;
  final DateTime expires;
  const _Resolved(this.url, this.length, this.mime, this.expires);
}

class YoutubeService {
  static final _yt = YoutubeExplode();
  static final Map<String, _Resolved> _cache = {};
  static final _agent = _clientAgent();

  static String _clientAgent() {
    try {
      final ctx = YoutubeApiClient.androidSdkless.payload['context'] as Map;
      final client = ctx['client'] as Map;
      return '${client['userAgent']}';
    } catch (_) {
      return 'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip';
    }
  }

  static String _cleanTitle(String raw) {
    var t = raw
        .replaceAll(RegExp(r'[\(\[][^\)\]]*(official|lyric|audio|video|visualizer|hd|4k|full song)[^\)\]]*[\)\]]', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*\|.*$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (t.isEmpty) t = raw.trim();
    return t;
  }

  static String _cleanArtist(String raw) {
    final a = raw
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .replaceAll(RegExp(r'VEVO$', caseSensitive: false), '')
        .trim();
    return a.isEmpty ? 'Unknown artist' : a;
  }

  static Track? fromVideo(Video v, {bool filter = false}) {
    final d = v.duration;
    if (filter && (v.isLive || d == null || d.inSeconds < 60 || d.inSeconds > 720)) return null;
    var title = _cleanTitle(v.title);
    var artist = _cleanArtist(v.author);
    final split = title.split(RegExp(r'\s+[-–]\s+'));
    if (split.length == 2 && split[0].length <= 40 && split[1].isNotEmpty) {
      artist = split[0].trim();
      title = split[1].trim();
    }
    return Track(
      id: 'yt:${v.id.value}',
      title: title,
      artist: artist,
      art: v.thumbnails.highResUrl,
      url: '',
      seconds: d?.inSeconds ?? 0,
      source: 'YouTube',
    );
  }

  static Future<List<Track>> search(String q, {int limit = 15}) async {
    if (!SourceHealth.available('youtube')) return [];
    try {
      final r = await _yt.search.search(q).timeout(const Duration(seconds: 12));
      final out = <Track>[];
      for (final v in r) {
        final t = fromVideo(v, filter: true);
        if (t == null) continue;
        out.add(t);
        if (out.length >= limit) break;
      }
      SourceHealth.success('youtube');
      return out;
    } catch (_) {
      SourceHealth.failure('youtube');
      return [];
    }
  }

  static Future<_Resolved> resolve(String id, {double? fraction}) async {
    final hit = fraction == null ? _cache[id] : null;
    if (hit != null && hit.expires.isAfter(DateTime.now())) return hit;
    final manifest = await _yt.videos.streams.getManifest(id);
    final all = manifest.audioOnly.toList();
    if (all.isEmpty) throw Exception('no audio stream');
    final mp4 = all.where((s) => s.container == StreamContainer.mp4).toList();
    final pool = mp4.isNotEmpty ? mp4 : all;
    pool.sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
    final pick = pool[((pool.length - 1) * (fraction ?? SettingsService.i.qualityFraction)).round()];
    final r = _Resolved(
      pick.url,
      pick.size.totalBytes,
      pick.container == StreamContainer.mp4 ? 'audio/mp4' : 'audio/webm',
      DateTime.now().add(const Duration(minutes: 40)),
    );
    if (fraction == null) _cache[id] = r;
    return r;
  }

  static void forget(String id) => _cache.remove(id);

  static String get userAgent => _agent;

  static Future<List<Track>> related(Track t, {int limit = 15}) =>
      search('${t.artist} ${t.title}', limit: limit);
}

class YtAudioSource extends StreamAudioSource {
  final String videoId;
  YtAudioSource(this.videoId, {super.tag});

  Stream<List<int>> _body(http.Client c, http.StreamedResponse r) async* {
    try {
      yield* r.stream;
    } finally {
      c.close();
    }
  }

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    final s = await YoutubeService.resolve(videoId);
    final from = start ?? 0;
    final to = end ?? s.length;
    final client = http.Client();
    try {
      final req = http.Request('GET', s.url)
        ..headers['User-Agent'] = YoutubeService._agent
        ..headers['Range'] = 'bytes=$from-${to - 1}';
      final res = await client.send(req);
      if (res.statusCode != 200 && res.statusCode != 206) {
        client.close();
        YoutubeService.forget(videoId);
        throw Exception('HTTP ${res.statusCode}');
      }
      return StreamAudioResponse(
        sourceLength: s.length,
        contentLength: to - from,
        offset: from,
        stream: _body(client, res),
        contentType: s.mime,
      );
    } catch (e) {
      client.close();
      YoutubeService.forget(videoId);
      rethrow;
    }
  }
}

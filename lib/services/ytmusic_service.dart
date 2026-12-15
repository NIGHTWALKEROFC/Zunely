import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';
import 'source_health.dart';

class YtMusicService {
  static const _base = 'https://music.youtube.com/youtubei/v1';
  static const _key = 'AIzaSyC9XL3ZjWddXya6X74dJoCTL-WEYFDNX30';
  static const _agent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:88.0) Gecko/20100101 Firefox/88.0';
  static const _songs = 'EgWKAQIIAWoMEA4QChADEAQQCRAF';
  static const _name = 'ytmusic';

  static Map<String, dynamic> _context() {
    final d = DateTime.now().toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return {
      'client': {'clientName': 'WEB_REMIX', 'clientVersion': '1.${d.year}${two(d.month)}${two(d.day)}.01.00'},
      'user': <String, dynamic>{},
    };
  }

  static Future<Map?> _post(String endpoint, Map<String, dynamic> body) async {
    if (!SourceHealth.available(_name)) return null;
    try {
      final r = await http
          .post(
            Uri.parse(endpoint.contains('?') ? '$_base/$endpoint&alt=json&key=$_key' : '$_base/$endpoint?alt=json&key=$_key'),
            headers: {'User-Agent': _agent, 'Content-Type': 'application/json', 'Origin': 'https://music.youtube.com'},
            body: jsonEncode({...body, 'context': _context()}),
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) {
        SourceHealth.failure(_name);
        return null;
      }
      SourceHealth.success(_name);
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map ? j : null;
    } catch (_) {
      SourceHealth.failure(_name);
      return null;
    }
  }

  static dynamic _nav(dynamic node, List<Object> path) {
    var cur = node;
    for (final p in path) {
      if (cur is Map && p is String) {
        cur = cur[p];
      } else if (cur is List && p is int && p >= 0 && p < cur.length) {
        cur = cur[p];
      } else {
        return null;
      }
    }
    return cur;
  }

  static int? _duration(String text) {
    if (!RegExp(r'^\d+(:\d+){1,2}$').hasMatch(text)) return null;
    var total = 0;
    for (final part in text.split(':')) {
      total = total * 60 + int.parse(part);
    }
    return total;
  }

  static String _art(Object? url) {
    final u = '$url';
    if (u.isEmpty || u == 'null') return '';
    return u.replaceFirst(RegExp(r'=w\d+-h\d+[^"]*$'), '=w544-h544-l90-rj').replaceFirst('http://', 'https://');
  }

  static String _lastThumb(dynamic thumbs) {
    if (thumbs is! List || thumbs.isEmpty) return '';
    final last = thumbs.last;
    return last is Map ? _art(last['url']) : '';
  }

  static ({List<String> artists, int? seconds}) _runs(List runs) {
    var list = [...runs];
    if (list.length > 2 && list[0] is Map && (list[0] as Map)['navigationEndpoint'] == null && _isDot(list[1])) {
      final t = '${(list[2] as Map)['text']}';
      final browse = '${_nav(list[2], ['navigationEndpoint', 'browseEndpoint', 'browseId'])}';
      if (!browse.startsWith('MPRE') && (browse.startsWith('UC') || _duration(t) != null || browse == 'null')) {
        list = list.sublist(2);
      }
    }
    final artists = <String>[];
    int? seconds;
    for (var i = 0; i < list.length; i += 2) {
      final run = list[i];
      if (run is! Map) continue;
      final text = '${run['text']}'.trim();
      if (text.isEmpty) continue;
      final d = _duration(text);
      if (d != null) {
        seconds = d;
        continue;
      }
      final browse = '${_nav(run, ['navigationEndpoint', 'browseEndpoint', 'browseId'])}';
      if (browse.startsWith('MPRE')) continue;
      if (RegExp(r'^\d{4}$').hasMatch(text) || RegExp(r'^[\d.,]+[KMB]?\s*(views|plays)?$', caseSensitive: false).hasMatch(text)) {
        continue;
      }
      artists.add(text);
    }
    return (artists: artists, seconds: seconds);
  }

  static bool _isDot(Object? run) => run is Map && '${run['text']}'.trim() == '•';

  static Future<List<Track>> search(String query, {int limit = 20}) async {
    final j = await _post('search', {'query': query, 'params': _songs});
    if (j == null) return [];
    final sections = _nav(j, [
      'contents', 'tabbedSearchResultsRenderer', 'tabs', 0, 'tabRenderer', 'content', 'sectionListRenderer', 'contents'
    ]);
    if (sections is! List) return [];
    final out = <Track>[];
    for (final s in sections) {
      final items = _nav(s, ['musicShelfRenderer', 'contents']) ?? _nav(s, ['itemSectionRenderer', 'contents']);
      if (items is! List) continue;
      for (final item in items) {
        try {
        final r = item is Map ? item['musicResponsiveListItemRenderer'] : null;
        if (r is! Map) continue;
        if ('${r['musicItemRendererDisplayPolicy']}' == 'MUSIC_ITEM_RENDERER_DISPLAY_POLICY_GREY_OUT') continue;
        final cols = r['flexColumns'];
        if (cols is! List || cols.length < 2) continue;
        final title = '${_nav(cols[0], ['musicResponsiveListItemFlexColumnRenderer', 'text', 'runs', 0, 'text'])}'.trim();
        final runs = <dynamic>[
          ...?(_nav(cols[1], ['musicResponsiveListItemFlexColumnRenderer', 'text', 'runs']) as List?),
        ];
        if (cols.length > 2) {
          final more = _nav(cols[2], ['musicResponsiveListItemFlexColumnRenderer', 'text', 'runs']);
          if (more is List) runs.addAll([{'text': ''}, ...more]);
        }
        final id = _nav(r, [
          'overlay', 'musicItemThumbnailOverlayRenderer', 'content', 'musicPlayButtonRenderer', 'playNavigationEndpoint',
          'watchEndpoint', 'videoId'
        ]);
        if (title.isEmpty || id == null) continue;
        final info = _runs(runs);
        if (info.seconds == null) continue;
        out.add(Track(
          id: 'yt:$id',
          title: title,
          artist: info.artists.isEmpty ? 'Unknown artist' : info.artists.join(', '),
          art: _lastThumb(_nav(r, ['thumbnail', 'musicThumbnailRenderer', 'thumbnail', 'thumbnails'])),
          url: '',
          seconds: info.seconds!,
          source: 'YouTube Music',
        ));
        if (out.length >= limit) return out;
        } catch (_) {
          continue;
        }
      }
    }
    return out;
  }

  static Future<List<Track>> radio(String videoId, {int limit = 25}) async {
    final j = await _post('next', {
      'enablePersistentPlaylistPanel': true,
      'isAudioOnly': true,
      'tunerSettingValue': 'AUTOMIX_SETTING_NORMAL',
      'videoId': videoId,
      'playlistId': 'RDAMVM$videoId',
      'params': 'wAEB',
    });
    if (j == null) return [];
    final list = _nav(j, [
      'contents', 'singleColumnMusicWatchNextResultsRenderer', 'tabbedRenderer', 'watchNextTabbedResultsRenderer', 'tabs',
      0, 'tabRenderer', 'content', 'musicQueueRenderer', 'content', 'playlistPanelRenderer', 'contents'
    ]);
    if (list is! List) return [];
    final out = <Track>[];
    for (final e in list) {
      try {
      if (e is! Map) continue;
      final d = e['playlistPanelVideoRenderer'] ?? _nav(e, ['playlistPanelVideoWrapperRenderer', 'primaryRenderer', 'playlistPanelVideoRenderer']);
      if (d is! Map || d['unplayableText'] != null) continue;
      final id = '${d['videoId']}';
      if (id == videoId || id == 'null') continue;
      final title = '${_nav(d, ['title', 'runs', 0, 'text'])}'.trim();
      final runs = _nav(d, ['longBylineText', 'runs']);
      final seconds = _duration('${_nav(d, ['lengthText', 'runs', 0, 'text'])}');
      if (title.isEmpty || runs is! List || seconds == null) continue;
      final info = _runs(runs);
      out.add(Track(
        id: 'yt:$id',
        title: title,
        artist: info.artists.isEmpty ? 'Unknown artist' : info.artists.join(', '),
        art: _lastThumb(_nav(d, ['thumbnail', 'thumbnails'])),
        url: '',
        seconds: seconds,
        source: 'YouTube Music',
      ));
      if (out.length >= limit) break;
      } catch (_) {
        continue;
      }
    }
    return out;
  }

  static Future<({String name, List<Track> tracks})?> playlist(String id, {int limit = 500}) async {
    final first = await _post('browse', {'browseId': id.startsWith('VL') ? id : 'VL$id'});
    if (first == null) return null;
    var name = '${_nav(first, ['header', 'musicDetailHeaderRenderer', 'title', 'runs', 0, 'text']) ?? _nav(first, ['header', 'musicEditablePlaylistDetailHeaderRenderer', 'header', 'musicDetailHeaderRenderer', 'title', 'runs', 0, 'text']) ?? _nav(first, ['header', 'musicResponsiveHeaderRenderer', 'title', 'runs', 0, 'text']) ?? _nav(first, ['contents', 'twoColumnBrowseResultsRenderer', 'tabs', 0, 'tabRenderer', 'content', 'sectionListRenderer', 'contents', 0, 'musicResponsiveHeaderRenderer', 'title', 'runs', 0, 'text']) ?? _nav(first, ['microformat', 'microformatDataRenderer', 'title']) ?? ''}'.trim();
    if (name.isEmpty || name == 'null') name = 'Imported playlist';
    final out = <Track>[];
    final seen = <String>{};

    void take(dynamic items) {
      if (items is! List) return;
      for (final item in items) {
        final r = item is Map ? item['musicResponsiveListItemRenderer'] : null;
        if (r is! Map) continue;
        try {
          final vid = '${_nav(r, ['playlistItemData', 'videoId']) ?? _nav(r, ['overlay', 'musicItemThumbnailOverlayRenderer', 'content', 'musicPlayButtonRenderer', 'playNavigationEndpoint', 'watchEndpoint', 'videoId'])}';
          if (vid.isEmpty || vid == 'null' || !seen.add(vid)) continue;
          final cols = r['flexColumns'];
          if (cols is! List || cols.isEmpty) continue;
          final title = '${_nav(cols[0], ['musicResponsiveListItemFlexColumnRenderer', 'text', 'runs', 0, 'text'])}'.trim();
          if (title.isEmpty || title == 'null') continue;
          final runs = cols.length > 1 ? _nav(cols[1], ['musicResponsiveListItemFlexColumnRenderer', 'text', 'runs']) : null;
          final ({List<String> artists, int? seconds}) info = runs is List ? _runs(runs) : (artists: <String>[], seconds: null);
          var seconds = info.seconds;
          final fixed = r['fixedColumns'];
          if (seconds == null && fixed is List && fixed.isNotEmpty) {
            seconds = _duration('${_nav(fixed[0], ['musicResponsiveListItemFixedColumnRenderer', 'text', 'runs', 0, 'text'])}');
          }
          out.add(Track(
            id: 'yt:$vid',
            title: title,
            artist: info.artists.isEmpty ? 'Unknown artist' : info.artists.join(', '),
            art: _lastThumb(_nav(r, ['thumbnail', 'musicThumbnailRenderer', 'thumbnail', 'thumbnails'])),
            url: '',
            seconds: seconds ?? 0,
            source: 'YouTube Music',
          ));
        } catch (_) {
          continue;
        }
      }
    }

    String? token(dynamic node) {
      if (node is! Map) return null;
      final direct = _nav(node, ['continuations', 0, 'nextContinuationData', 'continuation']);
      if (direct != null) return '$direct';
      final item = _nav(node, ['contents']);
      if (item is List && item.isNotEmpty) {
        final last = item.last;
        final t = _nav(last, ['continuationItemRenderer', 'continuationEndpoint', 'continuationCommand', 'token']);
        if (t != null) return '$t';
      }
      return null;
    }

    final shelf = _nav(first, ['contents', 'twoColumnBrowseResultsRenderer', 'secondaryContents', 'sectionListRenderer', 'contents', 0, 'musicPlaylistShelfRenderer']) ??
        _nav(first, ['contents', 'singleColumnBrowseResultsRenderer', 'tabs', 0, 'tabRenderer', 'content', 'sectionListRenderer', 'contents', 0, 'musicPlaylistShelfRenderer']);
    take(_nav(shelf, ['contents']));
    var next = token(shelf);
    var guard = 0;
    while (next != null && out.length < limit && guard++ < 12) {
      final j = await _post('browse?ctoken=$next&continuation=$next&type=next', {});
      if (j == null) break;
      final cont = _nav(j, ['continuationContents', 'musicPlaylistShelfContinuation']);
      if (cont != null) {
        take(_nav(cont, ['contents']));
        next = token(cont);
        continue;
      }
      final actions = _nav(j, ['onResponseReceivedActions', 0, 'appendContinuationItemsAction', 'continuationItems']);
      take(actions);
      next = actions is List && actions.isNotEmpty
          ? (_nav(actions.last, ['continuationItemRenderer', 'continuationEndpoint', 'continuationCommand', 'token']) as String?)
          : null;
    }
    return out.isEmpty ? null : (name: name, tracks: out.take(limit).toList());
  }
}

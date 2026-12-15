import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'account.dart';
import 'connectivity_service.dart';
import 'download_service.dart';
import 'integrity.dart';
import 'lyrics_service.dart';
import 'play_log.dart';
import 'track_fallback.dart';
import 'history_service.dart';
import 'widget_service.dart';
import 'music_api.dart';
import 'saavn_api.dart';
import 'settings_service.dart';
import 'stats_service.dart';
import 'taste_service.dart';
import 'youtube_service.dart';

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final i = PlayerService._();

  final equalizer = AndroidEqualizer();
  final loudness = AndroidLoudnessEnhancer();
  final notice = ValueNotifier<String?>(null);

  late final AudioPlayer player = AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: [equalizer, loudness]),
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 30),
        maxBufferDuration: Duration(seconds: 120),
        bufferForPlaybackDuration: Duration(milliseconds: 1500),
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 4),
        prioritizeTimeOverSizeThresholds: true,
      ),
    ),
  );

  List<Track> queue = [];
  int index = 0;
  ConcatenatingAudioSource? _concat;
  bool _extending = false;
  Timer? _ticker;
  DateTime? sleepAt;
  final sleepLeft = ValueNotifier<Duration?>(null);
  bool _sleepHold = false;
  StreamSubscription<Duration>? _posSub;
  bool sleepAfterSong = false;
  Track? _tracking;
  int _heard = 0;
  Timer? _fader;
  double _volume = 1;
  int _saveTick = 0;

  Track? get current => queue.isEmpty ? null : queue[index.clamp(0, queue.length - 1)];

  void init() {
    player.currentIndexStream.listen(_onIndex);
    player.playerStateStream.listen(_onState);
    player.playbackEventStream.listen((_) {}, onError: _onError);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _checkSleep();
      if (_tracking != null && player.playing && player.processingState == ProcessingState.ready) {
        _heard++;
        if (_heard == 5) HistoryService.add(_tracking!);
      }
      if (player.playing && ++_saveTick % 5 == 0) _saveResume();
    });
    _fader = Timer.periodic(const Duration(milliseconds: 350), (_) => _fade());
    applySettings();
  }

  void _onIndex(int? i) {
    if (i == null || i >= queue.length) return;
    if (_tracking?.id != queue[i].id) _finish();
    index = i;
    final t = queue[i];
    if (_tracking == null) {
      _tracking = t;
      _heard = 0;
      RecentStore.add(t);
      PlayLog.add(t);
    }
    notifyListeners();
    if (sleepAfterSong) _sleepNow();
    DownloadService.i.markPlayed(t.id);
    LyricsService.prefetch(t);
    _cacheCurrent(t);
    _extend(force: false);
    WidgetService.update(t, player.playing);
    _saveResume();
  }

  void _fade() {
    if (_sleepHold) return;
    var v = 1.0;
    if (player.playing) {
      final cf = SettingsService.i.crossfade;
      final dur = player.duration;
      if (cf > 0 && dur != null) {
        final pos = player.position.inMilliseconds;
        final fade = cf * 1000;
        final left = dur.inMilliseconds - pos;
        final onlyAlbums = SettingsService.i.albumFadeOnly;
        final fadeOut = index < queue.length - 1 && !(onlyAlbums && _sameAlbum(index, index + 1));
        final fadeIn = index > 0 && !(onlyAlbums && _sameAlbum(index - 1, index));
        if (fadeOut && left < fade) v = (left / fade).clamp(0.0, 1.0);
        if (fadeIn && pos < fade) v = v < pos / fade ? v : (pos / fade).clamp(0.15, 1.0);
      }
      final at = sleepAt;
      if (at != null) {
        final left = at.difference(DateTime.now()).inMilliseconds;
        if (left < 8000) v = math.min(v, (left / 8000).clamp(0.0, 1.0));
      }
    }
    if ((v - _volume).abs() > 0.04 || (v == 1 && _volume != 1)) {
      _volume = v;
      player.setVolume(v);
    }
  }

  bool _sameAlbum(int a, int b) {
    if (a < 0 || b < 0 || a >= queue.length || b >= queue.length) return false;
    final x = queue[a].art;
    return x.isNotEmpty && x == queue[b].art;
  }

  void _checkSleep() {
    final at = sleepAt;
    if (at == null) return;
    final left = at.difference(DateTime.now());
    if (left <= Duration.zero) {
      _sleepNow();
    } else {
      sleepLeft.value = left;
    }
  }

  Future<void> _sleepNow() async {
    if (_sleepHold) return;
    _sleepHold = true;
    sleepAt = null;
    sleepAfterSong = false;
    sleepLeft.value = null;
    _posSub?.cancel();
    _posSub = null;
    notifyListeners();
    try {
      await player.pause();
      await player.setVolume(0);
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 300));
    try {
      if (player.playing) await player.pause();
    } catch (_) {}
  }

  void _onState(PlayerState s) {
    if (_sleepHold && s.playing) {
      _sleepHold = false;
      _volume = 1;
      player.setVolume(1);
    }
    notifyListeners();
    if (current != null) WidgetService.update(current!, s.playing);
    if (!s.playing) _saveResume();
    if (s.processingState == ProcessingState.completed) {
      _finish();
      _atEnd();
    }
  }

  Future<void> _onError(Object e, StackTrace st) async {
    if (_sleepHold) return;
    final i = player.currentIndex ?? index;
    final c = _concat;
    if (c != null && i >= 0 && i < queue.length) {
      final alt = await TrackFallback.find(queue[i]);
      if (alt != null) {
        try {
          queue[i] = alt;
          await c.removeAt(i);
          await c.insert(i, _source(alt));
          await player.seek(Duration.zero, index: i);
          player.play();
          notifyListeners();
          return;
        } catch (_) {}
      }
    }
    final next = i + 1;
    if (next < queue.length) {
      try {
        await player.seek(Duration.zero, index: next);
        player.play();
      } catch (_) {}
    }
  }

  void _finish() {
    final t = _tracking;
    if (t == null) return;
    final heard = _heard;
    _tracking = null;
    _heard = 0;
    final length = t.seconds > 0 ? t.seconds : 180;
    if (heard >= 10 && (heard >= 30 || heard >= length * 0.5)) {
      StatsStore.record(t, heard);
      TasteService.i.played(t);
    } else if (heard < 10) {
      TasteService.i.skipped(t);
    }
  }

  void _cacheCurrent(Track t) {
    if (SettingsService.i.offlineMode && ConnectivityService.i.online) DownloadService.i.cache(t);
  }

  Future<void> _atEnd() async {
    if (_sleepHold) return;
    if (!SettingsService.i.autoplay || queue.isEmpty || _concat == null) return;
    await _extend(force: true);
    final next = index + 1;
    if (next < queue.length) {
      try {
        await player.seek(Duration.zero, index: next);
        player.play();
      } catch (_) {}
    }
  }

  Future<void> applySettings() async {
    try {
      final level = SettingsService.i.loudness;
      await loudness.setEnabled(level > 0);
      await loudness.setTargetGain(const [0.0, 2.0, 4.0, 6.0][level]);
      await player.setSpeed(SettingsService.i.speed);
    } catch (_) {}
  }

  Future<void> applyEqualizer() async {
    try {
      final s = SettingsService.i;
      await equalizer.setEnabled(s.eqEnabled);
      final params = await equalizer.parameters;
      for (var n = 0; n < params.bands.length && n < s.eqGains.length; n++) {
        await params.bands[n].setGain(s.eqGains[n]);
      }
    } catch (_) {}
  }

  AudioSource _source(Track t) {
    final tag = MediaItem(
      id: t.id,
      title: t.title,
      artist: t.artist,
      album: 'Zunely',
      duration: t.seconds > 0 ? Duration(seconds: t.seconds) : null,
      artUri: t.art.isEmpty
          ? null
          : (DownloadService.i.artFor(t.art) != null ? Uri.file(DownloadService.i.artFor(t.art)!) : Uri.parse(t.art)),
    );
    final local = DownloadService.i.pathFor(t.id);
    if (local != null) return AudioSource.uri(Uri.file(local), tag: tag);
    if (t.id.startsWith('yt:')) return YtAudioSource(t.id.substring(3), tag: tag);
    return AudioSource.uri(Uri.parse(SaavnApi.withQuality(t.url)), tag: tag);
  }

  Future<void> play(List<Track> list, int start) async {
    if (Integrity.bad) return;
    if (_sleepHold) {
      _sleepHold = false;
      _volume = 1;
      player.setVolume(1);
    }
    if (sleepAfterSong) {
      sleepAfterSong = false;
      _posSub?.cancel();
      _posSub = null;
    }
    var tracks = [...list];
    var from = start.clamp(0, tracks.isEmpty ? 0 : tracks.length - 1);
    if (tracks.isNotEmpty && tracks[from].unavailable) {
      final next = tracks.indexWhere((t) => !t.unavailable, from);
      if (next < 0) {
        notice.value = '${tracks[from].title} is not available right now.';
        return;
      }
      from = next;
    }
    final wantedId = tracks.isEmpty ? null : tracks[from].id;
    tracks = [for (final t in tracks) if (!t.unavailable) t];
    from = tracks.indexWhere((t) => t.id == wantedId).clamp(0, tracks.isEmpty ? 0 : tracks.length - 1);
    if (!ConnectivityService.i.online) {
      final wanted = tracks.isEmpty ? null : tracks[from].id;
      tracks = [for (final t in tracks) if (DownloadService.i.isDownloaded(t.id)) t];
      if (tracks.isEmpty) {
        notice.value = 'You are offline. Only downloaded songs can play.';
        return;
      }
      final at = tracks.indexWhere((t) => t.id == wanted);
      from = at < 0 ? 0 : at;
    }
    if (tracks.isEmpty) return;
    _finish();
    queue = tracks;
    index = from;
    _extending = false;
    notifyListeners();
    try {
      _concat = ConcatenatingAudioSource(children: [for (final t in queue) _source(t)]);
      await player.setAudioSource(_concat!, initialIndex: from);
      player.play();
      applySettings();
      applyEqualizer();
    } catch (e) {
      debugPrint('play error: $e');
      _onError(e, StackTrace.current);
    }
  }

  Future<void> jumpTo(int i) async {
    await player.seek(Duration.zero, index: i);
    player.play();
  }

  Future<void> playNext(Track t) async {
    if (_concat == null || queue.isEmpty) {
      await play([t], 0);
      return;
    }
    final at = index + 1;
    queue.insert(at, t);
    await _concat!.insert(at, _source(t));
    notifyListeners();
  }

  Future<void> addToQueue(Track t) async {
    if (_concat == null || queue.isEmpty) {
      await play([t], 0);
      return;
    }
    queue.add(t);
    await _concat!.add(_source(t));
    notifyListeners();
  }

  void toggle() => player.playing ? player.pause() : player.play();

  Future<void> _extend({required bool force}) async {
    if (!SettingsService.i.autoplay || _extending || queue.isEmpty || _concat == null) return;
    if (!force && index < queue.length - 2) return;
    if (!ConnectivityService.i.online) return;
    _extending = true;
    try {
      final more = await MusicApi.related(queue[index.clamp(0, queue.length - 1)]);
      final have = queue.map((t) => t.id).toSet();
      final fresh = more.where((t) => !have.contains(t.id)).take(15).toList();
      if (fresh.isNotEmpty) {
        queue.addAll(fresh);
        await _concat!.addAll([for (final t in fresh) _source(t)]);
        notifyListeners();
      }
    } catch (_) {}
    _extending = false;
  }

  void setSleep(Duration? d, {bool afterSong = false}) {
    _posSub?.cancel();
    _posSub = null;
    sleepAfterSong = afterSong;
    sleepAt = d == null ? null : DateTime.now().add(d);
    sleepLeft.value = d;
    if (d == null && !afterSong) {
      _volume = 1;
      player.setVolume(1);
    }
    if (afterSong) {
      _posSub = player.positionStream.listen((p) {
        final total = player.duration;
        if (sleepAfterSong && total != null && total > Duration.zero && p >= total - const Duration(milliseconds: 450)) _sleepNow();
      });
    }
    notifyListeners();
  }

  Future<void> moveInQueue(int from, int to) async {
    if (_concat == null || from == to) return;
    var target = to;
    if (target > from) target -= 1;
    final t = queue.removeAt(from);
    queue.insert(target, t);
    await _concat!.move(from, target);
    notifyListeners();
  }

  Future<void> removeFromQueue(int i) async {
    if (_concat == null || queue.length <= 1 || i < 0 || i >= queue.length) return;
    queue.removeAt(i);
    await _concat!.removeAt(i);
    notifyListeners();
  }

  String get _resumeKey => Account.key('resume_v1');

  Future<void> _saveResume() async {
    if (queue.isEmpty) return;
    final from = (index - 5).clamp(0, queue.length - 1);
    final slice = queue.skip(from).take(60).toList();
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _resumeKey,
      jsonEncode({'q': [for (final t in slice) t.toMap()], 'i': index - from, 'p': player.position.inMilliseconds}),
    );
  }

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_resumeKey);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      var tracks = [for (final x in (m['q'] as List)) Track.fromMap(Map<String, dynamic>.from(x as Map))];
      var at = (m['i'] as int).clamp(0, tracks.isEmpty ? 0 : tracks.length - 1);
      var pos = m['p'] as int;
      if (!ConnectivityService.i.online) {
        final wanted = tracks.isEmpty ? null : tracks[at].id;
        tracks = [for (final t in tracks) if (DownloadService.i.isDownloaded(t.id)) t];
        final found = tracks.indexWhere((t) => t.id == wanted);
        at = found < 0 ? 0 : found;
        if (found < 0) pos = 0;
      }
      if (tracks.isEmpty) return;
      queue = tracks;
      index = at;
      notifyListeners();
      _concat = ConcatenatingAudioSource(children: [for (final t in queue) _source(t)]);
      await player.setAudioSource(_concat!, initialIndex: at, initialPosition: Duration(milliseconds: pos));
      applySettings();
    } catch (_) {
      queue = [];
      _concat = null;
      notifyListeners();
    }
  }

  Future<void> reset() async {
    _finish();
    queue = [];
    index = 0;
    _concat = null;
    notifyListeners();
    try {
      await player.stop();
    } catch (_) {}
    WidgetService.clear();
  }
}

class RecentStore {
  static String get _key => Account.key('recent_tracks');

  static Future<List<Track>> load() async {
    final p = await SharedPreferences.getInstance();
    return [
      for (final s in p.getStringList(_key) ?? [])
        Track.fromMap(jsonDecode(s) as Map<String, dynamic>)
    ];
  }

  static Future<void> add(Track t) async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(_key) ?? [];
    list.removeWhere((s) => (jsonDecode(s) as Map)['id'] == t.id);
    list.insert(0, jsonEncode(t.toMap()));
    await p.setStringList(_key, list.take(20).toList());
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}

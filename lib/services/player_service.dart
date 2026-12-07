import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import 'download_service.dart';
import 'music_api.dart';
import 'saavn_api.dart';
import 'settings_service.dart';
import 'stats_service.dart';
import 'youtube_service.dart';

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final i = PlayerService._();

  final equalizer = AndroidEqualizer();

  late final AudioPlayer player = AudioPlayer(
    audioPipeline: AudioPipeline(androidAudioEffects: [equalizer]),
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
  Timer? _sleepTimer;
  DateTime? sleepAt;
  bool sleepAfterSong = false;

  Track? get current => queue.isEmpty ? null : queue[index.clamp(0, queue.length - 1)];

  void init() {
    player.currentIndexStream.listen((i) {
      if (i != null && i < queue.length) {
        index = i;
        notifyListeners();
        RecentStore.add(queue[i]);
        StatsStore.record(queue[i]);
        if (sleepAfterSong) {
          sleepAfterSong = false;
          player.pause();
        }
        _maybeExtend();
      }
    });
    player.playerStateStream.listen((_) => notifyListeners());
    player.playbackEventStream.listen((_) {}, onError: (Object e, StackTrace st) {
      if (player.hasNext) player.seekToNext();
    });
    applySettings();
  }

  Future<void> applySettings() async {
    try {
      await player.setSkipSilenceEnabled(SettingsService.i.skipSilence);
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
      artUri: t.art.isEmpty ? null : Uri.parse(t.art),
    );
    final local = DownloadService.i.pathFor(t.id);
    if (local != null) return AudioSource.uri(Uri.file(local), tag: tag);
    if (t.id.startsWith('yt:')) return YtAudioSource(t.id.substring(3), tag: tag);
    return AudioSource.uri(Uri.parse(SaavnApi.withQuality(t.url)), tag: tag);
  }

  Future<void> play(List<Track> list, int start) async {
    queue = [...list];
    index = start;
    _extending = false;
    notifyListeners();
    try {
      _concat = ConcatenatingAudioSource(children: [for (final t in queue) _source(t)]);
      await player.setAudioSource(_concat!, initialIndex: start);
      player.play();
      applySettings();
      applyEqualizer();
    } catch (e) {
      debugPrint('play error: $e');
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

  Future<void> _maybeExtend() async {
    if (!SettingsService.i.autoplay || _extending || queue.isEmpty || _concat == null) return;
    if (index < queue.length - 2) return;
    _extending = true;
    try {
      final more = await MusicApi.related(queue.last);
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
    _sleepTimer?.cancel();
    sleepAt = null;
    sleepAfterSong = afterSong;
    if (d != null) {
      sleepAt = DateTime.now().add(d);
      _sleepTimer = Timer(d, () {
        player.pause();
        sleepAt = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }
}

class RecentStore {
  static const _key = 'recent_tracks';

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

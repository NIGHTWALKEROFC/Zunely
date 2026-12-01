import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';

class PlayerService extends ChangeNotifier {
  PlayerService._();
  static final i = PlayerService._();

  final player = AudioPlayer();
  List<Track> queue = [];
  int index = 0;

  Track? get current => queue.isEmpty ? null : queue[index.clamp(0, queue.length - 1)];

  void init() {
    player.currentIndexStream.listen((i) {
      if (i != null && i < queue.length) {
        index = i;
        notifyListeners();
        RecentStore.add(queue[i]);
      }
    });
    player.playerStateStream.listen((_) => notifyListeners());
    player.playbackEventStream.listen((_) {}, onError: (Object e, StackTrace st) {
      if (player.hasNext) player.seekToNext();
    });
  }

  Future<void> play(List<Track> list, int start) async {
    queue = list;
    index = start;
    notifyListeners();
    try {
      await player.setAudioSource(
        ConcatenatingAudioSource(children: [
          for (final t in list)
            AudioSource.uri(
              Uri.parse(t.url),
              tag: MediaItem(
                id: t.id,
                title: t.title,
                artist: t.artist,
                artUri: t.art.isEmpty ? null : Uri.parse(t.art),
              ),
            )
        ]),
        initialIndex: start,
      );
      player.play();
    } catch (e) {
      debugPrint('play error: $e');
    }
  }

  void toggle() => player.playing ? player.pause() : player.play();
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
}

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/track.dart';
import 'connectivity_service.dart';
import 'download_service.dart';
import 'settings_service.dart';
import 'user_service.dart';

class SmartDownloads {
  static Timer? _timer;
  static bool _started = false;

  static void start() {
    if (_started) return;
    _started = true;
    UserService.likedTracks.addListener(_soon);
    UserService.playlists.addListener(_soon);
    SettingsService.i.addListener(_soon);
    ConnectivityService.i.addListener(_connectivity);
  }

  static void _connectivity() {
    DownloadService.i.resume();
    _soon();
  }

  static void _soon() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), sync);
  }

  static Future<void> sync() async {
    final s = SettingsService.i;
    final wanted = <Track>[];
    if (s.keepLiked) wanted.addAll(UserService.likedTracks.value);
    if (s.keepPlaylists) {
      for (final p in UserService.playlists.value) {
        wanted.addAll(p.tracks);
      }
    }
    final ids = {for (final t in wanted) t.id};
    await DownloadService.i.release(ids);
    if (wanted.isNotEmpty && ConnectivityService.i.online) DownloadService.i.keep(wanted);
  }

  @visibleForTesting
  static void stop() => _timer?.cancel();
}

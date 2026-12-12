import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'chart_service.dart';
import 'cloud_backup.dart';
import 'download_service.dart';
import 'follow_service.dart';
import 'music_api.dart';
import 'player_service.dart';
import 'saavn_api.dart';
import 'smart_playlists.dart';
import 'smart_downloads.dart';
import 'taste_service.dart';

class LocalData {
  static Future<void> _migrate() async {
    final p = await SharedPreferences.getInstance();
    for (final k in ['recent_tracks', 'search_history', 'downloads']) {
      final scoped = Account.key(k);
      if (p.containsKey(k) && !p.containsKey(scoped)) {
        final v = p.get(k);
        if (v is List<String>) await p.setStringList(scoped, v);
        if (v is String) await p.setString(scoped, v);
      }
      await p.remove(k);
    }
    for (final k in ['taste_v1', 'listening_stats_v2']) {
      final scoped = Account.key(k);
      final v = p.getString(k);
      if (v != null && !p.containsKey(scoped)) await p.setString(scoped, v);
      await p.remove(k);
    }
  }

  static Future<void> activate(String uid) async {
    CloudBackup.disable();
    Account.set(uid);
    await _migrate();
    await Future.wait([
      TasteService.i.load(),
      FollowService.i.load(),
      SmartPlaylists.load(),
      DownloadService.i.load(),
    ]);
    SaavnApi.clearCache();
    MusicApi.clearCache();
    ChartService.clear();
    _background();
  }

  static Future<void> _background() async {
    try {
      PlayerService.i.restore();
      final restored = await CloudBackup.restore();
      if (restored) {
        await FollowService.i.load();
        await SmartPlaylists.load();
      }
    } catch (_) {}
    CloudBackup.enable();
    SmartDownloads.start();
    SmartDownloads.sync();
    Future.delayed(const Duration(seconds: 10), SmartPlaylists.refreshDue);
  }

  static Future<void> deactivate() async {
    CloudBackup.disable();
    await PlayerService.i.reset();
    Account.set(null);
  }

  static Future<void> deleteAccountData(String uid) async {
    CloudBackup.disable();
    await PlayerService.i.reset();
    await DownloadService.i.deleteAccountFiles(uid);
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith('$uid:')).toList()) {
      await p.remove(k);
    }
    Account.set(null);
  }
}

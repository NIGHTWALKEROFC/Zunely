import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'follow_service.dart';
import 'settings_service.dart';
import 'smart_playlists.dart';
import 'stats_service.dart';
import 'taste_service.dart';

class CloudBackup {
  static Timer? _timer;
  static bool _ready = false;
  static bool _busy = false;

  static DocumentReference<Map<String, dynamic>>? get _ref {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(u.uid).collection('data').doc('backup');
  }

  static String get _stamp => Account.key('backup_ts');

  static void enable() => _ready = true;

  static void disable() {
    _ready = false;
    _timer?.cancel();
  }

  static void markDirty() {
    if (!_ready) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 60), push);
  }

  static Future<void> push() async {
    final ref = _ref;
    if (ref == null || _busy) return;
    _busy = true;
    try {
      final searches = await SearchHistory.load();
      final blob = jsonEncode({
        'v': 1,
        't': TasteService.i.export(),
        'f': FollowService.i.export(),
        's': searches,
        'st': await StatsStore.export(),
        'c': SettingsService.i.export(),
        'sp': SmartPlaylists.export(),
      });
      final now = DateTime.now().millisecondsSinceEpoch;
      await ref.set({'blob': blob, 'ts': now});
      final p = await SharedPreferences.getInstance();
      await p.setInt(_stamp, now);
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  static Future<bool> restore() async {
    final ref = _ref;
    if (ref == null) return false;
    try {
      final snap = await ref.get();
      final data = snap.data();
      if (data == null) return false;
      final cloudTs = (data['ts'] ?? 0) as int;
      final p = await SharedPreferences.getInstance();
      final localTs = p.getInt(_stamp) ?? 0;
      if (cloudTs <= localTs) return false;
      final m = jsonDecode('${data['blob']}') as Map<String, dynamic>;
      if (m['t'] is Map) await TasteService.i.restoreFrom(Map<String, dynamic>.from(m['t'] as Map));
      if (m['f'] is List) await FollowService.i.restoreFrom(m['f'] as List);
      if (m['s'] is List) await SearchHistory.replace([for (final s in m['s'] as List) '$s']);
      if (m['st'] is Map) await StatsStore.restoreFrom(Map<String, dynamic>.from(m['st'] as Map));
      if (m['sp'] is List) await SmartPlaylists.restoreFrom(m['sp'] as List);
      if (m['c'] is Map) await SettingsService.i.apply(Map<String, dynamic>.from(m['c'] as Map));
      await p.setInt(_stamp, cloudTs);
      await TasteService.i.load();
      return true;
    } catch (_) {
      return false;
    }
  }
}

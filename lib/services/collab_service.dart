import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config.dart';
import '../models/collab.dart';
import '../models/track.dart';
import 'account.dart';
import 'user_service.dart';

enum InviteKind { once, day, week, forever }

class InviteInfo {
  final String token;
  final InviteKind kind;
  final DateTime expiresAt;
  const InviteInfo(this.token, this.kind, this.expiresAt);

  bool get expired => expiresAt.isBefore(DateTime.now());
}

class CollabService extends ChangeNotifier {
  CollabService._();
  static final i = CollabService._();

  static const maxTracks = 300;
  static const maxMembers = 20;
  static const _chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  final Map<String, Collab> items = {};
  final List<String> _ids = [];
  DateTime _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> _ref(String id) => _db.doc('collabs/$id');

  String get _idsKey => Account.key('collab_ids');
  String _cacheKey(String id) => Account.key('collab_$id');

  List<Collab> get list => _ids.map((id) => items[id]).whereType<Collab>().toList();

  bool has(String id) => _ids.contains(id);

  String get myUid => UserService.user.uid;

  static String link(String id, String token) => '${Config.websiteHome}open.html?c=$id&t=$token';

  static ({String id, String token})? parse(String input) {
    final text = input.trim();
    final uri = Uri.tryParse(text);
    if (uri != null) {
      if (uri.scheme == 'zunely' && uri.host == 'c' && uri.pathSegments.length >= 2) {
        return (id: uri.pathSegments[0], token: uri.pathSegments[1]);
      }
      final c = uri.queryParameters['c'];
      final t = uri.queryParameters['t'];
      if (c != null && t != null && c.isNotEmpty && t.isNotEmpty) return (id: c, token: t);
    }
    final m = RegExp(r'^([A-Za-z0-9]{20})\.([A-Za-z0-9]{20})$').firstMatch(text);
    return m == null ? null : (id: m.group(1)!, token: m.group(2)!);
  }

  Future<void> load() async {
    items.clear();
    _ids.clear();
    final p = await SharedPreferences.getInstance();
    _ids.addAll(p.getStringList(_idsKey) ?? const []);
    for (final id in _ids) {
      final raw = p.getString(_cacheKey(id));
      if (raw == null) continue;
      try {
        items[id] = Collab.fromMap(id, Map<String, dynamic>.from(jsonDecode(raw) as Map));
      } catch (_) {}
    }
    _lastRefresh = DateTime.fromMillisecondsSinceEpoch(0);
    notifyListeners();
  }

  void clear() {
    items.clear();
    _ids.clear();
    notifyListeners();
  }

  Future<void> mergeIds(List<dynamic>? remote) async {
    if (remote == null || remote.isEmpty) return;
    var changed = false;
    for (final r in remote) {
      final id = '$r';
      if (id.isNotEmpty && !_ids.contains(id)) {
        _ids.add(id);
        changed = true;
      }
    }
    if (changed) {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_idsKey, _ids);
      notifyListeners();
    }
  }

  Future<void> _saveIds() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_idsKey, _ids);
    try {
      await UserService.doc.update({'collabIds': _ids});
    } catch (_) {}
  }

  Future<void> _store(Collab c) async {
    items[c.id] = c;
    final p = await SharedPreferences.getInstance();
    await p.setString(_cacheKey(c.id), jsonEncode(c.toCache()));
    notifyListeners();
  }

  Future<void> _forget(String id) async {
    _ids.remove(id);
    items.remove(id);
    final p = await SharedPreferences.getInstance();
    await p.remove(_cacheKey(id));
    await _saveIds();
    notifyListeners();
  }

  Future<Collab?> fetch(String id) async {
    try {
      final d = await _ref(id).get();
      final m = d.data();
      if (m == null) {
        await _forget(id);
        return null;
      }
      final c = Collab.fromMap(id, m);
      if (!c.members.containsKey(myUid)) {
        await _forget(id);
        return null;
      }
      await _store(c);
      return c;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') await _forget(id);
      return items[id];
    } catch (_) {
      return items[id];
    }
  }

  Future<void> refresh({bool force = false}) async {
    if (_ids.isEmpty) return;
    if (!force && DateTime.now().difference(_lastRefresh) < const Duration(minutes: 10)) return;
    _lastRefresh = DateTime.now();
    await Future.wait([for (final id in _ids.toList()) fetch(id)]);
  }

  Future<String> _myName() async {
    try {
      final n = '${(await UserService.doc.get()).data()?['name'] ?? ''}'.trim();
      if (n.isNotEmpty) return n.length > 30 ? n.substring(0, 30) : n;
    } catch (_) {}
    final d = UserService.user.displayName ?? 'Listener';
    return d.length > 30 ? d.substring(0, 30) : d;
  }

  Future<String> create(String name, List<Track> tracks) async {
    final me = await _myName();
    final ref = await _db.collection('collabs').add({
      'ownerUid': myUid,
      'name': name.length > 60 ? name.substring(0, 60) : name,
      'members': {myUid: me},
      'tracks': [for (final t in tracks.take(maxTracks)) t.toMap()],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _ids.add(ref.id);
    await _saveIds();
    await fetch(ref.id);
    return ref.id;
  }

  Future<Collab?> _edit(String id, List<Track> Function(List<Track>) change, {String? name}) async {
    await _db.runTransaction((tx) async {
      final snap = await tx.get(_ref(id));
      final data = snap.data();
      if (data == null) throw StateError('gone');
      final current = [for (final t in (data['tracks'] ?? []) as List) Track.fromMap(Map<String, dynamic>.from(t as Map))];
      final next = change(current).take(maxTracks).toList();
      tx.update(_ref(id), {
        'tracks': [for (final t in next) t.toMap()],
        if (name != null) 'name': name,
        if (data.containsKey('joinToken')) 'joinToken': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return fetch(id);
  }

  Future<int> addTracks(String id, List<Track> tracks) async {
    var added = 0;
    await _edit(id, (cur) {
      final have = cur.map((t) => t.id).toSet();
      final next = [...cur];
      for (final t in tracks) {
        if (have.add(t.id)) {
          next.add(t);
          added++;
        }
      }
      return next;
    });
    return added;
  }

  Future<void> removeTrack(String id, String trackId) => _edit(id, (cur) => [for (final t in cur) if (t.id != trackId) t]);

  Future<void> insertTrack(String id, int index, Track t) => _edit(id, (cur) {
        if (cur.any((x) => x.id == t.id)) return cur;
        final next = [...cur];
        next.insert(index.clamp(0, next.length), t);
        return next;
      });

  Future<void> rename(String id, String name) => _edit(id, (cur) => cur, name: name.length > 60 ? name.substring(0, 60) : name);

  Future<void> removeMember(String id, String uid) async {
    await _ref(id).update({'members.$uid': FieldValue.delete()});
    await fetch(id);
  }

  Future<void> leave(String id) async {
    try {
      await _ref(id).update({'members.$myUid': FieldValue.delete()});
    } catch (_) {}
    await _forget(id);
  }

  Future<void> delete(String id) async {
    final invite = await currentInvite(id);
    try {
      if (invite != null) await _ref(id).collection('invites').doc(invite.token).delete();
      await _ref(id).collection('private').doc('invite').delete();
    } catch (_) {}
    await _ref(id).delete();
    await _forget(id);
  }

  Future<InviteInfo?> currentInvite(String id) async {
    try {
      final d = await _ref(id).collection('private').doc('invite').get();
      final m = d.data();
      if (m == null) return null;
      final kind = InviteKind.values.firstWhere((k) => k.name == '${m['kind']}', orElse: () => InviteKind.week);
      return InviteInfo('${m['tokenId']}', kind, (m['expiresAt'] as Timestamp).toDate());
    } catch (_) {
      return null;
    }
  }

  Future<InviteInfo> createInvite(String id, InviteKind kind) async {
    final rnd = Random.secure();
    final token = String.fromCharCodes([for (var n = 0; n < 20; n++) _chars.codeUnitAt(rnd.nextInt(_chars.length))]);
    final now = DateTime.now();
    final expires = switch (kind) {
      InviteKind.once => now.add(const Duration(days: 7)),
      InviteKind.day => now.add(const Duration(hours: 24)),
      InviteKind.week => now.add(const Duration(days: 7)),
      InviteKind.forever => DateTime.utc(2100),
    };
    final old = await currentInvite(id);
    final batch = _db.batch();
    if (old != null) batch.delete(_ref(id).collection('invites').doc(old.token));
    batch.set(_ref(id).collection('invites').doc(token), {
      'mode': kind == InviteKind.once ? 'once' : 'multi',
      'expiresAt': Timestamp.fromDate(expires),
      'used': false,
    });
    batch.set(_ref(id).collection('private').doc('invite'), {
      'tokenId': token,
      'kind': kind.name,
      'expiresAt': Timestamp.fromDate(expires),
    });
    await batch.commit();
    return InviteInfo(token, kind, expires);
  }

  Future<void> revokeInvite(String id) async {
    final old = await currentInvite(id);
    final batch = _db.batch();
    if (old != null) batch.delete(_ref(id).collection('invites').doc(old.token));
    batch.delete(_ref(id).collection('private').doc('invite'));
    await batch.commit();
  }

  Future<String> join(String id, String token) async {
    if (_ids.contains(id)) return 'already';
    try {
      final t = _ref(id).collection('invites').doc(token);
      final snap = await t.get();
      final m = snap.data();
      if (m == null) return 'invalid';
      if ((m['expiresAt'] as Timestamp).toDate().isBefore(DateTime.now())) return 'expired';
      final once = m['mode'] == 'once';
      if (once && m['used'] == true) return 'used';
      final name = await _myName();
      final batch = _db.batch();
      batch.update(_ref(id), {'members.$myUid': name, 'joinToken': token});
      if (once) batch.update(t, {'used': true});
      await batch.commit();
      try {
        await _ref(id).update({'joinToken': FieldValue.delete()});
      } catch (_) {}
      _ids.add(id);
      await _saveIds();
      await fetch(id);
      return 'ok';
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied' ? 'full' : 'error';
    } catch (_) {
      return 'error';
    }
  }
}

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../core/config.dart';
import '../models/playlist.dart';
import 'collab_service.dart';
import 'playlist_tools.dart';
import '../models/track.dart';
import 'local_data.dart';
import 'cloud_backup.dart';
import 'taste_service.dart';

class AuthService {
  static final _google = GoogleSignIn(serverClientId: Config.googleWebClientId);

  static Future<AuthCredential?> _credential() async {
    final acc = await _google.signIn();
    if (acc == null) return null;
    final a = await acc.authentication;
    return GoogleAuthProvider.credential(idToken: a.idToken, accessToken: a.accessToken);
  }

  static Future<void> signInWithGoogle() async {
    final c = await _credential();
    if (c == null) return;
    await FirebaseAuth.instance.signInWithCredential(c);
  }

  static Future<void> signOut() async {
    await CloudBackup.push();
    UserService.reset();
    await LocalData.deactivate();
    await _google.signOut();
    await FirebaseAuth.instance.signOut();
  }

  static Future<bool> deleteAccount() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return false;
    final c = await _credential();
    if (c == null) return false;
    await u.reauthenticateWithCredential(c);
    final uid = u.uid;
    CloudBackup.disable();
    for (final col in ['likes', 'playlists', 'data']) {
      final snap = await UserService.doc.collection(col).get();
      for (final d in snap.docs) {
        await d.reference.delete();
      }
    }
    final shared = await FirebaseFirestore.instance.collection('shared').where('ownerUid', isEqualTo: uid).get();
    for (final d in shared.docs) {
      await d.reference.delete();
    }
    await UserService.doc.delete();
    UserService.reset();
    await u.delete();
    await _google.signOut();
    await LocalData.deleteAccountData(uid);
    return true;
  }
}

class UserService {
  static final _db = FirebaseFirestore.instance;
  static User get user => FirebaseAuth.instance.currentUser!;
  static DocumentReference<Map<String, dynamic>> get doc => _db.collection('users').doc(user.uid);
  static CollectionReference<Map<String, dynamic>> get _playlists => doc.collection('playlists');

  static final likedIds = ValueNotifier<Set<String>>({});
  static final likedTracks = ValueNotifier<List<Track>>([]);
  static final playlists = ValueNotifier<List<Playlist>>([]);
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _likesSub;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _listsSub;

  static void reset() {
    _likesSub?.cancel();
    _listsSub?.cancel();
    _likesSub = null;
    _listsSub = null;
    likedIds.value = {};
    likedTracks.value = [];
    playlists.value = [];
    CollabService.i.clear();
  }

  static Future<void> ensure() async {
    DocumentSnapshot<Map<String, dynamic>>? cached;
    try {
      cached = await doc.get(const GetOptions(source: Source.cache));
    } catch (_) {}
    if (cached == null || !cached.exists) {
      try {
        final s = await doc.get().timeout(const Duration(seconds: 8));
        if (!s.exists) await _create();
      } catch (_) {
        _create();
      }
    }
    _listen();
    CollabService.i.load();
    _verify();
  }

  static Future<void> _create() => doc.set({
        'name': user.displayName ?? '',
        'email': user.email ?? '',
        'photo': user.photoURL ?? '',
        'genres': <String>[],
        'languages': <String>[],
        'artists': <String>[],
        'onboarded': false,
        'createdAt': FieldValue.serverTimestamp(),
        'lastActive': FieldValue.serverTimestamp(),
      });

  static Future<void> _verify() async {
    try {
      final s = await doc.get().timeout(const Duration(seconds: 10));
      if (!s.exists) await _create();
      await CollabService.i.mergeIds(s.data()?['collabIds'] as List?);
      await touch(force: true);
    } catch (_) {}
  }

  static void _listen() {
    reset();
    _likesSub = doc.collection('likes').orderBy('likedAt', descending: true).snapshots().listen((snap) {
      final list = <Track>[];
      for (final d in snap.docs) {
        try {
          list.add(Track.fromMap(d.data()));
        } catch (_) {}
      }
      likedTracks.value = list;
      likedIds.value = {for (final t in list) t.id};
    });
    _listsSub = _playlists.orderBy('createdAt', descending: true).snapshots().listen((snap) {
      final out = <Playlist>[];
      for (final d in snap.docs) {
        try {
          out.add(Playlist.fromDoc(d.id, d.data()));
        } catch (_) {}
      }
      playlists.value = out;
    });
  }

  static DateTime _lastTouch = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> touch({bool force = false}) async {
    final now = DateTime.now();
    if (!force && now.difference(_lastTouch) < const Duration(minutes: 10)) return;
    _lastTouch = now;
    try {
      final p = await PackageInfo.fromPlatform();
      await doc.update({
        'lastActive': FieldValue.serverTimestamp(),
        'appVersion': p.version,
      });
    } catch (_) {}
  }

  static Future<void> toggleLike(Track t) async {
    final ref = doc.collection('likes').doc(t.id.replaceAll(':', '_'));
    if (likedIds.value.contains(t.id)) {
      await ref.delete();
    } else {
      await ref.set({...t.toMap(), 'likedAt': FieldValue.serverTimestamp()});
      TasteService.i.liked(t);
    }
  }

  static Future<String> createPlaylist(String name, {Track? first}) async {
    final ref = await _playlists.add({
      'name': name,
      'tracks': first == null ? <Map<String, dynamic>>[] : [first.toMap()],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  static Future<String> createPlaylistWith(String name, List<Track> tracks) async {
    final ref = await _playlists.add({
      'name': name,
      'tracks': [for (final t in tracks.take(500)) t.toMap()],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  static Future<void> replacePlaylistTracks(String id, List<Track> tracks) =>
      _playlists.doc(id).update({
        'tracks': [for (final t in tracks.take(500)) t.toMap()],
        'updatedAt': FieldValue.serverTimestamp(),
      });

  static Future<void> renamePlaylist(String id, String name) =>
      _playlists.doc(id).update({'name': name, 'updatedAt': FieldValue.serverTimestamp()});

  static Future<void> setPinned(String id, bool pinned) =>
      _playlists.doc(id).update({'pinned': pinned, 'updatedAt': FieldValue.serverTimestamp()});

  static Future<void> setFolder(String id, String folder) =>
      _playlists.doc(id).update({'folder': folder.trim(), 'updatedAt': FieldValue.serverTimestamp()});

  static Future<int> removeDuplicates(String id) async {
    final p = playlists.value.where((p) => p.id == id).firstOrNull;
    if (p == null) return 0;
    final drop = PlaylistTools.duplicateIndexes(p.tracks).toSet();
    if (drop.isEmpty) return 0;
    await _playlists.doc(id).update({
      'tracks': [for (var i = 0; i < p.tracks.length; i++) if (!drop.contains(i)) p.tracks[i].toMap()],
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return drop.length;
  }

  static Future<void> removeIndexes(String id, Set<int> drop) async {
    final p = playlists.value.where((p) => p.id == id).firstOrNull;
    if (p == null || drop.isEmpty) return;
    await _playlists.doc(id).update({
      'tracks': [for (var i = 0; i < p.tracks.length; i++) if (!drop.contains(i)) p.tracks[i].toMap()],
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> restorePlaylist(Playlist p) => _playlists.add({
        'name': p.name,
        'tracks': [for (final t in p.tracks.take(500)) t.toMap()],
        if (p.pinned) 'pinned': true,
        if (p.folder.isNotEmpty) 'folder': p.folder,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  static Future<void> deletePlaylist(String id) => _playlists.doc(id).delete();

  static Future<void> addToPlaylist(String id, Track t) => _playlists.doc(id).update({
        'tracks': FieldValue.arrayUnion([t.toMap()]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  static Future<int> addTracksToPlaylist(String id, List<Track> tracks) async {
    final p = playlists.value.where((p) => p.id == id).firstOrNull;
    if (p == null) return 0;
    final have = p.tracks.map((t) => t.id).toSet();
    final fresh = [for (final t in tracks) if (have.add(t.id)) t];
    if (fresh.isEmpty) return 0;
    final all = [...p.tracks, ...fresh].take(500).toList();
    await _playlists.doc(id).update({
      'tracks': [for (final t in all) t.toMap()],
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return fresh.length;
  }

  static Future<void> reorderPlaylist(String id, int oldIndex, int newIndex) async {
    final p = playlists.value.where((p) => p.id == id).firstOrNull;
    if (p == null) return;
    final list = [...p.tracks];
    if (newIndex > oldIndex) newIndex -= 1;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    await _playlists.doc(id).update({
      'tracks': [for (final t in list) t.toMap()],
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> removeFromPlaylist(String id, String trackId) async {
    final p = playlists.value.where((p) => p.id == id).firstOrNull;
    if (p == null) return;
    await _playlists.doc(id).update({
      'tracks': [for (final t in p.tracks) if (t.id != trackId) t.toMap()],
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

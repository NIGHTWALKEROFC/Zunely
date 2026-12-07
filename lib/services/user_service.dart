import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../core/config.dart';
import '../models/playlist.dart';
import '../models/track.dart';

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
    await _google.signOut();
    await FirebaseAuth.instance.signOut();
  }

  static Future<bool> deleteAccount() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return false;
    final c = await _credential();
    if (c == null) return false;
    await u.reauthenticateWithCredential(c);
    for (final col in ['likes', 'playlists']) {
      final snap = await UserService.doc.collection(col).get();
      for (final d in snap.docs) {
        await d.reference.delete();
      }
    }
    await UserService.doc.delete();
    await u.delete();
    await _google.signOut();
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

  static Future<void> ensure() async {
    final s = await doc.get();
    if (!s.exists) {
      await doc.set({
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
    }
    await touch();
    doc.collection('likes').orderBy('likedAt', descending: true).snapshots().listen((snap) {
      final list = [for (final d in snap.docs) Track.fromMap(d.data())];
      likedTracks.value = list;
      likedIds.value = {for (final t in list) t.id};
    });
    _playlists.orderBy('createdAt', descending: true).snapshots().listen((snap) {
      playlists.value = [for (final d in snap.docs) Playlist.fromDoc(d.id, d.data())];
    });
  }

  static Future<void> touch() async {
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

  static Future<void> renamePlaylist(String id, String name) =>
      _playlists.doc(id).update({'name': name, 'updatedAt': FieldValue.serverTimestamp()});

  static Future<void> deletePlaylist(String id) => _playlists.doc(id).delete();

  static Future<void> addToPlaylist(String id, Track t) => _playlists.doc(id).update({
        'tracks': FieldValue.arrayUnion([t.toMap()]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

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

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/config.dart';
import '../models/playlist.dart';
import '../models/track.dart';
import '../screens/collection_screen.dart';
import 'share_service.dart';
import '../widgets/toast.dart';

class SharedPlaylists {
  static CollectionReference<Map<String, dynamic>> get _col => FirebaseFirestore.instance.collection('shared');

  static Future<String?> publish(Playlist p) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || p.tracks.isEmpty) return null;
    final ref = await _col.add({
      'ownerUid': uid,
      'name': p.name,
      'tracks': [for (final t in p.tracks.take(100)) t.toMap()],
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  static String? parse(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri != null) {
      if (uri.scheme == 'zunely' && uri.host == 'p' && uri.pathSegments.isNotEmpty) return uri.pathSegments.first;
      final q = uri.queryParameters['p'];
      if (q != null && q.isNotEmpty) return q;
    }
    return RegExp(r'^[A-Za-z0-9]{18,24}$').hasMatch(text) ? text : null;
  }

  static Future<({String name, List<Track> tracks})?> fetch(String id) async {
    try {
      final d = await _col.doc(id).get();
      final m = d.data();
      if (m == null) return null;
      final tracks = [for (final t in (m['tracks'] as List? ?? [])) Track.fromMap(Map<String, dynamic>.from(t as Map))];
      return (name: '${m['name'] ?? 'Shared playlist'}', tracks: tracks);
    } catch (_) {
      return null;
    }
  }

  static Future<void> open(BuildContext context, String id) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final data = await fetch(id);
    if (data == null || data.tracks.isEmpty) {
      messenger.toast(const SnackBar(content: Text('This playlist link is not valid anymore.')));
      return;
    }
    nav.push(MaterialPageRoute(
      builder: (_) => CollectionScreen(title: data.name, subtitle: 'Shared playlist', tracks: data.tracks),
    ));
  }

  static Future<void> share(BuildContext context, Playlist p) async {
    final messenger = ScaffoldMessenger.of(context);
    if (p.tracks.isEmpty) {
      messenger.toast(const SnackBar(content: Text('Add some songs first.')));
      return;
    }
    messenger.toast(const SnackBar(content: Text('Creating link...')));
    String? id;
    try {
      id = await publish(p);
    } catch (_) {}
    if (id == null) {
      messenger.toast(const SnackBar(content: Text('Could not share this playlist. Try again.')));
      return;
    }
    await ShareService.shareText(
        'Listen to my playlist "${p.name}" on Zunely\n${Config.websiteHome}open.html?p=$id\nOr paste this code in Zunely: $id');
  }
}

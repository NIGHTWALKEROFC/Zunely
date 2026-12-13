import 'package:cloud_firestore/cloud_firestore.dart';
import 'track.dart';

class Playlist {
  final String id;
  final String name;
  final List<Track> tracks;
  final bool pinned;
  final String folder;
  final int updatedMs;

  const Playlist({required this.id, required this.name, required this.tracks, this.pinned = false, this.folder = '', this.updatedMs = 0});

  factory Playlist.fromDoc(String id, Map<String, dynamic> m) => Playlist(
        id: id,
        name: '${m['name'] ?? 'Playlist'}',
        pinned: m['pinned'] == true,
        folder: '${m['folder'] ?? ''}',
        updatedMs: (m['updatedAt'] is Timestamp) ? (m['updatedAt'] as Timestamp).millisecondsSinceEpoch : 0,
        tracks: [
          for (final t in (m['tracks'] ?? []) as List)
            Track.fromMap(Map<String, dynamic>.from(t as Map))
        ],
      );
}

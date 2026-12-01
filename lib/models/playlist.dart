import 'track.dart';

class Playlist {
  final String id;
  final String name;
  final List<Track> tracks;

  const Playlist({required this.id, required this.name, required this.tracks});

  factory Playlist.fromDoc(String id, Map<String, dynamic> m) => Playlist(
        id: id,
        name: '${m['name'] ?? 'Playlist'}',
        tracks: [
          for (final t in (m['tracks'] ?? []) as List)
            Track.fromMap(Map<String, dynamic>.from(t as Map))
        ],
      );
}

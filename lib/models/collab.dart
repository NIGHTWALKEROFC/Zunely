import 'package:cloud_firestore/cloud_firestore.dart';
import 'track.dart';

class Collab {
  final String id;
  final String name;
  final String ownerUid;
  final Map<String, String> members;
  final List<Track> tracks;
  final int updatedMs;

  const Collab({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.members,
    required this.tracks,
    this.updatedMs = 0,
  });

  bool isOwner(String uid) => ownerUid == uid;

  String get ownerName => members[ownerUid] ?? 'Owner';

  factory Collab.fromMap(String id, Map<String, dynamic> m) {
    final updated = m['updatedAt'];
    return Collab(
      id: id,
      name: '${m['name'] ?? 'Playlist'}',
      ownerUid: '${m['ownerUid'] ?? ''}',
      members: {for (final e in Map<String, dynamic>.from((m['members'] ?? {}) as Map).entries) e.key: '${e.value}'},
      tracks: [for (final t in (m['tracks'] ?? []) as List) Track.fromMap(Map<String, dynamic>.from(t as Map))],
      updatedMs: updated is Timestamp ? updated.millisecondsSinceEpoch : ((updated ?? m['updatedMs'] ?? 0) as num).toInt(),
    );
  }

  Map<String, dynamic> toCache() => {
        'name': name,
        'ownerUid': ownerUid,
        'members': members,
        'tracks': [for (final t in tracks) t.toMap()],
        'updatedMs': updatedMs,
      };
}

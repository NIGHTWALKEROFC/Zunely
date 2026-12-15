class Track {
  final String id;
  final String title;
  final String artist;
  final String art;
  final String url;
  final String source;
  final int seconds;
  final String dl;
  final bool unavailable;

  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.art,
    required this.url,
    required this.source,
    required this.seconds,
    this.dl = '',
    this.unavailable = false,
  });

  Track copyWith({String? title, String? artist, String? art}) => Track(
        id: id,
        title: title ?? this.title,
        artist: artist ?? this.artist,
        art: art ?? this.art,
        url: url,
        source: source,
        seconds: seconds,
        dl: dl,
        unavailable: unavailable,
      );

  Track withArt(String url) => Track(
        id: id,
        title: title,
        artist: artist,
        art: url,
        url: this.url,
        source: source,
        seconds: seconds,
        dl: dl,
        unavailable: unavailable,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'art': art,
        'url': url,
        'source': source,
        'seconds': seconds,
        'dl': dl,
        if (unavailable) 'na': true,
      };

  factory Track.fromMap(Map<String, dynamic> m) => Track(
        id: '${m['id']}',
        title: '${m['title'] ?? ''}',
        artist: '${m['artist'] ?? ''}',
        art: '${m['art'] ?? ''}',
        url: '${m['url'] ?? ''}',
        source: '${m['source'] ?? ''}',
        seconds: ((m['seconds'] ?? 0) as num).toInt(),
        dl: '${m['dl'] ?? ''}',
        unavailable: m['na'] == true,
      );
}

class ArtistPick {
  final String name;
  final String picture;
  final String id;
  const ArtistPick(this.name, this.picture, {this.id = ''});
}

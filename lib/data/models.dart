class Tokens {
  const Tokens({required this.access, required this.refresh});

  factory Tokens.fromJson(Map<String, dynamic> json) => Tokens(
    access: json['access'] as String,
    refresh: json['refresh'] as String,
  );

  final String access;
  final String refresh;

  Map<String, String> toJson() => {'access': access, 'refresh': refresh};
}

class Profile {
  const Profile({
    required this.email,
    required this.username,
    this.displayName,
    this.avatar,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    email: json['email'] as String,
    username: json['username'] as String,
    displayName: json['display_name'] as String?,
    avatar: httpsUri(json['avatar_url']),
  );

  final String email;
  final String username;
  final String? displayName;
  final Uri? avatar;
}

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.stream,
    this.cover,
    this.isFavorite,
  });

  factory Track.fromJson(Map<String, dynamic> json) => Track(
    id: json['id'] as String,
    title: json['title'] as String,
    artist: json['artist'] as String? ?? '',
    album: json['album'] as String? ?? '',
    duration: Duration(seconds: json['duration'] as int? ?? 0),
    stream: httpsUri(json['stream_url']),
    cover: httpsUri(json['cover_url']),
    isFavorite: json['is_favorite'] as bool?,
  );

  final String id;
  final String title;
  final String artist;
  final String album;
  final Duration duration;
  final Uri? stream;
  final Uri? cover;
  final bool? isFavorite;
}

class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.description,
    required this.count,
    this.tracks = const [],
  });

  factory Playlist.fromJson(Map<String, dynamic> json) {
    final tracks = (json['tracks'] as List? ?? []).cast<Map<String, dynamic>>()
      ..sort(
        (a, b) =>
            (a['position'] as int? ?? 0).compareTo(b['position'] as int? ?? 0),
      );
    return Playlist(
      id: json['id'] as int,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      count: json['track_count'] as int? ?? tracks.length,
      tracks: tracks.map(Track.fromJson).toList(growable: false),
    );
  }

  final int id;
  final String name;
  final String description;
  final int count;
  final List<Track> tracks;
}

class Page<T> {
  const Page(this.items, {required this.hasNext});

  factory Page.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) decode,
  ) => Page(
    (json['results'] as List).cast<Map<String, dynamic>>().map(decode).toList(),
    hasNext: json['next'] != null,
  );

  final List<T> items;
  final bool hasNext;
}

Uri? httpsUri(Object? value) {
  final uri = value is String ? Uri.tryParse(value) : null;
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
      ? uri
      : null;
}

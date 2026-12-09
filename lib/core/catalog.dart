class Catalog {
  static const genreGroups = <String, List<String>>{
    'Popular': ['Pop', 'Hip-Hop', 'Rock', 'Electronic', 'R&B', 'Indie', 'Dance', 'Acoustic'],
    'Feelings': ['Romantic', 'Party', 'Sad', 'Chill', 'Workout', 'Focus', 'Sleep'],
    'Roots': ['Bollywood', 'Film hits', 'Retro', 'Devotional', 'Sufi', 'Ghazal', 'Classical', 'Folk'],
    'World': ['K-Pop', 'Latin', 'Country', 'Jazz', 'Blues', 'Metal', 'Reggae', 'Lo-Fi', 'Instrumental'],
  };

  static List<String> get genres => [for (final g in genreGroups.values) ...g];

  static const moods = [
    'Chill', 'Workout', 'Focus', 'Party', 'Sleep', 'Romantic', 'Sad', 'Happy',
    'Road trip', 'Morning', 'Rainy day', 'Throwback',
  ];

  static const languages = [
    'English', 'Hindi', 'Malayalam', 'Tamil', 'Telugu', 'Kannada', 'Punjabi', 'Bengali',
    'Marathi', 'Gujarati', 'Bhojpuri', 'Urdu', 'Haryanvi', 'Rajasthani', 'Odia', 'Assamese',
    'Arabic', 'Spanish', 'French', 'Portuguese', 'Korean', 'Japanese',
  ];

  static const _queries = {
    'Hip-Hop': 'hip hop',
    'R&B': 'rnb',
    'Electronic': 'edm',
    'Film hits': 'film',
    'Retro': 'old classics',
    'Lo-Fi': 'lofi',
    'K-Pop': 'kpop',
    'Rainy day': 'rain',
    'Road trip': 'travel',
    'Throwback': 'retro',
    'Romantic': 'romantic',
    'Instrumental': 'instrumental',
  };

  static String query(String name) => _queries[name] ?? name.toLowerCase();
}

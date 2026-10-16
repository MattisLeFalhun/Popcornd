/// Static TMDb configuration: base URLs and API key retrieval.
///
/// The API key is never hard-coded — it's passed in at build/run time with
/// `--dart-define=TMDB_API_KEY=...` (see README.md) and read here via
/// `String.fromEnvironment`.
abstract final class TmdbConfig {
  static const String apiBaseUrl = 'https://api.themoviedb.org/3';

  /// Base URL for poster/backdrop images. `w342` is a good size for grid
  /// thumbnails; TMDb also supports other widths (w92, w185, w500, original...)
  /// if a screen ever needs a different resolution.
  static const String imageBaseUrl = 'https://image.tmdb.org/t/p/w342';

  static const String apiKey = String.fromEnvironment('TMDB_API_KEY');

  static bool get hasApiKey => apiKey.isNotEmpty;

  /// Builds a full poster URL from a TMDb `poster_path`, or null if there's
  /// no poster for this title.
  static String? posterUrl(String? posterPath) {
    if (posterPath == null || posterPath.isEmpty) return null;
    return '$imageBaseUrl$posterPath';
  }
}

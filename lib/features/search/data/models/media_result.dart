/// What kind of media a [MediaResult] represents. TMDb's `/search/multi`
/// endpoint also returns `person` results (actors/crew) — those are filtered
/// out before they ever become a [MediaResult]; see `search_repository.dart`.
enum MediaType { movie, tvShow }

/// A single movie or TV show, as returned by TMDb search.
///
/// This intentionally unifies TMDb's separate movie/TV shapes (movies use
/// `title`/`release_date`, TV shows use `name`/`first_air_date`) into one
/// model so the search screen doesn't need to care which it's rendering.
///
/// JSON parsing is hand-written rather than code-generated — see the "Notes
/// on how this base was built" section in CLAUDE.md for why.
class MediaResult {
  const MediaResult({
    required this.id,
    required this.mediaType,
    required this.title,
    required this.overview,
    required this.posterPath,
    required this.year,
    required this.voteAverage,
  });

  final int id;
  final MediaType mediaType;
  final String title;
  final String overview;
  final String? posterPath;

  /// Release year (movies) or first-air year (TV shows), or null if TMDb
  /// didn't provide a date for this title.
  final int? year;
  final double voteAverage;

  /// Builds a [MediaResult] from a raw TMDb `/search/multi` result item.
  ///
  /// Returns null for result types this app doesn't track (e.g. `person`),
  /// so callers can filter with `.whereType<MediaResult>()` after mapping —
  /// see [fromMultiSearchJsonList].
  static MediaResult? fromMultiSearchJson(Map<String, dynamic> json) {
    final rawMediaType = json['media_type'] as String?;
    final MediaType? mediaType = switch (rawMediaType) {
      'movie' => MediaType.movie,
      'tv' => MediaType.tvShow,
      _ => null, // 'person', or anything unrecognized
    };
    if (mediaType == null) return null;

    final isMovie = mediaType == MediaType.movie;
    final title = (isMovie ? json['title'] : json['name']) as String?;
    if (title == null || title.isEmpty) return null;

    final dateString =
        (isMovie ? json['release_date'] : json['first_air_date']) as String?;
    final year = (dateString != null && dateString.length >= 4)
        ? int.tryParse(dateString.substring(0, 4))
        : null;

    return MediaResult(
      id: json['id'] as int,
      mediaType: mediaType,
      title: title,
      overview: (json['overview'] as String?) ?? '',
      posterPath: json['poster_path'] as String?,
      year: year,
      voteAverage: ((json['vote_average'] as num?) ?? 0).toDouble(),
    );
  }

  /// Maps a raw `results` list from TMDb into [MediaResult]s, dropping any
  /// entries that aren't a movie or TV show (e.g. `person`).
  static List<MediaResult> fromMultiSearchJsonList(List<dynamic> results) {
    return results
        .cast<Map<String, dynamic>>()
        .map(MediaResult.fromMultiSearchJson)
        .whereType<MediaResult>()
        .toList(growable: false);
  }
}

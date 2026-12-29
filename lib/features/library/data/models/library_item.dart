import '../../../search/data/models/media_result.dart';

/// A movie or TV show saved to the user's local library.
///
/// This mirrors [MediaResult] but is persisted locally in SQLite.
class LibraryItem {
  const LibraryItem({
    required this.id,
    required this.tmdbId,
    required this.mediaType,
    required this.title,
    required this.overview,
    required this.posterPath,
    required this.year,
    required this.voteAverage,
    required this.addedAt,
    this.status,
    this.totalEpisodes,
    this.airedEpisodes,
    this.runtime,
    this.watchedAt,
  });

  /// Local database ID (auto-incremented).
  final int? id;

  /// TMDb's ID for this movie/show.
  final int tmdbId;

  final MediaType mediaType;
  final String title;
  final String overview;
  final String? posterPath;
  final int? year;
  final double voteAverage;

  /// When the user added this to their library.
  final DateTime addedAt;

  /// TMDb status for TV shows: "Ended", "Returning Series", "Canceled", etc.
  final String? status;

  /// Total number of episodes for TV shows.
  final int? totalEpisodes;

  /// Number of episodes aired so far for TV shows (null = not known yet).
  final int? airedEpisodes;

  /// Runtime in minutes (for movies).
  final int? runtime;

  /// When the user marked this movie as watched (null = not watched yet).
  final DateTime? watchedAt;

  /// Whether the show has finished airing (Ended or Canceled).
  bool get isEnded => status == 'Ended' || status == 'Canceled';

  /// Whether this movie has been watched.
  bool get isWatched => watchedAt != null;

  /// Create a [LibraryItem] from a [MediaResult] (when adding to library).
  factory LibraryItem.fromMediaResult(
    MediaResult result, {
    String? status,
    int? totalEpisodes,
    int? runtime,
  }) {
    return LibraryItem(
      id: null,
      tmdbId: result.id,
      mediaType: result.mediaType,
      title: result.title,
      overview: result.overview,
      posterPath: result.posterPath,
      year: result.year,
      voteAverage: result.voteAverage,
      addedAt: DateTime.now(),
      status: status,
      totalEpisodes: totalEpisodes,
      runtime: runtime,
      watchedAt: null,
    );
  }

  /// Create a [LibraryItem] from a database row.
  factory LibraryItem.fromMap(Map<String, dynamic> map) {
    final watchedAtStr = map['watched_at'] as String?;
    return LibraryItem(
      id: map['id'] as int?,
      tmdbId: map['tmdb_id'] as int,
      mediaType: map['media_type'] == 'movie' ? MediaType.movie : MediaType.tvShow,
      title: map['title'] as String,
      overview: (map['overview'] as String?) ?? '',
      posterPath: map['poster_path'] as String?,
      year: map['year'] as int?,
      voteAverage: (map['vote_average'] as num?)?.toDouble() ?? 0.0,
      addedAt: DateTime.parse(map['added_at'] as String),
      status: map['status'] as String?,
      totalEpisodes: map['total_episodes'] as int?,
      airedEpisodes: map['aired_episodes'] as int?,
      runtime: map['runtime'] as int?,
      watchedAt: watchedAtStr != null ? DateTime.parse(watchedAtStr) : null,
    );
  }

  /// Convert to a map for database insertion.
  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'tmdb_id': tmdbId,
      'media_type': mediaType == MediaType.movie ? 'movie' : 'tv',
      'title': title,
      'overview': overview,
      'poster_path': posterPath,
      'year': year,
      'vote_average': voteAverage,
      'added_at': addedAt.toIso8601String(),
      'status': status,
      'total_episodes': totalEpisodes,
      'aired_episodes': airedEpisodes,
      'runtime': runtime,
      'watched_at': watchedAt?.toIso8601String(),
    };
  }

  /// Convert to a [MediaResult] (for displaying in UI with existing widgets).
  MediaResult toMediaResult() {
    return MediaResult(
      id: tmdbId,
      mediaType: mediaType,
      title: title,
      overview: overview,
      posterPath: posterPath,
      year: year,
      voteAverage: voteAverage,
    );
  }
}

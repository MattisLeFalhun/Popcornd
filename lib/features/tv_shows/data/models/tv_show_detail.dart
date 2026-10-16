/// Detailed information about a TV show including seasons.
class TvShowDetail {
  const TvShowDetail({
    required this.id,
    required this.name,
    required this.overview,
    required this.posterPath,
    required this.seasons,
    required this.numberOfSeasons,
    required this.numberOfEpisodes,
    required this.status,
  });

  final int id;
  final String name;
  final String overview;
  final String? posterPath;
  final List<Season> seasons;
  final int numberOfSeasons;
  final int numberOfEpisodes;

  /// TMDb status: "Ended", "Returning Series", "Canceled", "In Production", etc.
  final String status;

  /// Whether the show has finished airing (Ended or Canceled).
  bool get isEnded => status == 'Ended' || status == 'Canceled';

  factory TvShowDetail.fromJson(Map<String, dynamic> json) {
    final seasonsList = (json['seasons'] as List<dynamic>?)
            ?.map((s) => Season.fromJson(s as Map<String, dynamic>))
            .where((s) => s.seasonNumber > 0) // Exclude "Specials" (season 0)
            .toList() ??
        [];

    return TvShowDetail(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      overview: json['overview'] as String? ?? '',
      posterPath: json['poster_path'] as String?,
      seasons: seasonsList,
      numberOfSeasons: json['number_of_seasons'] as int? ?? 0,
      numberOfEpisodes: json['number_of_episodes'] as int? ?? 0,
      status: json['status'] as String? ?? '',
    );
  }
}

/// A season of a TV show.
class Season {
  const Season({
    required this.id,
    required this.seasonNumber,
    required this.name,
    required this.overview,
    required this.episodeCount,
    required this.posterPath,
    this.episodes = const [],
  });

  final int id;
  final int seasonNumber;
  final String name;
  final String overview;
  final int episodeCount;
  final String? posterPath;
  final List<Episode> episodes;

  factory Season.fromJson(Map<String, dynamic> json) {
    final episodesList = (json['episodes'] as List<dynamic>?)
            ?.map((e) => Episode.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    return Season(
      id: json['id'] as int,
      seasonNumber: json['season_number'] as int,
      name: json['name'] as String? ?? 'Season ${json['season_number']}',
      overview: json['overview'] as String? ?? '',
      episodeCount: json['episode_count'] as int? ?? 0,
      posterPath: json['poster_path'] as String?,
      episodes: episodesList,
    );
  }

  /// Creates a copy with the given episodes.
  Season copyWithEpisodes(List<Episode> episodes) {
    return Season(
      id: id,
      seasonNumber: seasonNumber,
      name: name,
      overview: overview,
      episodeCount: episodeCount,
      posterPath: posterPath,
      episodes: episodes,
    );
  }
}

/// An episode of a TV show.
class Episode {
  const Episode({
    required this.id,
    required this.episodeNumber,
    required this.seasonNumber,
    required this.name,
    required this.overview,
    required this.stillPath,
    required this.airDate,
    required this.runtime,
  });

  final int id;
  final int episodeNumber;
  final int seasonNumber;
  final String name;
  final String overview;
  final String? stillPath;
  final String? airDate;
  final int? runtime;

  factory Episode.fromJson(Map<String, dynamic> json) {
    return Episode(
      id: json['id'] as int,
      episodeNumber: json['episode_number'] as int,
      seasonNumber: json['season_number'] as int,
      name: json['name'] as String? ?? 'Episode ${json['episode_number']}',
      overview: json['overview'] as String? ?? '',
      stillPath: json['still_path'] as String?,
      airDate: json['air_date'] as String?,
      runtime: json['runtime'] as int?,
    );
  }
}

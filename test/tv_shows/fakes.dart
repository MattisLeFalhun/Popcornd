import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/features/library/data/library_repository.dart';
import 'package:popcornd/features/library/data/models/library_item.dart';
import 'package:popcornd/features/library/presentation/library_providers.dart';
import 'package:popcornd/features/search/data/models/media_result.dart';
import 'package:popcornd/features/tv_shows/data/airing.dart';
import 'package:popcornd/features/tv_shows/data/episode_watch_repository.dart';
import 'package:popcornd/features/tv_shows/data/models/tv_show_detail.dart';
import 'package:popcornd/features/tv_shows/data/tv_show_repository.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_providers.dart';

LibraryItem libraryShow(
  int id, {
  String status = 'Returning Series',
  int? total,
  int? aired,
}) =>
    LibraryItem(
      id: id,
      tmdbId: id,
      mediaType: MediaType.tvShow,
      title: 'Show $id',
      overview: '',
      posterPath: null,
      year: 2020,
      voteAverage: 7,
      addedAt: DateTime(2026),
      status: status,
      totalEpisodes: total,
      airedEpisodes: aired,
    );

/// A one-season show of [total] episodes, the first [aired] of which have aired.
TvShowDetail showDetail(
  int id, {
  required int aired,
  int total = 10,
  String status = 'Returning Series',
}) =>
    TvShowDetail(
      id: id,
      name: 'Show $id',
      overview: '',
      posterPath: null,
      seasons: [season(total)],
      numberOfSeasons: 1,
      numberOfEpisodes: total,
      status: status,
      lastEpisodeToAir: aired == 0
          ? null
          : EpisodeToAir(
              seasonNumber: 1,
              episodeNumber: aired,
              airDate: '2026-01-01',
            ),
    );

Season season(int count, {List<Episode> episodes = const []}) => Season(
      id: 1,
      seasonNumber: 1,
      name: 'Season 1',
      overview: '',
      episodeCount: count,
      posterPath: null,
      episodes: episodes,
    );

Episode episode(int number, String airDate) => Episode(
      id: number,
      episodeNumber: number,
      seasonNumber: 1,
      name: 'Episode $number',
      overview: '',
      stillPath: null,
      airDate: airDate,
      runtime: null,
    );

class FakeLibraryRepository extends Fake implements LibraryRepository {
  FakeLibraryRepository(List<LibraryItem> items)
      : items = {for (final item in items) item.tmdbId: item};

  final Map<int, LibraryItem> items;

  /// Number of [updateTvShowInfo] calls.
  int updates = 0;

  @override
  Future<List<LibraryItem>> getTvShows() async => items.values.toList();

  @override
  Future<bool> isInLibrary(int tmdbId, MediaType mediaType) async =>
      items.containsKey(tmdbId);

  @override
  Future<bool> addToLibrary(
    MediaResult media, {
    String? status,
    int? totalEpisodes,
    int? runtime,
  }) async {
    items[media.id] = LibraryItem.fromMediaResult(media);
    return true;
  }

  @override
  Future<void> updateTvShowInfo(
    int tmdbId,
    String status,
    int totalEpisodes, {
    AiringInfo? airing,
  }) async {
    updates++;
    final old = items[tmdbId];
    if (old == null) return;
    items[tmdbId] = libraryShow(
      tmdbId,
      status: status,
      total: totalEpisodes,
      aired: airing?.airedEpisodes ?? old.airedEpisodes,
    );
  }
}

class FakeTvShowRepository extends Fake implements TvShowRepository {
  final details = <int, TvShowDetail>{};
  final seasons = <int, Season>{};

  /// Takes precedence over [seasons], for shows with several of them.
  final numberedSeasons = <(int, int), Season>{};

  /// Ids of the shows whose details were requested, in order.
  final requested = <int>[];
  final failing = <int>{};
  bool failSeasons = false;
  int seasonRequests = 0;

  /// When set, detail requests wait for it.
  Future<void>? gate;

  /// When set, season requests wait for it.
  Future<void>? seasonGate;

  @override
  Future<TvShowDetail> getTvShowDetail(int tvShowId) async {
    requested.add(tvShowId);
    await gate;
    if (failing.contains(tvShowId)) throw Exception('offline');
    return details[tvShowId]!;
  }

  @override
  Future<Season> getSeasonDetail(int tvShowId, int seasonNumber) async {
    seasonRequests++;
    await seasonGate;
    if (failSeasons) throw Exception('offline');
    return numberedSeasons[(tvShowId, seasonNumber)] ?? seasons[tvShowId]!;
  }
}

class FakeEpisodeWatchRepository extends Fake
    implements EpisodeWatchRepository {
  /// By show id.
  final counts = <int, WatchedCounts>{};

  @override
  Future<Map<int, WatchedCounts>> getAllWatchedCounts() async => Map.of(counts);

  /// Watched (season, episode) pairs, of a single show.
  final watched = <(int, int)>{};

  /// Every episode written, in order, so that rewrites show up.
  final written = <(int, int)>[];

  /// The runtime last written for each episode.
  final runtimes = <(int, int), int?>{};

  @override
  Future<Set<(int, int)>> getWatchedEpisodes(int showTmdbId) async =>
      Set.of(watched);

  @override
  Future<void> markAsWatched(int showTmdbId, int seasonNumber, int episodeNumber,
      {int? runtime}) async {
    watched.add((seasonNumber, episodeNumber));
    written.add((seasonNumber, episodeNumber));
    runtimes[(seasonNumber, episodeNumber)] = runtime;
  }

  @override
  Future<void> markAsUnwatched(
      int showTmdbId, int seasonNumber, int episodeNumber) async {
    watched.remove((seasonNumber, episodeNumber));
  }

  @override
  Future<void> markSeasonAsWatched(
    int showTmdbId,
    int seasonNumber,
    List<int> episodeNumbers, {
    Map<int, int?>? runtimes,
  }) async {
    for (final number in episodeNumbers) {
      await markAsWatched(showTmdbId, seasonNumber, number,
          runtime: runtimes?[number]);
    }
  }

  @override
  Future<void> markSeasonAsUnwatched(int showTmdbId, int seasonNumber) async {
    watched.removeWhere((w) => w.$1 == seasonNumber);
  }
}

List<Override> fakeOverrides({
  required FakeLibraryRepository library,
  required FakeTvShowRepository tmdb,
  FakeEpisodeWatchRepository? episodes,
  DateTime Function()? clock,
}) =>
    [
      libraryRepositoryProvider.overrideWithValue(library),
      tvShowRepositoryProvider.overrideWithValue(tmdb),
      episodeWatchRepositoryProvider
          .overrideWithValue(episodes ?? FakeEpisodeWatchRepository()),
      clockProvider
          .overrideWithValue(clock ?? () => DateTime(2026, 12, 29, 12)),
    ];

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

  @override
  Future<List<LibraryItem>> getTvShows() async => items.values.toList();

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

  /// Ids of the shows whose details were requested, in order.
  final requested = <int>[];
  final failing = <int>{};
  bool failSeasons = false;
  int seasonRequests = 0;

  /// When set, detail requests wait for it.
  Future<void>? gate;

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
    if (failSeasons) throw Exception('offline');
    return seasons[tvShowId]!;
  }
}

class FakeEpisodeWatchRepository extends Fake
    implements EpisodeWatchRepository {
  final counts = <int, int>{};

  @override
  Future<Map<int, int>> getAllWatchedAiredCounts() async => Map.of(counts);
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

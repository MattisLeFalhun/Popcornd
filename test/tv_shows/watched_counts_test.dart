import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:popcornd/core/database/app_database.dart';
import 'package:popcornd/features/library/data/library_repository.dart';
import 'package:popcornd/features/search/data/models/media_result.dart';
import 'package:popcornd/features/tv_shows/data/airing.dart';
import 'package:popcornd/features/tv_shows/data/episode_watch_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _showId = 2;

const _media = MediaResult(
  id: _showId,
  mediaType: MediaType.tvShow,
  title: 'Some Show',
  overview: '',
  posterPath: null,
  year: 2020,
  voteAverage: 7.5,
);

AiringInfo _airedUpTo(int season, int episode, {required int count}) =>
    AiringInfo(
      airedEpisodes: count,
      airedInLastSeason: episode,
      lastSeason: season,
      lastEpisode: episode,
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late AppDatabase database;
  late LibraryRepository library;
  late EpisodeWatchRepository episodes;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('popcornd_counts_test');
    database = AppDatabase.forPath(join(dir.path, 'popcornd_library.db'));
    library = LibraryRepository(database);
    episodes = EpisodeWatchRepository(database);
    await library.addToLibrary(_media);
  });

  tearDown(() async {
    await (await database.database).close();
    dir.deleteSync(recursive: true);
  });

  Future<Map<String, Object?>> storedShow() async =>
      (await (await database.database).query('library')).single;

  Future<void> watch(List<(int, int)> watched) async {
    for (final (season, episode) in watched) {
      await episodes.markAsWatched(_showId, season, episode);
    }
  }

  test('update stores airing', () async {
    await library.updateTvShowInfo(_showId, 'Returning Series', 20,
        airing: _airedUpTo(2, 5, count: 15));

    final row = await storedShow();
    expect(row['aired_episodes'], 15);
    expect(row['last_aired_season'], 2);
    expect(row['last_aired_episode'], 5);
    final item = await library.getItem(_showId, MediaType.tvShow);
    expect(item!.airedEpisodes, 15);
    expect(item.toMap()['aired_episodes'], 15);
  });

  test('update without airing keeps stored airing', () async {
    await library.updateTvShowInfo(_showId, 'Returning Series', 20,
        airing: _airedUpTo(2, 5, count: 15));

    await library.updateTvShowInfo(_showId, 'Ended', 22);

    final row = await storedShow();
    expect(row['status'], 'Ended');
    expect(row['total_episodes'], 22);
    expect(row['aired_episodes'], 15);
    expect(row['last_aired_season'], 2);
    expect(row['last_aired_episode'], 5);
  });

  test('counts only aired episodes', () async {
    await library.updateTvShowInfo(_showId, 'Returning Series', 20,
        airing: _airedUpTo(2, 5, count: 15));
    await watch([(1, 1), (2, 5), (2, 6), (3, 1)]);

    expect(await episodes.getAllWatchedCounts(),
        {_showId: (aired: 2, all: 4)});
  });

  test('does not count specials once airing is known', () async {
    await library.updateTvShowInfo(_showId, 'Returning Series', 20,
        airing: _airedUpTo(2, 5, count: 15));
    await watch([(0, 1), (1, 1)]);

    expect(await episodes.getAllWatchedCounts(),
        {_showId: (aired: 1, all: 1)});
  });

  test('counts everything when position is null', () async {
    await watch([(1, 1), (2, 5), (2, 6)]);

    expect(await episodes.getAllWatchedCounts(),
        {_showId: (aired: 3, all: 3)});
  });

  test('counts everything for a show missing from the library', () async {
    await episodes.markAsWatched(99, 1, 1);

    expect(await episodes.getAllWatchedCounts(), {99: (aired: 1, all: 1)});
  });

  test('ignores the position of a movie sharing the show id', () async {
    await library.addToLibrary(const MediaResult(
      id: _showId,
      mediaType: MediaType.movie,
      title: 'Some Movie',
      overview: '',
      posterPath: null,
      year: 2021,
      voteAverage: 6,
    ));
    await watch([(1, 1), (1, 2)]);

    expect(await episodes.getAllWatchedCounts(),
        {_showId: (aired: 2, all: 2)});
  });

  test('counts nothing as aired when nothing has aired', () async {
    await library.updateTvShowInfo(_showId, 'Planned', 10,
        airing: _airedUpTo(0, 0, count: 0));
    await watch([(1, 1), (1, 2)]);

    expect(await episodes.getAllWatchedCounts(),
        {_showId: (aired: 0, all: 2)});
  });
}

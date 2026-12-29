import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:popcornd/core/database/app_database.dart';
import 'package:popcornd/features/library/data/library_repository.dart';
import 'package:popcornd/features/library/data/models/library_item.dart';
import 'package:popcornd/features/search/data/models/media_result.dart';
import 'package:popcornd/features/tv_shows/data/airing.dart';
import 'package:popcornd/features/tv_shows/data/episode_watch_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

MediaResult _media(int id, MediaType type) => MediaResult(
      id: id,
      mediaType: type,
      title: 'Title $id',
      overview: '',
      posterPath: null,
      year: 2020,
      voteAverage: 7.5,
    );

List<int> _ids(List<LibraryItem> items) => [for (final i in items) i.tmdbId];

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late AppDatabase database;
  late LibraryRepository library;
  late EpisodeWatchRepository episodes;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('popcornd_order_test');
    database = AppDatabase.forPath(join(dir.path, 'popcornd_library.db'));
    library = LibraryRepository(database);
    episodes = EpisodeWatchRepository(database);
  });

  tearDown(() async {
    await (await database.database).close();
    dir.deleteSync(recursive: true);
  });

  /// Adds items 1 then 2, so that 2 comes first.
  Future<void> addTwo(MediaType type) async {
    await library.addToLibrary(_media(1, type));
    await library.addToLibrary(_media(2, type));
  }

  Future<List<int>> shows() async => _ids(await library.getTvShows());
  Future<List<int>> movies() async => _ids(await library.getMovies());

  Future<void> setModified(int id) async {
    await (await database.database).update(
      'library',
      {'modified_at': '2100-01-01T00:00:00.000'},
      where: 'tmdb_id = ?',
      whereArgs: [id],
    );
  }

  test('items never modified are sorted by add date', () async {
    await addTwo(MediaType.tvShow);

    expect(await shows(), [2, 1]);
  });

  test('modified shows come before older ones', () async {
    await addTwo(MediaType.tvShow);
    await setModified(1);

    expect(await shows(), [1, 2]);
    expect(_ids(await library.getAll()), [1, 2]);
    expect((await library.exportLibrary()).map((r) => r['tmdb_id']), [1, 2]);
  });

  test('modified movies come before older ones', () async {
    await addTwo(MediaType.movie);
    await setModified(1);

    expect(await movies(), [1, 2]);
  });

  test('marking a movie moves it first', () async {
    await addTwo(MediaType.movie);
    await library.markMovieAsWatched(1);

    expect(await movies(), [1, 2]);
  });

  test('unmarking a movie moves it first', () async {
    await addTwo(MediaType.movie);
    await library.markMovieAsWatched(1);
    await library.markMovieAsWatched(2);
    await library.markMovieAsUnwatched(1);

    expect(await movies(), [1, 2]);
  });

  test('marking an episode moves the show first', () async {
    await addTwo(MediaType.tvShow);
    await episodes.markAsWatched(1, 1, 1);

    expect(await shows(), [1, 2]);
  });

  test('unmarking an episode moves the show first', () async {
    await addTwo(MediaType.tvShow);
    await episodes.markAsWatched(1, 1, 1);
    await episodes.markAsWatched(2, 1, 1);
    await episodes.markAsUnwatched(1, 1, 1);

    expect(await shows(), [1, 2]);
  });

  test('marking a season moves the show first', () async {
    await addTwo(MediaType.tvShow);
    await episodes.markSeasonAsWatched(1, 1, [1, 2]);

    expect(await shows(), [1, 2]);
    expect(await episodes.getWatchedEpisodes(1), {(1, 1), (1, 2)});
  });

  test('unmarking a season moves the show first', () async {
    await addTwo(MediaType.tvShow);
    await episodes.markSeasonAsWatched(1, 1, [1, 2]);
    await episodes.markSeasonAsWatched(2, 1, [1, 2]);
    await episodes.markSeasonAsUnwatched(1, 1);

    expect(await shows(), [1, 2]);
    expect(await episodes.getWatchedEpisodes(1), isEmpty);
  });

  test('an action that changes nothing does not move the item', () async {
    await addTwo(MediaType.movie);
    await addTwo(MediaType.tvShow);

    await library.markMovieAsUnwatched(1);
    await episodes.markAsUnwatched(1, 1, 1);
    await episodes.markSeasonAsUnwatched(1, 1);
    await episodes.markSeasonAsWatched(1, 1, []);

    expect(await movies(), [2, 1]);
    expect(await shows(), [2, 1]);
  });

  test('a TMDb refresh does not move the item', () async {
    await addTwo(MediaType.movie);
    await addTwo(MediaType.tvShow);

    await library.updateMovieRuntime(1, 120);
    await library.updateTvShowInfo(1, 'Ended', 10,
        airing: const AiringInfo(
          airedEpisodes: 10,
          airedInLastSeason: 10,
          lastSeason: 1,
          lastEpisode: 10,
        ));

    expect(await movies(), [2, 1]);
    expect(await shows(), [2, 1]);
  });

  test('an episode does not move the movie sharing its id', () async {
    await addTwo(MediaType.movie);
    await library.addToLibrary(_media(1, MediaType.tvShow));

    await episodes.markAsWatched(1, 1, 1);

    expect(await movies(), [2, 1]);
  });

  test('an episode of a show missing from the library is saved', () async {
    await episodes.markAsWatched(99, 1, 1);

    expect(await episodes.isWatched(99, 1, 1), isTrue);
  });
}

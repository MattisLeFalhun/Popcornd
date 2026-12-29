import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:popcornd/core/database/app_database.dart';
import 'package:popcornd/features/library/data/library_repository.dart';
import 'package:popcornd/features/library/data/models/library_item.dart';
import 'package:popcornd/features/search/data/models/media_result.dart';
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

  setUp(() {
    dir = Directory.systemTemp.createTempSync('popcornd_order_test');
    database = AppDatabase.forPath(join(dir.path, 'popcornd_library.db'));
    library = LibraryRepository(database);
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
}

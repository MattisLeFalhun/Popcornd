import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:popcornd/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _airingColumns = [
  'aired_episodes',
  'last_aired_season',
  'last_aired_episode',
];

// Old schemas are written out by hand so that upgrades start from what is
// really on users' devices, not from what today's code would create.

Future<void> _createV1(Database db, int version) async {
  await db.execute('''
    CREATE TABLE library (
      id INTEGER PRIMARY KEY,
      tmdb_id INTEGER NOT NULL,
      media_type TEXT NOT NULL,
      title TEXT NOT NULL,
      overview TEXT,
      poster_path TEXT,
      year INTEGER,
      vote_average REAL,
      added_at TEXT NOT NULL,
      UNIQUE(tmdb_id, media_type)
    )
  ''');
}

Future<void> _createV2(Database db, int version) async {
  await _createV1(db, version);
  await db.execute('''
    CREATE TABLE watched_episodes (
      id INTEGER PRIMARY KEY,
      show_tmdb_id INTEGER NOT NULL,
      season_number INTEGER NOT NULL,
      episode_number INTEGER NOT NULL,
      watched_at TEXT NOT NULL,
      UNIQUE(show_tmdb_id, season_number, episode_number)
    )
  ''');
}

Future<void> _createV5(Database db, int version) async {
  await db.execute('''
    CREATE TABLE library (
      id INTEGER PRIMARY KEY,
      tmdb_id INTEGER NOT NULL,
      media_type TEXT NOT NULL,
      title TEXT NOT NULL,
      overview TEXT,
      poster_path TEXT,
      year INTEGER,
      vote_average REAL,
      added_at TEXT NOT NULL,
      status TEXT,
      total_episodes INTEGER,
      runtime INTEGER,
      watched_at TEXT,
      UNIQUE(tmdb_id, media_type)
    )
  ''');
  await db.execute('''
    CREATE TABLE watched_episodes (
      id INTEGER PRIMARY KEY,
      show_tmdb_id INTEGER NOT NULL,
      season_number INTEGER NOT NULL,
      episode_number INTEGER NOT NULL,
      watched_at TEXT NOT NULL,
      runtime INTEGER,
      UNIQUE(show_tmdb_id, season_number, episode_number)
    )
  ''');
}

const _show = <String, Object?>{
  'id': 1,
  'tmdb_id': 42,
  'media_type': 'tv',
  'title': 'Some Show',
  'overview': 'About things.',
  'poster_path': '/p.jpg',
  'year': 2020,
  'vote_average': 7.5,
  'added_at': '2026-01-02T03:04:05.000',
};

Map<String, Object?> _episode(int id, int number) => {
      'id': id,
      'show_tmdb_id': 42,
      'season_number': 1,
      'episode_number': number,
      'watched_at': '2026-02-0${number}T20:00:00.000',
      'runtime': 45,
    };

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late String path;
  Database? opened;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('popcornd_db_test');
    path = join(dir.path, 'popcornd_library.db');
    opened = null;
  });

  tearDown(() async {
    await opened?.close();
    dir.deleteSync(recursive: true);
  });

  Future<Database> open() async => opened = await AppDatabase.forPath(path).database;

  Future<void> createOld(
    int version,
    OnDatabaseCreateFn create,
    Future<void> Function(Database db) seed,
  ) async {
    final db = await openDatabase(path, version: version, onCreate: create);
    await seed(db);
    await db.close();
  }

  Future<List<String>> libraryColumns(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(library)');
    return columns.map((c) => c['name'] as String).toList();
  }

  test('v5 to v7 keeps every row', () async {
    final show = {
      ..._show,
      'status': 'Returning Series',
      'total_episodes': 20,
      'runtime': null,
      'watched_at': null,
    };
    final episodes = [_episode(1, 1), _episode(2, 2)];
    await createOld(5, _createV5, (db) async {
      await db.insert('library', show);
      for (final episode in episodes) {
        await db.insert('watched_episodes', episode);
      }
    });

    final db = await open();

    expect(await db.getVersion(), 7);
    expect(await db.query('library'), [
      {
        ...show,
        for (final column in _airingColumns) column: null,
        'modified_at': '2026-02-02T20:00:00.000',
      },
    ]);
    expect(await db.query('watched_episodes', orderBy: 'id'), episodes);
  });

  test('upgrade works if a column already exists', () async {
    await createOld(5, _createV5, (db) async {
      await db.execute(
        'ALTER TABLE library ADD COLUMN aired_episodes INTEGER',
      );
      await db.insert('library', {..._show, 'aired_episodes': 8});
    });

    final db = await open();

    expect(await libraryColumns(db), containsAll(_airingColumns));
    expect((await db.query('library')).single['aired_episodes'], 8);
  });

  test('v1 to v7 upgrades', () async {
    await createOld(1, _createV1, (db) async {
      await db.insert('library', _show);
    });

    final db = await open();

    expect(await db.getVersion(), 7);
    final row = (await db.query('library')).single;
    // Exact columns: those of v1, then every one added since, empty
    // except for the modification date.
    expect(row, {
      ..._show,
      for (final column in [
        'status',
        'total_episodes',
        'runtime',
        'watched_at',
        ..._airingColumns,
      ])
        column: null,
      'modified_at': _show['added_at'],
    });
    expect(await db.query('watched_episodes'), isEmpty);
  });

  test('v2 to v7 keeps watched episodes, with an unknown runtime', () async {
    final episodes = [
      for (final number in [1, 2]) _episode(number, number)..remove('runtime'),
    ];
    await createOld(2, _createV2, (db) async {
      await db.insert('library', _show);
      for (final episode in episodes) {
        await db.insert('watched_episodes', episode);
      }
    });

    final db = await open();

    expect(await db.getVersion(), 7);
    expect((await db.query('library')).single['title'], 'Some Show');
    expect(await db.query('watched_episodes', orderBy: 'id'), [
      for (final episode in episodes) {...episode, 'runtime': null},
    ]);
  });

  test('v7 fills modified_at from the latest known date', () async {
    final unwatched = {
      ..._show,
      'id': 2,
      'media_type': 'movie',
      'added_at': '2026-01-05T00:00:00.000',
    };
    await createOld(5, _createV5, (db) async {
      await db.insert('library', _show);
      await db.insert('watched_episodes', _episode(1, 1));
      await db.insert('watched_episodes', _episode(2, 2));
      // Shares the show's TMDb id, but not its episodes.
      await db.insert('library', unwatched);
      await db.insert('library', {
        ...unwatched,
        'id': 3,
        'tmdb_id': 43,
        'watched_at': '2026-03-01T00:00:00.000',
      });
    });

    final db = await open();

    final rows = await db.query('library', orderBy: 'id');
    expect(rows.map((r) => r['modified_at']), [
      '2026-02-02T20:00:00.000',
      '2026-01-05T00:00:00.000',
      '2026-03-01T00:00:00.000',
    ]);
  });

  test('v7 keeps an existing modified_at', () async {
    const modifiedAt = '2026-05-01T00:00:00.000';
    await createOld(5, _createV5, (db) async {
      await db.execute('ALTER TABLE library ADD COLUMN modified_at TEXT');
      await db.insert('library', {..._show, 'modified_at': modifiedAt});
    });

    final db = await open();

    expect(await db.getVersion(), 7);
    expect((await db.query('library')).single['modified_at'], modifiedAt);
  });

  test('fresh install has the new columns', () async {
    final db = await open();

    expect(await libraryColumns(db),
        containsAll([..._airingColumns, 'modified_at']));
  });

  test('getDatabasePath returns the given path', () async {
    expect(await AppDatabase.forPath(path).getDatabasePath(), path);
  });
}

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Singleton database helper for the app's local SQLite storage.
///
/// The database file is stored in the app's documents directory, making it
/// accessible for backup/export. The user owns their data.
class AppDatabase {
  AppDatabase._() : _path = null;
  static final AppDatabase instance = AppDatabase._();

  /// A database stored at [path] instead of the documents directory.
  @visibleForTesting
  AppDatabase.forPath(String path) : _path = path;

  final String? _path;
  Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    return await openDatabase(
      await getDatabasePath(),
      version: 7,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Table for storing saved movies and TV shows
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
        aired_episodes INTEGER,
        last_aired_season INTEGER,
        last_aired_episode INTEGER,
        modified_at TEXT,
        UNIQUE(tmdb_id, media_type)
      )
    ''');

    // Index for faster queries by media type
    await db.execute(
      'CREATE INDEX idx_library_media_type ON library(media_type)',
    );

    // Table for tracking watched episodes
    await _createWatchedEpisodesTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Check if table exists before creating
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='watched_episodes'",
      );
      if (tables.isEmpty) {
        await _createWatchedEpisodesTable(db);
      }
    }
    if (oldVersion < 3) {
      // Add status and total_episodes columns for TV show progress tracking
      await _addColumnIfNotExists(db, 'library', 'status', 'TEXT');
      await _addColumnIfNotExists(db, 'library', 'total_episodes', 'INTEGER');
    }
    if (oldVersion < 4) {
      // Add runtime and watched_at columns for movie watch tracking
      await _addColumnIfNotExists(db, 'library', 'runtime', 'INTEGER');
      await _addColumnIfNotExists(db, 'library', 'watched_at', 'TEXT');
    }
    if (oldVersion < 5) {
      // Add runtime column to watched_episodes for total watch time calculation
      await _addColumnIfNotExists(db, 'watched_episodes', 'runtime', 'INTEGER');
    }
    if (oldVersion < 6) {
      // How far each show has aired; null until it is next refreshed
      await _addColumnIfNotExists(db, 'library', 'aired_episodes', 'INTEGER');
      await _addColumnIfNotExists(db, 'library', 'last_aired_season', 'INTEGER');
      await _addColumnIfNotExists(
          db, 'library', 'last_aired_episode', 'INTEGER');
    }
    if (oldVersion < 7) {
      // When the user last changed each item; null if not since it was added.
      // Start from the latest date known for it.
      await _addColumnIfNotExists(db, 'library', 'modified_at', 'TEXT');
      await db.execute('''
        UPDATE library SET modified_at = MAX(
          added_at,
          COALESCE(watched_at, ''),
          COALESCE((
            SELECT MAX(w.watched_at) FROM watched_episodes w
            WHERE library.media_type = 'tv' AND w.show_tmdb_id = library.tmdb_id
          ), '')
        )
        WHERE modified_at IS NULL
      ''');
    }
  }

  /// Safely adds a column to a table if it doesn't already exist.
  Future<void> _addColumnIfNotExists(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final columnExists = columns.any((c) => c['name'] == column);
    if (!columnExists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  Future<void> _createWatchedEpisodesTable(Database db) async {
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

    // Index for faster queries by show
    await db.execute(
      'CREATE INDEX idx_watched_episodes_show ON watched_episodes(show_tmdb_id)',
    );
  }

  /// Returns the path to the database file (useful for backup/export).
  Future<String> getDatabasePath() async {
    final path = _path;
    if (path != null) return path;
    final documentsDir = await getApplicationDocumentsDirectory();
    return join(documentsDir.path, 'popcornd_library.db');
  }
}

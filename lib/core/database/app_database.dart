import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Singleton database helper for the app's local SQLite storage.
///
/// The database file is stored in the app's documents directory, making it
/// accessible for backup/export. The user owns their data.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final path = join(documentsDir.path, 'popcornd_library.db');

    return await openDatabase(
      path,
      version: 5,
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
      await _createWatchedEpisodesTable(db);
    }
    if (oldVersion < 3) {
      // Add status and total_episodes columns for TV show progress tracking
      await db.execute('ALTER TABLE library ADD COLUMN status TEXT');
      await db.execute('ALTER TABLE library ADD COLUMN total_episodes INTEGER');
    }
    if (oldVersion < 4) {
      // Add runtime and watched_at columns for movie watch tracking
      await db.execute('ALTER TABLE library ADD COLUMN runtime INTEGER');
      await db.execute('ALTER TABLE library ADD COLUMN watched_at TEXT');
    }
    if (oldVersion < 5) {
      // Add runtime column to watched_episodes for total watch time calculation
      await db.execute('ALTER TABLE watched_episodes ADD COLUMN runtime INTEGER');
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
    final documentsDir = await getApplicationDocumentsDirectory();
    return join(documentsDir.path, 'popcornd_library.db');
  }
}

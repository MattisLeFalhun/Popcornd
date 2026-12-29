import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';

/// Repository for managing watched episodes in the local database.
class EpisodeWatchRepository {
  EpisodeWatchRepository(this._db);

  final AppDatabase _db;

  /// Mark an episode as watched.
  Future<void> markAsWatched(int showTmdbId, int seasonNumber, int episodeNumber, {int? runtime}) async {
    final db = await _db.database;
    await db.insert(
      'watched_episodes',
      {
        'show_tmdb_id': showTmdbId,
        'season_number': seasonNumber,
        'episode_number': episodeNumber,
        'watched_at': DateTime.now().toIso8601String(),
        'runtime': runtime,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Mark an episode as not watched.
  Future<void> markAsUnwatched(int showTmdbId, int seasonNumber, int episodeNumber) async {
    final db = await _db.database;
    await db.delete(
      'watched_episodes',
      where: 'show_tmdb_id = ? AND season_number = ? AND episode_number = ?',
      whereArgs: [showTmdbId, seasonNumber, episodeNumber],
    );
  }

  /// Check if an episode is watched.
  Future<bool> isWatched(int showTmdbId, int seasonNumber, int episodeNumber) async {
    final db = await _db.database;
    final result = await db.query(
      'watched_episodes',
      where: 'show_tmdb_id = ? AND season_number = ? AND episode_number = ?',
      whereArgs: [showTmdbId, seasonNumber, episodeNumber],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  /// Get all watched episodes for a show.
  Future<Set<(int, int)>> getWatchedEpisodes(int showTmdbId) async {
    final db = await _db.database;
    final results = await db.query(
      'watched_episodes',
      columns: ['season_number', 'episode_number'],
      where: 'show_tmdb_id = ?',
      whereArgs: [showTmdbId],
    );
    return results
        .map((row) => (row['season_number'] as int, row['episode_number'] as int))
        .toSet();
  }

  /// Get count of watched episodes for a show.
  Future<int> getWatchedCount(int showTmdbId) async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM watched_episodes WHERE show_tmdb_id = ?',
      [showTmdbId],
    );
    return result.first['count'] as int;
  }

  /// Mark all episodes in a season as watched.
  /// If [runtimes] is provided, it should map episode numbers to their runtimes.
  Future<void> markSeasonAsWatched(
    int showTmdbId,
    int seasonNumber,
    List<int> episodeNumbers, {
    Map<int, int?>? runtimes,
  }) async {
    final db = await _db.database;
    final batch = db.batch();
    final now = DateTime.now().toIso8601String();

    for (final episodeNumber in episodeNumbers) {
      batch.insert(
        'watched_episodes',
        {
          'show_tmdb_id': showTmdbId,
          'season_number': seasonNumber,
          'episode_number': episodeNumber,
          'watched_at': now,
          'runtime': runtimes?[episodeNumber],
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  /// Mark all episodes in a season as unwatched.
  Future<void> markSeasonAsUnwatched(int showTmdbId, int seasonNumber) async {
    final db = await _db.database;
    await db.delete(
      'watched_episodes',
      where: 'show_tmdb_id = ? AND season_number = ?',
      whereArgs: [showTmdbId, seasonNumber],
    );
  }

  /// Delete all watched episodes for a show (when removing from library).
  Future<void> deleteAllForShow(int showTmdbId) async {
    final db = await _db.database;
    await db.delete(
      'watched_episodes',
      where: 'show_tmdb_id = ?',
      whereArgs: [showTmdbId],
    );
  }

  /// Get watched counts for all shows in the database.
  /// Returns a map of showTmdbId -> watched count.
  Future<Map<int, int>> getAllWatchedCounts() async {
    final db = await _db.database;
    final results = await db.rawQuery('''
      SELECT show_tmdb_id, COUNT(*) as count
      FROM watched_episodes
      GROUP BY show_tmdb_id
    ''');
    return {
      for (final row in results)
        row['show_tmdb_id'] as int: row['count'] as int,
    };
  }

  /// Like [getAllWatchedCounts], but once a show's airing progress is known,
  /// only counts episodes up to the last aired one, specials excluded.
  /// Shows with nothing to count are absent from the map.
  Future<Map<int, int>> getAllWatchedAiredCounts() async {
    final db = await _db.database;
    final results = await db.rawQuery('''
      SELECT w.show_tmdb_id, COUNT(*) as count
      FROM watched_episodes w
      LEFT JOIN library l
        ON l.tmdb_id = w.show_tmdb_id AND l.media_type = 'tv'
      WHERE l.last_aired_season IS NULL
        OR (w.season_number > 0
          AND (w.season_number < l.last_aired_season
            OR (w.season_number = l.last_aired_season
              AND w.episode_number <= l.last_aired_episode)))
      GROUP BY w.show_tmdb_id
    ''');
    return {
      for (final row in results)
        row['show_tmdb_id'] as int: row['count'] as int,
    };
  }

  /// Get total runtime of all watched episodes in minutes.
  Future<int> getTotalWatchedRuntime() async {
    final db = await _db.database;
    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(runtime), 0) as total
      FROM watched_episodes
      WHERE runtime IS NOT NULL
    ''');
    return (result.first['total'] as num).toInt();
  }

  /// Get total count of watched episodes.
  Future<int> getTotalWatchedEpisodes() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM watched_episodes',
    );
    return (result.first['count'] as num).toInt();
  }
}

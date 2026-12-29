import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import 'airing.dart';

/// Repository for managing watched episodes in the local database.
class EpisodeWatchRepository {
  EpisodeWatchRepository(this._db);

  final AppDatabase _db;

  /// Records that the user changed the show at [now], if it is in the library.
  Future<void> _touchShow(
    DatabaseExecutor db,
    int showTmdbId,
    String now,
  ) async {
    await db.update(
      'library',
      {'modified_at': now},
      where: 'tmdb_id = ? AND media_type = ?',
      whereArgs: [showTmdbId, 'tv'],
    );
  }

  /// Deletes the matching watched episodes of a show. The show only counts as
  /// changed if there were any.
  Future<void> _unwatch(
    int showTmdbId, {
    required String where,
    required List<Object?> whereArgs,
  }) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      final count = await txn.delete(
        'watched_episodes',
        where: 'show_tmdb_id = ? AND $where',
        whereArgs: [showTmdbId, ...whereArgs],
      );
      if (count > 0) {
        await _touchShow(txn, showTmdbId, DateTime.now().toIso8601String());
      }
    });
  }

  /// Mark an episode as watched.
  Future<void> markAsWatched(int showTmdbId, int seasonNumber, int episodeNumber, {int? runtime}) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert(
        'watched_episodes',
        {
          'show_tmdb_id': showTmdbId,
          'season_number': seasonNumber,
          'episode_number': episodeNumber,
          'watched_at': now,
          'runtime': runtime,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await _touchShow(txn, showTmdbId, now);
    });
  }

  /// Mark an episode as not watched.
  Future<void> markAsUnwatched(int showTmdbId, int seasonNumber, int episodeNumber) async {
    await _unwatch(
      showTmdbId,
      where: 'season_number = ? AND episode_number = ?',
      whereArgs: [seasonNumber, episodeNumber],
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

  /// Mark all episodes in a season as watched.
  /// If [runtimes] is provided, it should map episode numbers to their runtimes.
  Future<void> markSeasonAsWatched(
    int showTmdbId,
    int seasonNumber,
    List<int> episodeNumbers, {
    Map<int, int?>? runtimes,
  }) async {
    if (episodeNumbers.isEmpty) return;
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final batch = txn.batch();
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
      await _touchShow(txn, showTmdbId, now);
    });
  }

  /// Mark all episodes in a season as unwatched.
  Future<void> markSeasonAsUnwatched(int showTmdbId, int seasonNumber) async {
    await _unwatch(
      showTmdbId,
      where: 'season_number = ?',
      whereArgs: [seasonNumber],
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

  /// Get watched counts for all shows in the database, as a map of
  /// showTmdbId -> counts. Once a show's airing progress is known, `aired` only
  /// counts episodes up to the last aired one, specials excluded.
  /// Shows without watched episodes are absent from the map.
  Future<Map<int, WatchedCounts>> getAllWatchedCounts() async {
    final db = await _db.database;
    final results = await db.rawQuery('''
      SELECT w.show_tmdb_id,
        COUNT(CASE WHEN w.season_number > 0 THEN 1 END) as all_count,
        COUNT(CASE WHEN l.last_aired_season IS NULL
          OR (w.season_number > 0
            AND (w.season_number < l.last_aired_season
              OR (w.season_number = l.last_aired_season
                AND w.episode_number <= l.last_aired_episode)))
          THEN 1 END) as aired_count
      FROM watched_episodes w
      LEFT JOIN library l
        ON l.tmdb_id = w.show_tmdb_id AND l.media_type = 'tv'
      GROUP BY w.show_tmdb_id
    ''');
    return {
      for (final row in results)
        row['show_tmdb_id'] as int: (
          aired: row['aired_count'] as int,
          all: row['all_count'] as int,
        ),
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

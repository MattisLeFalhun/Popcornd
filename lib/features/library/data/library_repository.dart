import '../../../core/database/app_database.dart';
import '../../search/data/models/media_result.dart';
import '../../tv_shows/data/airing.dart';
import 'models/library_item.dart';

/// Repository for managing the user's local library of saved movies/shows.
class LibraryRepository {
  LibraryRepository(this._db);

  final AppDatabase _db;

  /// Last modified by the user first. Items not modified since they were added
  /// count from that date.
  static const _lastModifiedFirst =
      'COALESCE(modified_at, added_at) DESC, id DESC';

  /// Add a media item to the library. Returns true if added, false if already exists.
  /// For TV shows, pass [status] and [totalEpisodes] from the TMDb API.
  /// For movies, pass [runtime] from the TMDb API.
  Future<bool> addToLibrary(
    MediaResult media, {
    String? status,
    int? totalEpisodes,
    int? runtime,
  }) async {
    final db = await _db.database;
    final item = LibraryItem.fromMediaResult(
      media,
      status: status,
      totalEpisodes: totalEpisodes,
      runtime: runtime,
    );

    try {
      await db.insert('library', item.toMap());
      return true;
    } catch (e) {
      // UNIQUE constraint violation means it's already in library
      return false;
    }
  }

  /// Update the status and total episodes for a TV show.
  /// Without [airing], the stored airing progress is left as it is.
  Future<void> updateTvShowInfo(
    int tmdbId,
    String status,
    int totalEpisodes, {
    AiringInfo? airing,
  }) async {
    final db = await _db.database;
    await db.update(
      'library',
      {
        'status': status,
        'total_episodes': totalEpisodes,
        if (airing != null) ...{
          'aired_episodes': airing.airedEpisodes,
          'last_aired_season': airing.lastSeason,
          'last_aired_episode': airing.lastEpisode,
        },
      },
      where: 'tmdb_id = ? AND media_type = ?',
      whereArgs: [tmdbId, 'tv'],
    );
  }

  /// Update the runtime for a movie.
  Future<void> updateMovieRuntime(int tmdbId, int runtime) async {
    final db = await _db.database;
    await db.update(
      'library',
      {'runtime': runtime},
      where: 'tmdb_id = ? AND media_type = ?',
      whereArgs: [tmdbId, 'movie'],
    );
  }

  /// Mark a movie as watched.
  Future<void> markMovieAsWatched(int tmdbId) async {
    final db = await _db.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'library',
      {'watched_at': now, 'modified_at': now},
      where: 'tmdb_id = ? AND media_type = ?',
      whereArgs: [tmdbId, 'movie'],
    );
  }

  /// Mark a movie as not watched.
  Future<void> markMovieAsUnwatched(int tmdbId) async {
    final db = await _db.database;
    await db.update(
      'library',
      {'watched_at': null, 'modified_at': DateTime.now().toIso8601String()},
      where: 'tmdb_id = ? AND media_type = ? AND watched_at IS NOT NULL',
      whereArgs: [tmdbId, 'movie'],
    );
  }

  /// Get a single library item by TMDb ID and type.
  Future<LibraryItem?> getItem(int tmdbId, MediaType mediaType) async {
    final db = await _db.database;
    final type = mediaType == MediaType.movie ? 'movie' : 'tv';

    final results = await db.query(
      'library',
      where: 'tmdb_id = ? AND media_type = ?',
      whereArgs: [tmdbId, type],
      limit: 1,
    );

    if (results.isEmpty) return null;
    return LibraryItem.fromMap(results.first);
  }

  /// Get total runtime of watched movies in minutes.
  Future<int> getTotalWatchedMoviesRuntime() async {
    final db = await _db.database;
    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(runtime), 0) as total
      FROM library
      WHERE media_type = 'movie' AND watched_at IS NOT NULL AND runtime IS NOT NULL
    ''');
    return (result.first['total'] as num).toInt();
  }

  /// Remove a media item from the library by TMDb ID and type.
  Future<bool> removeFromLibrary(int tmdbId, MediaType mediaType) async {
    final db = await _db.database;
    final type = mediaType == MediaType.movie ? 'movie' : 'tv';

    final count = await db.delete(
      'library',
      where: 'tmdb_id = ? AND media_type = ?',
      whereArgs: [tmdbId, type],
    );

    return count > 0;
  }

  /// Check if a media item is in the library.
  Future<bool> isInLibrary(int tmdbId, MediaType mediaType) async {
    final db = await _db.database;
    final type = mediaType == MediaType.movie ? 'movie' : 'tv';

    final result = await db.query(
      'library',
      where: 'tmdb_id = ? AND media_type = ?',
      whereArgs: [tmdbId, type],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  /// Get all movies in the library, sorted by most recently modified.
  Future<List<LibraryItem>> getMovies() async {
    final db = await _db.database;

    final results = await db.query(
      'library',
      where: 'media_type = ?',
      whereArgs: ['movie'],
      orderBy: _lastModifiedFirst,
    );

    return results.map(LibraryItem.fromMap).toList();
  }

  /// Get all TV shows in the library, sorted by most recently modified.
  Future<List<LibraryItem>> getTvShows() async {
    final db = await _db.database;

    final results = await db.query(
      'library',
      where: 'media_type = ?',
      whereArgs: ['tv'],
      orderBy: _lastModifiedFirst,
    );

    return results.map(LibraryItem.fromMap).toList();
  }

  /// Get all items in the library (movies + TV shows), sorted by most
  /// recently modified.
  Future<List<LibraryItem>> getAll() async {
    final db = await _db.database;

    final results = await db.query(
      'library',
      orderBy: _lastModifiedFirst,
    );

    return results.map(LibraryItem.fromMap).toList();
  }

  /// Export the entire library as a list of maps (for JSON export).
  Future<List<Map<String, dynamic>>> exportLibrary() async {
    final db = await _db.database;
    return await db.query('library', orderBy: _lastModifiedFirst);
  }

  /// Get the path to the database file (for direct backup).
  Future<String> getDatabasePath() async {
    return await _db.getDatabasePath();
  }
}

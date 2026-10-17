import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/tmdb_client.dart';
import '../../movies/data/movie_repository.dart';
import '../../search/data/models/media_result.dart';
import '../../tv_shows/presentation/tv_show_providers.dart';
import '../data/library_repository.dart';
import '../data/models/library_item.dart';

/// Provider for the movie repository.
final movieRepositoryProvider = Provider<MovieRepository>((ref) {
  return MovieRepository(ref.watch(tmdbDioProvider));
});

/// Provider for the database instance.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

/// Provider for the library repository.
final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return LibraryRepository(ref.watch(appDatabaseProvider));
});

/// Provider for the list of saved movies.
/// Automatically refreshes when [moviesRefreshProvider] changes.
final moviesLibraryProvider = FutureProvider<List<LibraryItem>>((ref) async {
  ref.watch(moviesRefreshProvider);
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getMovies();
});

/// Provider for the list of saved TV shows.
/// Automatically refreshes when [tvShowsRefreshProvider] changes.
final tvShowsLibraryProvider = FutureProvider<List<LibraryItem>>((ref) async {
  ref.watch(tvShowsRefreshProvider);
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getTvShows();
});

/// Refresh trigger for movies list only.
final moviesRefreshProvider = StateProvider<int>((ref) => 0);

/// Refresh trigger for TV shows list only.
final tvShowsRefreshProvider = StateProvider<int>((ref) => 0);

/// Legacy provider that triggers both - use specific ones when possible.
/// @deprecated Use [moviesRefreshProvider] or [tvShowsRefreshProvider] instead.
final libraryRefreshProvider = StateProvider<int>((ref) => 0);

/// Helper class for library actions that automatically refreshes the UI.
class LibraryNotifier {
  LibraryNotifier(this._ref);

  final Ref _ref;

  /// Add media to library and refresh the lists.
  /// Adds immediately for instant feedback, then fetches extra details in background.
  Future<bool> addToLibrary(MediaResult media) async {
    final repository = _ref.read(libraryRepositoryProvider);

    // Add to library immediately for instant feedback
    final success = await repository.addToLibrary(media);
    if (success) {
      // Refresh only the relevant list
      if (media.mediaType == MediaType.movie) {
        _ref.read(moviesRefreshProvider.notifier).state++;
      } else {
        _ref.read(tvShowsRefreshProvider.notifier).state++;
      }

      // Fetch extra details in background (non-blocking)
      _fetchAndUpdateDetails(media);
    }
    return success;
  }

  /// Fetches runtime/status from TMDb and updates the library record.
  /// Runs in background - does not block the UI.
  Future<void> _fetchAndUpdateDetails(MediaResult media) async {
    final repository = _ref.read(libraryRepositoryProvider);

    try {
      if (media.mediaType == MediaType.tvShow) {
        final tvShowRepo = _ref.read(tvShowRepositoryProvider);
        final detail = await tvShowRepo.getTvShowDetail(media.id);
        await repository.updateTvShowInfo(
          media.id,
          detail.status,
          detail.numberOfEpisodes,
        );
        _ref.read(tvShowsRefreshProvider.notifier).state++;
      } else if (media.mediaType == MediaType.movie) {
        final movieRepo = _ref.read(movieRepositoryProvider);
        final detail = await movieRepo.getMovieDetail(media.id);
        if (detail.runtime != null) {
          await repository.updateMovieRuntime(media.id, detail.runtime!);
          // No need to refresh UI for runtime - it's only used for stats
        }
      }
    } catch (_) {
      // Network error - details will be missing but library entry exists
    }
  }

  /// Mark a movie as watched.
  Future<void> markMovieAsWatched(int tmdbId) async {
    final repository = _ref.read(libraryRepositoryProvider);
    await repository.markMovieAsWatched(tmdbId);
    _ref.read(moviesRefreshProvider.notifier).state++;
  }

  /// Mark a movie as not watched.
  Future<void> markMovieAsUnwatched(int tmdbId) async {
    final repository = _ref.read(libraryRepositoryProvider);
    await repository.markMovieAsUnwatched(tmdbId);
    _ref.read(moviesRefreshProvider.notifier).state++;
  }

  /// Remove media from library and refresh the lists.
  Future<bool> removeFromLibrary(int tmdbId, MediaType mediaType) async {
    final repository = _ref.read(libraryRepositoryProvider);
    final success = await repository.removeFromLibrary(tmdbId, mediaType);
    if (success) {
      // Refresh only the relevant list
      if (mediaType == MediaType.movie) {
        _ref.read(moviesRefreshProvider.notifier).state++;
      } else {
        _ref.read(tvShowsRefreshProvider.notifier).state++;
      }
    }
    return success;
  }

  /// Check if media is in library.
  Future<bool> isInLibrary(int tmdbId, MediaType mediaType) async {
    final repository = _ref.read(libraryRepositoryProvider);
    return repository.isInLibrary(tmdbId, mediaType);
  }
}

/// Provider for the library notifier (for add/remove actions).
final libraryNotifierProvider = Provider<LibraryNotifier>((ref) {
  return LibraryNotifier(ref);
});

/// Provider to check if a specific media item is in the library.
/// Usage: ref.watch(isInLibraryProvider((tmdbId: 123, mediaType: MediaType.movie)))
final isInLibraryProvider =
    FutureProvider.family<bool, ({int tmdbId, MediaType mediaType})>(
  (ref, params) async {
    // Watch the specific provider for this media type
    if (params.mediaType == MediaType.movie) {
      ref.watch(moviesRefreshProvider);
    } else {
      ref.watch(tvShowsRefreshProvider);
    }
    final repository = ref.watch(libraryRepositoryProvider);
    return repository.isInLibrary(params.tmdbId, params.mediaType);
  },
);

/// Provider to get a library item by TMDb ID and type.
/// Returns null if not in library.
final libraryItemProvider =
    FutureProvider.family<LibraryItem?, ({int tmdbId, MediaType mediaType})>(
  (ref, params) async {
    // Watch the specific provider for this media type
    if (params.mediaType == MediaType.movie) {
      ref.watch(moviesRefreshProvider);
    } else {
      ref.watch(tvShowsRefreshProvider);
    }
    final repository = ref.watch(libraryRepositoryProvider);
    return repository.getItem(params.tmdbId, params.mediaType);
  },
);

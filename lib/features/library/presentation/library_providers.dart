import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../search/data/models/media_result.dart';
import '../../tv_shows/presentation/tv_show_providers.dart';
import '../data/library_repository.dart';
import '../data/models/library_item.dart';

/// Provider for the database instance.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

/// Provider for the library repository.
final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return LibraryRepository(ref.watch(appDatabaseProvider));
});

/// Provider for the list of saved movies.
/// Automatically refreshes when [libraryRefreshProvider] changes.
final moviesLibraryProvider = FutureProvider<List<LibraryItem>>((ref) async {
  ref.watch(libraryRefreshProvider);
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getMovies();
});

/// Provider for the list of saved TV shows.
/// Automatically refreshes when [libraryRefreshProvider] changes.
final tvShowsLibraryProvider = FutureProvider<List<LibraryItem>>((ref) async {
  ref.watch(libraryRefreshProvider);
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getTvShows();
});

/// A simple state provider that can be incremented to trigger a refresh
/// of the library providers.
final libraryRefreshProvider = StateProvider<int>((ref) => 0);

/// Helper class for library actions that automatically refreshes the UI.
class LibraryNotifier {
  LibraryNotifier(this._ref);

  final Ref _ref;

  /// Add media to library and refresh the lists.
  /// For TV shows, fetches the show details to get status and episode count.
  Future<bool> addToLibrary(MediaResult media) async {
    final repository = _ref.read(libraryRepositoryProvider);

    String? status;
    int? totalEpisodes;

    // For TV shows, fetch details to get status and total episode count
    if (media.mediaType == MediaType.tvShow) {
      try {
        final tvShowRepo = _ref.read(tvShowRepositoryProvider);
        final detail = await tvShowRepo.getTvShowDetail(media.id);
        status = detail.status;
        totalEpisodes = detail.numberOfEpisodes;
      } catch (_) {
        // If we can't fetch details, continue without them
      }
    }

    final success = await repository.addToLibrary(
      media,
      status: status,
      totalEpisodes: totalEpisodes,
    );
    if (success) {
      _ref.read(libraryRefreshProvider.notifier).state++;
    }
    return success;
  }

  /// Remove media from library and refresh the lists.
  Future<bool> removeFromLibrary(int tmdbId, MediaType mediaType) async {
    final repository = _ref.read(libraryRepositoryProvider);
    final success = await repository.removeFromLibrary(tmdbId, mediaType);
    if (success) {
      _ref.read(libraryRefreshProvider.notifier).state++;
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
    ref.watch(libraryRefreshProvider);
    final repository = ref.watch(libraryRepositoryProvider);
    return repository.isInLibrary(params.tmdbId, params.mediaType);
  },
);

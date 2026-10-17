import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/tmdb_client.dart';
import '../../library/data/models/library_item.dart';
import '../../library/presentation/library_providers.dart'
    show tvShowsRefreshProvider, tvShowsLibraryProvider;
import '../data/episode_watch_repository.dart';
import '../data/models/tv_show_detail.dart';
import '../data/tv_show_repository.dart';

/// Provider for the TV show repository.
final tvShowRepositoryProvider = Provider<TvShowRepository>((ref) {
  return TvShowRepository(ref.watch(tmdbDioProvider));
});

/// Provider for the episode watch repository.
final episodeWatchRepositoryProvider = Provider<EpisodeWatchRepository>((ref) {
  return EpisodeWatchRepository(AppDatabase.instance);
});

/// Provider for fetching TV show details.
final tvShowDetailProvider = FutureProvider.family<TvShowDetail, int>((ref, showId) async {
  final repository = ref.watch(tvShowRepositoryProvider);
  return repository.getTvShowDetail(showId);
});

/// Provider for fetching season details with episodes.
final seasonDetailProvider = FutureProvider.family<Season, ({int showId, int seasonNumber})>(
  (ref, params) async {
    final repository = ref.watch(tvShowRepositoryProvider);
    return repository.getSeasonDetail(params.showId, params.seasonNumber);
  },
);

/// Provider for watched episodes of a show.
/// Returns a set of (seasonNumber, episodeNumber) tuples.
final watchedEpisodesProvider = FutureProvider.family<Set<(int, int)>, int>(
  (ref, showId) async {
    ref.watch(episodeWatchRefreshProvider);
    final repository = ref.watch(episodeWatchRepositoryProvider);
    return repository.getWatchedEpisodes(showId);
  },
);

/// Provider for watched episode count of a show.
final watchedCountProvider = FutureProvider.family<int, int>(
  (ref, showId) async {
    ref.watch(episodeWatchRefreshProvider);
    final repository = ref.watch(episodeWatchRepositoryProvider);
    return repository.getWatchedCount(showId);
  },
);

/// A simple state provider to trigger refresh of watched episodes.
final episodeWatchRefreshProvider = StateProvider<int>((ref) => 0);

/// Notifier for managing episode watch status.
class EpisodeWatchNotifier {
  EpisodeWatchNotifier(this._ref);

  final Ref _ref;

  Future<void> toggleEpisode(
    int showId,
    int seasonNumber,
    int episodeNumber,
    bool watched, {
    int? runtime,
  }) async {
    final repository = _ref.read(episodeWatchRepositoryProvider);

    if (watched) {
      await repository.markAsWatched(showId, seasonNumber, episodeNumber, runtime: runtime);
    } else {
      await repository.markAsUnwatched(showId, seasonNumber, episodeNumber);
    }

    _ref.read(episodeWatchRefreshProvider.notifier).state++;
  }

  Future<void> markSeasonWatched(
    int showId,
    int seasonNumber,
    List<int> episodeNumbers, {
    Map<int, int?>? runtimes,
  }) async {
    final repository = _ref.read(episodeWatchRepositoryProvider);
    await repository.markSeasonAsWatched(showId, seasonNumber, episodeNumbers, runtimes: runtimes);
    _ref.read(episodeWatchRefreshProvider.notifier).state++;
  }

  Future<void> markSeasonUnwatched(int showId, int seasonNumber) async {
    final repository = _ref.read(episodeWatchRepositoryProvider);
    await repository.markSeasonAsUnwatched(showId, seasonNumber);
    _ref.read(episodeWatchRefreshProvider.notifier).state++;
  }
}

/// Provider for the episode watch notifier.
final episodeWatchNotifierProvider = Provider<EpisodeWatchNotifier>((ref) {
  return EpisodeWatchNotifier(ref);
});

/// Watch status category for a TV show.
enum TvShowCategory {
  /// In progress - watched < total episodes (orange bar)
  watching,

  /// Fully watched but show still airing (green bar)
  upToDate,

  /// Fully watched and show has ended (purple bar)
  completed,
}

/// A TV show with its category and watched count.
class CategorizedTvShow {
  const CategorizedTvShow({
    required this.item,
    required this.category,
    required this.watchedCount,
  });

  final LibraryItem item;
  final TvShowCategory category;
  final int watchedCount;
}

/// Provider for all watched counts across all shows.
final allWatchedCountsProvider = FutureProvider<Map<int, int>>((ref) async {
  ref.watch(episodeWatchRefreshProvider);
  final repository = ref.watch(episodeWatchRepositoryProvider);
  return repository.getAllWatchedCounts();
});

/// Provider that categorizes all TV shows in the library.
final categorizedTvShowsProvider = FutureProvider<Map<TvShowCategory, List<CategorizedTvShow>>>((ref) async {
  ref.watch(tvShowsRefreshProvider);
  ref.watch(episodeWatchRefreshProvider);

  final tvShowsAsync = ref.watch(tvShowsLibraryProvider);
  final watchedCountsAsync = ref.watch(allWatchedCountsProvider);

  final tvShows = tvShowsAsync.valueOrNull ?? [];
  final watchedCounts = watchedCountsAsync.valueOrNull ?? {};

  final categorized = <TvShowCategory, List<CategorizedTvShow>>{
    TvShowCategory.watching: [],
    TvShowCategory.upToDate: [],
    TvShowCategory.completed: [],
  };

  for (final show in tvShows) {
    final watchedCount = watchedCounts[show.tmdbId] ?? 0;
    final totalCount = show.totalEpisodes ?? 0;
    final isFullyWatched = totalCount > 0 && watchedCount >= totalCount;

    final TvShowCategory category;
    if (!isFullyWatched) {
      category = TvShowCategory.watching;
    } else if (show.isEnded) {
      category = TvShowCategory.completed;
    } else {
      category = TvShowCategory.upToDate;
    }

    categorized[category]!.add(CategorizedTvShow(
      item: show,
      category: category,
      watchedCount: watchedCount,
    ));
  }

  return categorized;
});

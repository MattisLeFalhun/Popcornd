import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/tmdb_client.dart';
import '../../library/data/models/library_item.dart';
import '../../library/presentation/library_providers.dart'
    show tvShowsRefreshProvider, tvShowsLibraryProvider;
import '../data/airing.dart';
import '../data/episode_watch_repository.dart';
import '../data/models/tv_show_detail.dart';
import '../data/tv_show_repository.dart';

export '../data/airing.dart' show TvShowCategory;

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

/// The current time, overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// How far a show has aired, or null if unknown.
final showAiringProvider = FutureProvider.family<AiringInfo?, int>(
  (ref, showId) async {
    final clock = ref.watch(clockProvider);
    final show = await ref.watch(tvShowDetailProvider(showId).future);
    final now = clock();

    Season? inspected;
    final seasonNumber = seasonToInspect(show, now);
    if (seasonNumber != null) {
      try {
        inspected = await ref.watch(seasonDetailProvider(
            (showId: showId, seasonNumber: seasonNumber)).future);
      } catch (_) {
        // Approximate from the show details alone, for display only: the
        // refresher does not save this.
      }
    }
    return computeAiring(show, now, inspected: inspected);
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

  /// Marks as watched what [episodesToMark] selects in a season, so rows
  /// already watched are not rewritten.
  Future<void> markAiredEpisodes(
    int showId,
    int seasonNumber,
    AiringInfo? airing, {
    int? before,
  }) async {
    final season = await _loadSeason(showId, seasonNumber);
    final episodes = episodesToMark(
      season,
      await _ref.read(watchedEpisodesProvider(showId).future),
      airing,
      _ref.read(clockProvider)(),
      before: before,
    );
    if (episodes.isEmpty) return;

    await _ref.read(episodeWatchRepositoryProvider).markSeasonAsWatched(
      showId,
      seasonNumber,
      [for (final e in episodes) e.episodeNumber],
      runtimes: {for (final e in episodes) e.episodeNumber: e.runtime},
    );
    _ref.read(episodeWatchRefreshProvider.notifier).state++;
  }

  /// The season with its episodes. A cached one is used even if refetching it
  /// has failed since.
  Future<Season> _loadSeason(int showId, int seasonNumber) async {
    final provider =
        seasonDetailProvider((showId: showId, seasonNumber: seasonNumber));
    final cached = _ref.read(provider);
    if (!cached.isLoading && cached.hasValue) return cached.requireValue;
    return _ref.read(provider.future);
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

/// A TV show with its category and watched aired episode count.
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

/// Provider for the watched aired episode counts of all shows.
final allWatchedAiredCountsProvider = FutureProvider<Map<int, int>>((ref) async {
  // The counts depend on the airing progress stored in the library.
  ref.watch(tvShowsRefreshProvider);
  ref.watch(episodeWatchRefreshProvider);
  final repository = ref.watch(episodeWatchRepositoryProvider);
  return repository.getAllWatchedAiredCounts();
});

/// Provider that categorizes all TV shows in the library.
final categorizedTvShowsProvider = FutureProvider<Map<TvShowCategory, List<CategorizedTvShow>>>((ref) async {
  ref.watch(tvShowsRefreshProvider);
  ref.watch(episodeWatchRefreshProvider);

  final tvShowsAsync = ref.watch(tvShowsLibraryProvider);
  final watchedCountsAsync = ref.watch(allWatchedAiredCountsProvider);

  final tvShows = tvShowsAsync.valueOrNull ?? [];
  final watchedCounts = watchedCountsAsync.valueOrNull ?? {};

  final categorized = <TvShowCategory, List<CategorizedTvShow>>{
    TvShowCategory.watching: [],
    TvShowCategory.upToDate: [],
    TvShowCategory.completed: [],
  };

  for (final show in tvShows) {
    final watchedCount = watchedCounts[show.tmdbId] ?? 0;
    final category = categorizeShow(
      watchedAired: watchedCount,
      airedEpisodes: show.airedEpisodes,
      totalEpisodes: show.totalEpisodes ?? 0,
      isEnded: show.isEnded,
    );

    categorized[category]!.add(CategorizedTvShow(
      item: show,
      category: category,
      watchedCount: watchedCount,
    ));
  }

  return categorized;
});

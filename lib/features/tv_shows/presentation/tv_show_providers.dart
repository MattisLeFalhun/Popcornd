import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/tmdb_client.dart';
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

  Future<void> toggleEpisode(int showId, int seasonNumber, int episodeNumber, bool watched) async {
    final repository = _ref.read(episodeWatchRepositoryProvider);

    if (watched) {
      await repository.markAsWatched(showId, seasonNumber, episodeNumber);
    } else {
      await repository.markAsUnwatched(showId, seasonNumber, episodeNumber);
    }

    _ref.read(episodeWatchRefreshProvider.notifier).state++;
  }

  Future<void> markSeasonWatched(int showId, int seasonNumber, List<int> episodeNumbers) async {
    final repository = _ref.read(episodeWatchRepositoryProvider);
    await repository.markSeasonAsWatched(showId, seasonNumber, episodeNumbers);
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

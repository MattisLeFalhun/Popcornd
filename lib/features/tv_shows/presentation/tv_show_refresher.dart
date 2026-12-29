import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/data/models/library_item.dart';
import '../../library/presentation/library_providers.dart'
    show libraryRepositoryProvider, tvShowsRefreshProvider;
import 'tv_show_providers.dart';

/// Keeps the airing progress stored in the library up to date with TMDb.
///
/// Failures are swallowed: the stored values are then left as they are.
class TvShowRefresher {
  TvShowRefresher(this._ref);

  static const _interval = Duration(hours: 6);
  static const _batchSize = 4;

  final Ref _ref;
  bool _isRefreshing = false;
  DateTime? _lastRefresh;

  /// Refetches a show and saves it. Returns false on failure.
  ///
  /// Pass [notify] as false to leave the TV show lists alone.
  Future<bool> refreshShow(int showId, {bool notify = true}) async {
    try {
      _discard(tvShowDetailProvider(showId));
      final show = await _ref.read(tvShowDetailProvider(showId).future);
      for (final season in show.seasons) {
        _discard(seasonDetailProvider(
            (showId: showId, seasonNumber: season.seasonNumber)));
      }
      final airing = await _ref.read(showAiringProvider(showId).future);

      await _ref.read(libraryRepositoryProvider).updateTvShowInfo(
            showId,
            show.status,
            show.numberOfEpisodes,
            airing: airing,
          );
      if (notify) _notify();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Refreshes the library shows that may have changed, unless that was done
  /// recently.
  Future<void> refreshLibrary() async {
    if (_isRefreshing) return;
    final clock = _ref.read(clockProvider);
    final last = _lastRefresh;
    if (last != null && clock().difference(last) < _interval) return;

    _isRefreshing = true;
    try {
      final shows = await _ref.read(libraryRepositoryProvider).getTvShows();
      final stale = shows.where(_mayHaveChanged).toList();

      var succeeded = false;
      for (var i = 0; i < stale.length; i += _batchSize) {
        final results = await Future.wait(stale
            .skip(i)
            .take(_batchSize)
            .map((s) => refreshShow(s.tmdbId, notify: false)));
        succeeded = succeeded || results.contains(true);
      }

      // A run that got nothing can be retried right away.
      if (succeeded) {
        _lastRefresh = clock();
        _notify();
      }
    } catch (_) {
      // The library could not be read; try again next time.
    } finally {
      _isRefreshing = false;
    }
  }

  /// Drops a cached response so that the next read fetches it again.
  void _discard(ProviderBase<Object?> provider) {
    // In debug builds, invalidating an unused provider would first create it,
    // and so send a useless request.
    if (_ref.exists(provider)) _ref.invalidate(provider);
  }

  static bool _mayHaveChanged(LibraryItem show) {
    final aired = show.airedEpisodes;
    return !show.isEnded || aired == null || aired < (show.totalEpisodes ?? 0);
  }

  void _notify() => _ref.read(tvShowsRefreshProvider.notifier).state++;
}

/// Provider for the TV show refresher, one per app session.
final tvShowRefresherProvider = Provider<TvShowRefresher>((ref) {
  return TvShowRefresher(ref);
});

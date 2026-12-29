import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/data/models/library_item.dart';
import '../../library/presentation/library_providers.dart'
    show libraryRepositoryProvider, tvShowsRefreshProvider;
import '../data/airing.dart';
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

  /// When the library was last refreshed as a whole.
  DateTime? _lastRefresh;

  /// Ids of the shows that failed in the last run.
  Set<int> _failedIds = {};

  /// Refetches a show and saves it. Returns false on failure.
  ///
  /// Pass [notify] as false to leave the TV show lists alone.
  Future<bool> refreshShow(int showId, {bool notify = true}) async {
    try {
      _discard(tvShowDetailProvider(showId));
      final show = await _ref.read(tvShowDetailProvider(showId).future);
      final inspected = seasonToInspect(show, _ref.read(clockProvider)());
      // The inspected season is not always one the show lists.
      for (final number in {
        ...show.seasons.map((s) => s.seasonNumber),
        if (inspected != null) inspected,
      }) {
        _discard(seasonDetailProvider((showId: showId, seasonNumber: number)));
      }
      // showAiringProvider approximates without this season, which is not good
      // enough to save: let a failure to fetch it abort the refresh.
      if (inspected != null) {
        await _ref.read(seasonDetailProvider(
            (showId: showId, seasonNumber: inspected)).future);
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

  /// Refreshes the library shows that may have changed. If that was done
  /// recently, only retries those that failed.
  Future<void> refreshLibrary() async {
    if (_isRefreshing) return;
    final clock = _ref.read(clockProvider);
    final last = _lastRefresh;
    final isRecent = last != null && clock().difference(last) < _interval;
    if (isRecent && _failedIds.isEmpty) return;

    _isRefreshing = true;
    try {
      final shows = await _ref.read(libraryRepositoryProvider).getTvShows();
      final ids = shows
          .where((s) =>
              isRecent ? _failedIds.contains(s.tmdbId) : _mayHaveChanged(s))
          .map((s) => s.tmdbId)
          .toList();

      final failed = <int>{};
      for (var i = 0; i < ids.length; i += _batchSize) {
        await Future.wait(ids.skip(i).take(_batchSize).map((id) async {
          if (!await refreshShow(id, notify: false)) failed.add(id);
        }));
      }
      _failedIds = failed;

      // A run that got nothing can be retried right away.
      if (failed.length < ids.length) {
        // A retry must not put off the next refresh of the other shows.
        if (!isRecent) _lastRefresh = clock();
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

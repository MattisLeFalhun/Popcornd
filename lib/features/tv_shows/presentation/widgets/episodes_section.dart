import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/air_dates.dart';
import '../../data/airing.dart';
import '../../data/models/tv_show_detail.dart';
import '../tv_show_providers.dart';

/// Section that shows seasons and episodes for a TV show.
class EpisodesSection extends ConsumerWidget {
  const EpisodesSection({required this.showId, super.key});

  final int showId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showDetailAsync = ref.watch(tvShowDetailProvider(showId));
    final airingAsync = ref.watch(showAiringProvider(showId));
    final watchedEpisodesAsync = ref.watch(watchedEpisodesProvider(showId));

    const loading = Padding(
      padding: EdgeInsets.all(32),
      child: Center(child: CircularProgressIndicator()),
    );

    // After a failed refetch, keep showing what we had.
    return showDetailAsync.when(
      skipLoadingOnReload: true,
      skipError: true,
      data: (showDetail) {
        // Rendering before these are known would show unaired episodes as
        // unlocked, or watched ones as unwatched.
        if ((!airingAsync.hasValue && !airingAsync.hasError) ||
            (!watchedEpisodesAsync.hasValue &&
                !watchedEpisodesAsync.hasError)) {
          return loading;
        }
        final airing = airingAsync.valueOrNull;
        final watchedEpisodes = watchedEpisodesAsync.valueOrNull ?? {};
        final progress =
            showDetailProgress(showDetail, watchedEpisodes, airing);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Text(
                    'Episodes',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${progress.watched}/${progress.total}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey,
                        ),
                  ),
                ],
              ),
            ),
            ...showDetail.seasons.map((season) => _SeasonTile(
                  key: ValueKey(season.seasonNumber),
                  showId: showId,
                  season: season,
                  allSeasons: showDetail.seasons,
                  airing: seasonAiring(showDetail, airing),
                  watchedEpisodes: watchedEpisodes,
                )),
            const SizedBox(height: 16),
          ],
        );
      },
      loading: () => loading,
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Error loading episodes: $error'),
      ),
    );
  }
}

/// Tells the user that the episodes of a season to mark could not be loaded.
void _showLoadFailure(ScaffoldMessengerState messenger) {
  messenger.showSnackBar(const SnackBar(
    content: Text("Couldn't load episodes. Check your connection."),
  ));
}

/// The seasons before [seasonNumber] that have aired episodes left to watch,
/// specials excluded.
List<Season> _unwatchedSeasonsBefore(
  int seasonNumber,
  List<Season> seasons,
  Set<(int, int)> watched,
  AiringInfo? airing,
) {
  return seasons
      .where((s) =>
          s.seasonNumber > 0 &&
          s.seasonNumber < seasonNumber &&
          watchedAiredCount(watched, airing, seasonNumber: s.seasonNumber) <
              airedInSeason(s, airing))
      .toList();
}

/// Expandable tile for a season showing its episodes.
class _SeasonTile extends ConsumerStatefulWidget {
  const _SeasonTile({
    required this.showId,
    required this.season,
    required this.allSeasons,
    required this.airing,
    required this.watchedEpisodes,
    super.key,
  });

  final int showId;
  final Season season;
  final List<Season> allSeasons;
  final AiringInfo? airing;
  final Set<(int, int)> watchedEpisodes;

  @override
  ConsumerState<_SeasonTile> createState() => _SeasonTileState();
}

class _SeasonTileState extends ConsumerState<_SeasonTile> {
  bool _isExpanded = false;

  Future<void> _toggleSeason({required bool allWatched}) async {
    // Read everything up front: the screen may be left during an await.
    final notifier = ref.read(episodeWatchNotifierProvider);
    final messenger = ScaffoldMessenger.of(context);
    final showId = widget.showId;
    final seasonNumber = widget.season.seasonNumber;
    final airing = widget.airing;

    if (allWatched) {
      // Just unmark this season
      await notifier.markSeasonUnwatched(showId, seasonNumber);
      return;
    }

    final previous = _unwatchedSeasonsBefore(
      seasonNumber,
      widget.allSeasons,
      widget.watchedEpisodes,
      airing,
    );
    var markPrevious = false;
    if (previous.isNotEmpty) {
      markPrevious = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Mark previous seasons?'),
              content: Text(
                'You have ${previous.length} '
                'season${previous.length > 1 ? 's' : ''} '
                'with unwatched episodes before this one. '
                'Mark them as watched too?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('No, just this season'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Yes, mark all'),
                ),
              ],
            ),
          ) ??
          false;
    }

    var allLoaded = true;
    for (final number in [
      if (markPrevious) ...previous.map((s) => s.seasonNumber),
      seasonNumber,
    ]) {
      final loaded = await notifier.markAiredEpisodes(showId, number, airing);
      allLoaded = allLoaded && loaded;
    }
    if (!allLoaded) _showLoadFailure(messenger);
  }

  @override
  Widget build(BuildContext context) {
    final season = widget.season;
    final now = ref.watch(clockProvider)();
    final aired = airedInSeason(season, widget.airing);
    final watched = watchedAiredCount(
      widget.watchedEpisodes,
      widget.airing,
      seasonNumber: season.seasonNumber,
    );
    final hasAired = aired > 0;
    final allWatched = hasAired && watched >= aired;

    final String subtitle;
    if (!hasAired) {
      subtitle = isFutureAirDate(season.airDate, now)
          ? 'Coming ${formatAirDate(parseAirDate(season.airDate)!)}'
          : '${season.episodeCount} episodes';
    } else if (aired < season.episodeCount) {
      subtitle = '$watched/$aired aired · ${season.episodeCount} episodes';
    } else {
      subtitle = '$watched/${season.episodeCount} episodes';
    }

    return Column(
      children: [
        ListTile(
          textColor: hasAired ? null : Colors.grey,
          leading: hasAired
              ? GestureDetector(
                  onTap: () => _toggleSeason(allWatched: allWatched),
                  child: Icon(
                    allWatched
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: allWatched ? Colors.green : Colors.grey,
                    size: 28,
                  ),
                )
              : const Icon(Icons.lock_outline, color: Colors.grey, size: 28),
          title: Text(widget.season.name),
          subtitle: Text(subtitle),
          trailing: Icon(
            _isExpanded ? Icons.expand_less : Icons.expand_more,
          ),
          onTap: () {
            setState(() {
              _isExpanded = !_isExpanded;
            });
          },
        ),
        if (_isExpanded)
          _SeasonEpisodes(
            showId: widget.showId,
            seasonNumber: widget.season.seasonNumber,
            allSeasons: widget.allSeasons,
            airing: widget.airing,
            seasonHasAired: hasAired,
            watchedEpisodes: widget.watchedEpisodes,
          ),
      ],
    );
  }
}

/// List of episodes for an expanded season.
class _SeasonEpisodes extends ConsumerWidget {
  const _SeasonEpisodes({
    required this.showId,
    required this.seasonNumber,
    required this.allSeasons,
    required this.airing,
    required this.seasonHasAired,
    required this.watchedEpisodes,
  });

  final int showId;
  final int seasonNumber;
  final List<Season> allSeasons;
  final AiringInfo? airing;

  /// Whether any episode of the season has aired.
  final bool seasonHasAired;
  final Set<(int, int)> watchedEpisodes;

  Future<void> _toggleEpisode(
    BuildContext context,
    WidgetRef ref,
    Season season,
    Episode episode, {
    required bool isWatched,
  }) async {
    // Read everything up front: the screen may be left during an await.
    final notifier = ref.read(episodeWatchNotifierProvider);
    final messenger = ScaffoldMessenger.of(context);
    final now = ref.read(clockProvider)();

    if (isWatched) {
      // Just unmark this episode
      await notifier.toggleEpisode(
        showId,
        seasonNumber,
        episode.episodeNumber,
        false,
      );
      return;
    }

    final previous = _unwatchedSeasonsBefore(
      seasonNumber,
      allSeasons,
      watchedEpisodes,
      airing,
    );
    final earlierHere = episodesToMark(
      season,
      watchedEpisodes,
      airing,
      now,
      before: episode.episodeNumber,
    ).length;

    var markPrevious = false;
    if (previous.isNotEmpty || earlierHere > 0) {
      var total = earlierHere;
      for (final s in previous) {
        total += airedInSeason(s, airing) -
            watchedAiredCount(watchedEpisodes, airing,
                seasonNumber: s.seasonNumber);
      }
      final episodesText = 'episode${total > 1 ? 's' : ''}';
      final seasonsText = 'season${previous.length > 1 ? 's' : ''}';

      final String message;
      if (previous.isNotEmpty && earlierHere > 0) {
        message = 'You have $total unwatched $episodesText across '
            '${previous.length} previous $seasonsText and earlier in this '
            'season. Mark them as watched too?';
      } else if (previous.isNotEmpty) {
        message = 'You have $total unwatched $episodesText in '
            '${previous.length} previous $seasonsText. '
            'Mark them as watched too?';
      } else {
        message = 'You have $total unwatched $episodesText earlier in this '
            'season. Mark them as watched too?';
      }

      markPrevious = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Mark previous episodes?'),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('No, just this one'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Yes, mark all'),
                ),
              ],
            ),
          ) ??
          false;
    }

    var allLoaded = true;
    if (markPrevious) {
      for (final s in previous) {
        final loaded =
            await notifier.markAiredEpisodes(showId, s.seasonNumber, airing);
        allLoaded = allLoaded && loaded;
      }
      final loaded = await notifier.markAiredEpisodes(
        showId,
        seasonNumber,
        airing,
        before: episode.episodeNumber,
      );
      allLoaded = allLoaded && loaded;
    }
    // Marked on its own: an undated episode is not covered by bulk marking.
    await notifier.toggleEpisode(
      showId,
      seasonNumber,
      episode.episodeNumber,
      true,
      runtime: episode.runtime,
    );
    if (!allLoaded) _showLoadFailure(messenger);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonDetailAsync = ref.watch(
      seasonDetailProvider((showId: showId, seasonNumber: seasonNumber)),
    );
    final now = ref.watch(clockProvider)();

    return seasonDetailAsync.when(
      skipLoadingOnReload: true,
      skipError: true,
      data: (season) {
        return Column(
          children: season.episodes.map((episode) {
            final isWatched = watchedEpisodes.contains(
              (seasonNumber, episode.episodeNumber),
            );
            final isFuture = isFutureAirDate(episode.airDate, now);
            // TMDb often has no dates yet for the episodes of a coming season.
            final isLocked = isFuture ||
                (!seasonHasAired && parseAirDate(episode.airDate) == null);

            return ListTile(
              contentPadding: const EdgeInsets.only(left: 72, right: 16),
              leading: isLocked && !isWatched
                  ? const Icon(Icons.lock_outline, color: Colors.grey, size: 24)
                  : GestureDetector(
                      onTap: () => _toggleEpisode(
                        context,
                        ref,
                        season,
                        episode,
                        isWatched: isWatched,
                      ),
                      child: Icon(
                        isWatched
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: isWatched ? Colors.green : Colors.grey,
                        size: 24,
                      ),
                    ),
              title: Text('E${episode.episodeNumber}: ${episode.name}'),
              subtitle: isFuture
                  ? Text(formatAirDate(parseAirDate(episode.airDate)!))
                  : episode.runtime != null
                      ? Text('${episode.runtime} min')
                      : null,
            );
          }).toList(),
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Error: $error'),
      ),
    );
  }
}

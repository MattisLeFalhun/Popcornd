import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/tmdb_config.dart';
import '../../../shared/widgets/tv_progress_bar.dart';
import '../../library/presentation/library_providers.dart';
import '../../search/data/models/media_result.dart';
import '../../tv_shows/data/models/tv_show_detail.dart';
import '../../tv_shows/presentation/tv_show_providers.dart';

/// Detail screen for a movie or TV show, showing poster, title, overview,
/// and an "Add/Remove" button for the user's library.
/// For TV shows in the library, also shows seasons and episodes.
class MediaDetailScreen extends ConsumerWidget {
  const MediaDetailScreen({required this.media, super.key});

  final MediaResult media;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posterUrl = TmdbConfig.posterUrl(media.posterPath);
    final isMovie = media.mediaType == MediaType.movie;

    // Check if this item is already in the library
    final isInLibraryAsync = ref.watch(
      isInLibraryProvider((tmdbId: media.id, mediaType: media.mediaType)),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(media.title),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Poster image
            if (posterUrl != null)
              AspectRatio(
                aspectRatio: 2 / 3,
                child: CachedNetworkImage(
                  imageUrl: posterUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => const ColoredBox(
                    color: Colors.black26,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (context, url, error) => const ColoredBox(
                    color: Colors.black26,
                    child: Center(
                      child: Icon(Icons.image_not_supported_outlined,
                          color: Colors.white38, size: 48),
                    ),
                  ),
                ),
              )
            else
              const AspectRatio(
                aspectRatio: 2 / 3,
                child: ColoredBox(
                  color: Colors.black26,
                  child: Center(
                    child: Icon(Icons.image_not_supported_outlined,
                        color: Colors.white38, size: 48),
                  ),
                ),
              ),

            // Progress bar for TV shows in library
            if (!isMovie)
              isInLibraryAsync.when(
                data: (isInLibrary) => isInLibrary
                    ? _TvShowProgressBar(showId: media.id)
                    : const SizedBox.shrink(),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),

            // Action buttons - directly under the image
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                width: double.infinity,
                child: isMovie
                    ? _MovieButtons(media: media)
                    : isInLibraryAsync.when(
                        data: (isInLibrary) => isInLibrary
                            ? _RemoveButton(media: media, isMovie: false)
                            : _AddButton(media: media, isMovie: false),
                        loading: () => const FilledButton(
                          onPressed: null,
                          child: SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        error: (_, __) => _AddButton(media: media, isMovie: false),
                      ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title and year
                  Text(
                    media.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _MediaTypeBadge(isMovie: isMovie),
                      if (media.year != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${media.year}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Colors.grey,
                              ),
                        ),
                      ],
                      if (media.voteAverage > 0) ...[
                        const SizedBox(width: 12),
                        const Icon(Icons.star, color: Colors.amber, size: 18),
                        const SizedBox(width: 4),
                        Text(
                          media.voteAverage.toStringAsFixed(1),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Overview
                  Text(
                    'Overview',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    media.overview.isNotEmpty
                        ? media.overview
                        : 'No overview available.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),

            // Episodes section for TV shows in library
            if (!isMovie)
              isInLibraryAsync.when(
                data: (isInLibrary) => isInLibrary
                    ? _EpisodesSection(showId: media.id)
                    : const SizedBox.shrink(),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: isMovie ? 0 : 1,
        onDestinationSelected: (index) {
          final routes = ['/movies', '/tv-shows', '/search', '/profile'];
          context.go(routes[index]);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.movie_outlined),
            label: 'Movies',
          ),
          NavigationDestination(
            icon: Icon(Icons.live_tv_outlined),
            label: 'TV Shows',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// Section that shows seasons and episodes for a TV show.
class _EpisodesSection extends ConsumerWidget {
  const _EpisodesSection({required this.showId});

  final int showId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showDetailAsync = ref.watch(tvShowDetailProvider(showId));
    final watchedEpisodesAsync = ref.watch(watchedEpisodesProvider(showId));

    return showDetailAsync.when(
      data: (showDetail) {
        final watchedEpisodes = watchedEpisodesAsync.valueOrNull ?? {};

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
                    '${watchedEpisodes.length}/${showDetail.numberOfEpisodes}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey,
                        ),
                  ),
                ],
              ),
            ),
            ...showDetail.seasons.map((season) => _SeasonTile(
                  showId: showId,
                  season: season,
                  allSeasons: showDetail.seasons,
                  watchedEpisodes: watchedEpisodes,
                )),
            const SizedBox(height: 16),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Error loading episodes: $error'),
      ),
    );
  }
}

/// Expandable tile for a season showing its episodes.
class _SeasonTile extends ConsumerStatefulWidget {
  const _SeasonTile({
    required this.showId,
    required this.season,
    required this.allSeasons,
    required this.watchedEpisodes,
  });

  final int showId;
  final Season season;
  final List<Season> allSeasons;
  final Set<(int, int)> watchedEpisodes;

  @override
  ConsumerState<_SeasonTile> createState() => _SeasonTileState();
}

class _SeasonTileState extends ConsumerState<_SeasonTile> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    // Count watched episodes in this season
    final watchedInSeason = widget.watchedEpisodes
        .where((e) => e.$1 == widget.season.seasonNumber)
        .length;
    final allWatched = watchedInSeason == widget.season.episodeCount &&
        widget.season.episodeCount > 0;

    return Column(
      children: [
        ListTile(
          leading: GestureDetector(
            onTap: () async {
              final notifier = ref.read(episodeWatchNotifierProvider);

              if (allWatched) {
                // Just unmark this season
                await notifier.markSeasonUnwatched(
                  widget.showId,
                  widget.season.seasonNumber,
                );
              } else {
                // Check for unwatched previous seasons
                final unwatchedPreviousSeasons = <Season>[];
                for (final s in widget.allSeasons) {
                  if (s.seasonNumber < widget.season.seasonNumber &&
                      s.seasonNumber > 0) {
                    // Check if this season is fully watched
                    final watchedInSeason = widget.watchedEpisodes
                        .where((e) => e.$1 == s.seasonNumber)
                        .length;
                    if (watchedInSeason < s.episodeCount) {
                      unwatchedPreviousSeasons.add(s);
                    }
                  }
                }

                if (unwatchedPreviousSeasons.isNotEmpty && context.mounted) {
                  final markPrevious = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Mark previous seasons?'),
                      content: Text(
                        'You have ${unwatchedPreviousSeasons.length} '
                        'season${unwatchedPreviousSeasons.length > 1 ? 's' : ''} '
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
                  );

                  if (markPrevious == true) {
                    // Mark all previous seasons + this one
                    for (final s in unwatchedPreviousSeasons) {
                      final detail = await ref.read(
                        seasonDetailProvider((
                          showId: widget.showId,
                          seasonNumber: s.seasonNumber,
                        )).future,
                      );
                      final episodeNumbers = detail.episodes
                          .map((e) => e.episodeNumber)
                          .toList();
                      final runtimes = {
                        for (final e in detail.episodes)
                          e.episodeNumber: e.runtime,
                      };
                      await notifier.markSeasonWatched(
                        widget.showId,
                        s.seasonNumber,
                        episodeNumbers,
                        runtimes: runtimes,
                      );
                    }
                  }
                }

                // Mark this season
                final detail = await ref.read(
                  seasonDetailProvider((
                    showId: widget.showId,
                    seasonNumber: widget.season.seasonNumber,
                  )).future,
                );
                final episodeNumbers = detail.episodes
                    .map((e) => e.episodeNumber)
                    .toList();
                final runtimes = {
                  for (final e in detail.episodes)
                    e.episodeNumber: e.runtime,
                };
                await notifier.markSeasonWatched(
                  widget.showId,
                  widget.season.seasonNumber,
                  episodeNumbers,
                  runtimes: runtimes,
                );
              }
            },
            child: Icon(
              allWatched ? Icons.check_circle : Icons.radio_button_unchecked,
              color: allWatched ? Colors.green : Colors.grey,
              size: 28,
            ),
          ),
          title: Text(widget.season.name),
          subtitle: Text('$watchedInSeason/${widget.season.episodeCount} episodes'),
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
    required this.watchedEpisodes,
  });

  final int showId;
  final int seasonNumber;
  final List<Season> allSeasons;
  final Set<(int, int)> watchedEpisodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonDetailAsync = ref.watch(
      seasonDetailProvider((showId: showId, seasonNumber: seasonNumber)),
    );

    return seasonDetailAsync.when(
      data: (season) {
        return Column(
          children: season.episodes.map((episode) {
            final isWatched = watchedEpisodes.contains(
              (seasonNumber, episode.episodeNumber),
            );

            return ListTile(
              contentPadding: const EdgeInsets.only(left: 72, right: 16),
              leading: GestureDetector(
                onTap: () async {
                  final notifier = ref.read(episodeWatchNotifierProvider);

                  if (isWatched) {
                    // Just unmark this episode
                    await notifier.toggleEpisode(
                      showId,
                      seasonNumber,
                      episode.episodeNumber,
                      false,
                    );
                  } else {
                    // Check for unwatched episodes in previous seasons AND in this season
                    final unwatchedPreviousSeasons = <Season>[];
                    for (final s in allSeasons) {
                      if (s.seasonNumber > 0 && s.seasonNumber < seasonNumber) {
                        // Check if this season has any unwatched episodes
                        final watchedInSeason = watchedEpisodes
                            .where((e) => e.$1 == s.seasonNumber)
                            .length;
                        if (watchedInSeason < s.episodeCount) {
                          unwatchedPreviousSeasons.add(s);
                        }
                      }
                    }

                    // Check for unwatched previous episodes in this season
                    final unwatchedInThisSeason = <int>[];
                    for (int i = 1; i < episode.episodeNumber; i++) {
                      if (!watchedEpisodes.contains((seasonNumber, i))) {
                        unwatchedInThisSeason.add(i);
                      }
                    }

                    final hasUnwatchedPrevious = unwatchedPreviousSeasons.isNotEmpty ||
                        unwatchedInThisSeason.isNotEmpty;

                    if (hasUnwatchedPrevious && context.mounted) {
                      // Count total unwatched episodes
                      int totalUnwatched = unwatchedInThisSeason.length;
                      for (final s in unwatchedPreviousSeasons) {
                        final watchedInSeason = watchedEpisodes
                            .where((e) => e.$1 == s.seasonNumber)
                            .length;
                        totalUnwatched += s.episodeCount - watchedInSeason;
                      }

                      // Build message
                      String message;
                      if (unwatchedPreviousSeasons.isNotEmpty && unwatchedInThisSeason.isNotEmpty) {
                        message = 'You have $totalUnwatched unwatched episodes '
                            'across ${unwatchedPreviousSeasons.length} previous '
                            'season${unwatchedPreviousSeasons.length > 1 ? 's' : ''} '
                            'and earlier in this season. Mark them as watched too?';
                      } else if (unwatchedPreviousSeasons.isNotEmpty) {
                        message = 'You have $totalUnwatched unwatched episodes '
                            'in ${unwatchedPreviousSeasons.length} previous '
                            'season${unwatchedPreviousSeasons.length > 1 ? 's' : ''}. '
                            'Mark them as watched too?';
                      } else {
                        message = 'You have ${unwatchedInThisSeason.length} unwatched '
                            'episode${unwatchedInThisSeason.length > 1 ? 's' : ''} '
                            'earlier in this season. Mark them as watched too?';
                      }

                      final markPrevious = await showDialog<bool>(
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
                      );

                      if (markPrevious == true) {
                        // Mark all previous seasons
                        for (final s in unwatchedPreviousSeasons) {
                          final detail = await ref.read(
                            seasonDetailProvider((
                              showId: showId,
                              seasonNumber: s.seasonNumber,
                            )).future,
                          );
                          final episodeNumbers = detail.episodes
                              .map((e) => e.episodeNumber)
                              .toList();
                          final runtimes = {
                            for (final e in detail.episodes)
                              e.episodeNumber: e.runtime,
                          };
                          await notifier.markSeasonWatched(
                            showId,
                            s.seasonNumber,
                            episodeNumbers,
                            runtimes: runtimes,
                          );
                        }

                        // Mark all previous episodes in this season + this one
                        final allEpisodesThisSeason = [
                          ...unwatchedInThisSeason,
                          episode.episodeNumber,
                        ];
                        final runtimes = {
                          for (final e in season.episodes)
                            e.episodeNumber: e.runtime,
                        };
                        await notifier.markSeasonWatched(
                          showId,
                          seasonNumber,
                          allEpisodesThisSeason,
                          runtimes: runtimes,
                        );
                      } else {
                        // Just mark this episode
                        await notifier.toggleEpisode(
                          showId,
                          seasonNumber,
                          episode.episodeNumber,
                          true,
                          runtime: episode.runtime,
                        );
                      }
                    } else {
                      // No previous unwatched episodes, just mark this one
                      await notifier.toggleEpisode(
                        showId,
                        seasonNumber,
                        episode.episodeNumber,
                        true,
                        runtime: episode.runtime,
                      );
                    }
                  }
                },
                child: Icon(
                  isWatched ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: isWatched ? Colors.green : Colors.grey,
                  size: 24,
                ),
              ),
              title: Text('E${episode.episodeNumber}: ${episode.name}'),
              subtitle: episode.runtime != null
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

/// Buttons for movies: Add to list -> Mark as watched -> Remove
class _MovieButtons extends ConsumerWidget {
  const _MovieButtons({required this.media});

  final MediaResult media;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final libraryItemAsync = ref.watch(
      libraryItemProvider((tmdbId: media.id, mediaType: MediaType.movie)),
    );

    return libraryItemAsync.when(
      data: (item) {
        if (item == null) {
          // Not in library - show "Add to my list"
          return FilledButton.icon(
            onPressed: () async {
              final notifier = ref.read(libraryNotifierProvider);
              await notifier.addToLibrary(media);
            },
            icon: const Icon(Icons.add),
            label: const Text('Add to my list'),
          );
        } else if (!item.isWatched) {
          // In library but not watched - show "Mark as watched" + remove
          return Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    final notifier = ref.read(libraryNotifierProvider);
                    await notifier.markMovieAsWatched(media.id);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Mark as watched'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final notifier = ref.read(libraryNotifierProvider);
                    await notifier.removeFromLibrary(media.id, media.mediaType);
                  },
                  icon: const Icon(Icons.remove),
                  label: const Text('Remove from list'),
                ),
              ),
            ],
          );
        } else {
          // Watched - show "Watched" indicator + unwatch + remove options
          return Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, color: Colors.green),
                    SizedBox(width: 8),
                    Text(
                      'Watched',
                      style: TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final notifier = ref.read(libraryNotifierProvider);
                        await notifier.markMovieAsUnwatched(media.id);
                      },
                      child: const Text('Mark unwatched'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final notifier = ref.read(libraryNotifierProvider);
                        await notifier.removeFromLibrary(media.id, media.mediaType);
                      },
                      child: const Text('Remove'),
                    ),
                  ),
                ],
              ),
            ],
          );
        }
      },
      loading: () => const FilledButton(
        onPressed: null,
        child: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (_, __) => FilledButton.icon(
        onPressed: () async {
          final notifier = ref.read(libraryNotifierProvider);
          await notifier.addToLibrary(media);
        },
        icon: const Icon(Icons.add),
        label: const Text('Add to my list'),
      ),
    );
  }
}

class _AddButton extends ConsumerWidget {
  const _AddButton({required this.media, required this.isMovie});

  final MediaResult media;
  final bool isMovie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FilledButton.icon(
      onPressed: () async {
        final notifier = ref.read(libraryNotifierProvider);
        await notifier.addToLibrary(media);
      },
      icon: const Icon(Icons.add),
      label: Text('Add this ${isMovie ? "Movie" : "Show"}'),
    );
  }
}

class _RemoveButton extends ConsumerWidget {
  const _RemoveButton({required this.media, required this.isMovie});

  final MediaResult media;
  final bool isMovie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      onPressed: () async {
        final notifier = ref.read(libraryNotifierProvider);
        await notifier.removeFromLibrary(media.id, media.mediaType);
      },
      icon: const Icon(Icons.remove),
      label: Text('Remove this ${isMovie ? "Movie" : "Show"}'),
    );
  }
}

class _MediaTypeBadge extends StatelessWidget {
  const _MediaTypeBadge({required this.isMovie});

  final bool isMovie;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isMovie ? Colors.blue : Colors.purple,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        isMovie ? 'MOVIE' : 'TV SHOW',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Progress bar for a TV show on the detail screen.
class _TvShowProgressBar extends ConsumerWidget {
  const _TvShowProgressBar({required this.showId});

  final int showId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showDetailAsync = ref.watch(tvShowDetailProvider(showId));
    final watchedCountAsync = ref.watch(watchedCountProvider(showId));

    return showDetailAsync.when(
      data: (showDetail) {
        final watchedCount = watchedCountAsync.valueOrNull ?? 0;
        final totalCount = showDetail.numberOfEpisodes;
        final isEnded = showDetail.isEnded;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: TvProgressBar(
            watchedCount: watchedCount,
            totalCount: totalCount,
            isEnded: isEnded,
            height: 6.0,
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}

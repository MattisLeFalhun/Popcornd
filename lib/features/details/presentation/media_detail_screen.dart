import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/tmdb_config.dart';
import '../../../shared/widgets/tv_progress_bar.dart';
import '../../library/presentation/library_providers.dart';
import '../../search/data/models/media_result.dart';
import '../../tv_shows/data/airing.dart';
import '../../tv_shows/presentation/tv_show_providers.dart';
import '../../tv_shows/presentation/tv_show_refresher.dart';
import '../../tv_shows/presentation/widgets/episodes_section.dart';

/// Detail screen for a movie or TV show, showing poster, title, overview,
/// and an "Add/Remove" button for the user's library.
/// For TV shows in the library, also shows seasons and episodes.
class MediaDetailScreen extends ConsumerStatefulWidget {
  const MediaDetailScreen({required this.media, super.key});

  final MediaResult media;

  @override
  ConsumerState<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends ConsumerState<MediaDetailScreen> {
  MediaResult get media => widget.media;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshShow());
  }

  /// Once per visit, brings a TV show of the library up to date with TMDb.
  Future<void> _refreshShow() async {
    if (!mounted || media.mediaType != MediaType.tvShow) return;
    final isInLibrary = await ref.read(
      isInLibraryProvider((tmdbId: media.id, mediaType: media.mediaType))
          .future,
    );
    if (!mounted || !isInLibrary) return;
    await ref.read(tvShowRefresherProvider).refreshShow(media.id);
  }

  @override
  Widget build(BuildContext context) {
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
                skipLoadingOnReload: true,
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
                        skipLoadingOnReload: true,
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
                skipLoadingOnReload: true,
                data: (isInLibrary) => isInLibrary
                    ? EpisodesSection(showId: media.id)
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
    final airingAsync = ref.watch(showAiringProvider(showId));
    final watchedEpisodesAsync = ref.watch(watchedEpisodesProvider(showId));

    return showDetailAsync.when(
      skipLoadingOnReload: true,
      skipError: true,
      data: (showDetail) {
        if (!airingAsync.hasValue && !airingAsync.hasError) {
          return const SizedBox.shrink();
        }
        final airing = airingAsync.valueOrNull;
        final watchedCount = watchedAiredCount(
            watchedEpisodesAsync.valueOrNull ?? {}, airing);
        final category = categorizeShow(
          watchedAired: watchedCount,
          airedEpisodes: airing?.airedEpisodes,
          totalEpisodes: showDetail.numberOfEpisodes,
          isEnded: showDetail.isEnded,
        );

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: TvProgressBar(
            watchedCount: watchedCount,
            totalCount: airing?.airedEpisodes ?? showDetail.numberOfEpisodes,
            isEnded: category == TvShowCategory.completed,
            height: 6.0,
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}

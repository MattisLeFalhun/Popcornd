import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/media_grid_section.dart';
import '../../../shared/widgets/media_poster_card.dart';
import '../../library/data/models/library_item.dart';
import '../../library/presentation/library_providers.dart';

/// Movies tab showing the user's saved movies from their library,
/// organized into sections: To Watch and Watched.
class MoviesScreen extends ConsumerWidget {
  const MoviesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moviesAsync = ref.watch(moviesLibraryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Movies')),
      body: moviesAsync.when(
        // A reload must not reset the scroll position.
        skipLoadingOnReload: true,
        data: (movies) {
          final toWatch = movies.where((m) => !m.isWatched).toList();
          final watched = movies.where((m) => m.isWatched).toList();

          if (toWatch.isEmpty && watched.isEmpty) {
            return const _EmptyState();
          }

          return CustomScrollView(
            slivers: [
              const SliverPadding(padding: EdgeInsets.only(top: 16)),
              if (toWatch.isNotEmpty)
                _MovieSection(
                  title: 'To Watch',
                  color: Colors.blue,
                  movies: toWatch,
                ),
              if (watched.isNotEmpty)
                _MovieSection(
                  title: 'Watched',
                  color: Colors.green,
                  movies: watched,
                ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error loading movies: $error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

/// A section of movies with a colored header.
class _MovieSection extends StatelessWidget {
  const _MovieSection({
    required this.title,
    required this.color,
    required this.movies,
  });

  final String title;
  final Color color;
  final List<LibraryItem> movies;

  @override
  Widget build(BuildContext context) {
    return MediaGridSection(
      title: title,
      color: color,
      itemCount: movies.length,
      itemBuilder: (context, index) {
        final mediaResult = movies[index].toMediaResult();
        return MediaPosterCard(
          result: mediaResult,
          onTap: () => context.push('/detail', extra: mediaResult),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.movie_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'No movies yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Search for movies and add them to your library to see them here.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

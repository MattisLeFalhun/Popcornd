import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/media_poster_card.dart';
import '../../../shared/widgets/tv_progress_bar.dart';
import '../../library/data/models/library_item.dart';
import '../../library/presentation/library_providers.dart';
import 'tv_show_providers.dart';

/// TV Shows tab showing the user's saved TV shows from their library.
class TvShowsScreen extends ConsumerWidget {
  const TvShowsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tvShowsAsync = ref.watch(tvShowsLibraryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My TV Shows')),
      body: tvShowsAsync.when(
        data: (tvShows) {
          if (tvShows.isEmpty) {
            return const _EmptyState();
          }

          return GridView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: tvShows.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 0.50,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              final item = tvShows[index];
              final mediaResult = item.toMediaResult();
              return _TvShowCard(
                item: item,
                onTap: () {
                  context.push('/detail', extra: mediaResult);
                },
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Error loading TV shows: $error',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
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
              Icons.tv_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              'No TV shows yet',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Search for TV shows and add them to your library to see them here.',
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

/// A TV show card with poster and progress bar.
class _TvShowCard extends ConsumerWidget {
  const _TvShowCard({
    required this.item,
    required this.onTap,
  });

  final LibraryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final watchedCountAsync = ref.watch(watchedCountProvider(item.tmdbId));
    final watchedCount = watchedCountAsync.valueOrNull ?? 0;
    final totalCount = item.totalEpisodes ?? 0;
    final isEnded = item.isEnded;

    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: MediaPosterCard(
              result: item.toMediaResult(),
              onTap: onTap,
            ),
          ),
          const SizedBox(height: 4),
          TvProgressBar(
            watchedCount: watchedCount,
            totalCount: totalCount,
            isEnded: isEnded,
          ),
        ],
      ),
    );
  }
}

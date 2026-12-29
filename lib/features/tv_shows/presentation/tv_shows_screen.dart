import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/media_poster_card.dart';
import '../../../shared/widgets/tv_progress_bar.dart';
import '../../library/data/models/library_item.dart';
import 'tv_show_providers.dart';

/// TV Shows tab showing the user's saved TV shows from their library,
/// organized into sections: Watching, Up to Date, and Completed.
class TvShowsScreen extends ConsumerWidget {
  const TvShowsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categorizedAsync = ref.watch(categorizedTvShowsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My TV Shows')),
      body: categorizedAsync.when(
        // Background refreshes must not flash the spinner.
        skipLoadingOnReload: true,
        data: (categorized) {
          final watching = categorized[TvShowCategory.watching] ?? [];
          final upToDate = categorized[TvShowCategory.upToDate] ?? [];
          final completed = categorized[TvShowCategory.completed] ?? [];

          if (watching.isEmpty && upToDate.isEmpty && completed.isEmpty) {
            return const _EmptyState();
          }

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              if (watching.isNotEmpty)
                _TvShowSection(
                  title: 'Watching',
                  color: Colors.orange,
                  shows: watching,
                ),
              if (upToDate.isNotEmpty)
                _TvShowSection(
                  title: 'Up to Date',
                  color: Colors.green,
                  shows: upToDate,
                ),
              if (completed.isNotEmpty)
                _TvShowSection(
                  title: 'Completed',
                  color: Colors.purple,
                  shows: completed,
                ),
            ],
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

/// A section of TV shows with a colored header.
class _TvShowSection extends StatelessWidget {
  const _TvShowSection({
    required this.title,
    required this.color,
    required this.shows,
  });

  final String title;
  final Color color;
  final List<CategorizedTvShow> shows;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(width: 8),
              Text(
                '${shows.length}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.grey,
                    ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: shows.length,
            itemBuilder: (context, index) {
              final show = shows[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SizedBox(
                  width: 120,
                  child: _TvShowCard(
                    item: show.item,
                    watchedCount: show.watchedCount,
                    totalCount: show.totalCount,
                    category: show.category,
                    onTap: () {
                      context.push('/detail', extra: show.item.toMediaResult());
                    },
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// A TV show card with poster and progress bar.
class _TvShowCard extends StatelessWidget {
  const _TvShowCard({
    required this.item,
    required this.watchedCount,
    required this.totalCount,
    required this.category,
    required this.onTap,
  });

  final LibraryItem item;
  final int watchedCount;
  final int totalCount;
  final TvShowCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MediaPosterCard(
      result: item.toMediaResult(),
      onTap: onTap,
      bottomOverlay: TvProgressBar(
        watchedCount: watchedCount,
        totalCount: totalCount,
        isEnded: category == TvShowCategory.completed,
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../library/presentation/library_providers.dart';
import '../../tv_shows/presentation/tv_show_providers.dart';

/// Provider for total watched movies runtime.
final totalMoviesRuntimeProvider = FutureProvider<int>((ref) async {
  ref.watch(libraryRefreshProvider);
  final repository = ref.watch(libraryRepositoryProvider);
  return repository.getTotalWatchedMoviesRuntime();
});

/// Provider for total watched TV episodes runtime.
final totalTvRuntimeProvider = FutureProvider<int>((ref) async {
  ref.watch(episodeWatchRefreshProvider);
  final repository = ref.watch(episodeWatchRepositoryProvider);
  return repository.getTotalWatchedRuntime();
});

/// Provider for total watched episodes count.
final totalEpisodesWatchedProvider = FutureProvider<int>((ref) async {
  ref.watch(episodeWatchRefreshProvider);
  final repository = ref.watch(episodeWatchRepositoryProvider);
  return repository.getTotalWatchedEpisodes();
});

/// Provider for watched movies count.
final watchedMoviesCountProvider = FutureProvider<int>((ref) async {
  ref.watch(libraryRefreshProvider);
  final movies = await ref.watch(moviesLibraryProvider.future);
  return movies.where((m) => m.isWatched).length;
});

/// Profile tab showing watch statistics.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _WatchTimeCard(
            title: 'TV Shows',
            icon: Icons.live_tv,
            color: Colors.purple,
            isMovie: false,
          ),
          SizedBox(height: 16),
          _WatchTimeCard(
            title: 'Movies',
            icon: Icons.movie,
            color: Colors.blue,
            isMovie: true,
          ),
        ],
      ),
    );
  }
}

class _WatchTimeCard extends ConsumerWidget {
  const _WatchTimeCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.isMovie,
  });

  final String title;
  final IconData icon;
  final Color color;
  final bool isMovie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runtimeAsync = isMovie
        ? ref.watch(totalMoviesRuntimeProvider)
        : ref.watch(totalTvRuntimeProvider);
    final countAsync = isMovie
        ? ref.watch(watchedMoviesCountProvider)
        : ref.watch(totalEpisodesWatchedProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 28),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            runtimeAsync.when(
              data: (runtime) {
                final formatted = _formatDuration(runtime);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total watch time',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatted,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                    ),
                  ],
                );
              },
              loading: () => const SizedBox(
                height: 40,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const Text('Error loading data'),
            ),
            const SizedBox(height: 12),
            countAsync.when(
              data: (count) {
                final label = isMovie
                    ? '$count movie${count == 1 ? '' : 's'} watched'
                    : '$count episode${count == 1 ? '' : 's'} watched';
                return Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey,
                      ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int totalMinutes) {
    if (totalMinutes == 0) {
      return '0 minutes';
    }

    final months = totalMinutes ~/ (30 * 24 * 60);
    final days = (totalMinutes % (30 * 24 * 60)) ~/ (24 * 60);
    final hours = (totalMinutes % (24 * 60)) ~/ 60;
    final minutes = totalMinutes % 60;

    final parts = <String>[];

    if (months > 0) {
      parts.add('$months month${months == 1 ? '' : 's'}');
    }
    if (days > 0) {
      parts.add('$days day${days == 1 ? '' : 's'}');
    }
    if (hours > 0) {
      parts.add('$hours hour${hours == 1 ? '' : 's'}');
    }
    if (minutes > 0 && months == 0) {
      // Only show minutes if we don't have months
      parts.add('$minutes min');
    }

    if (parts.isEmpty) {
      return '0 minutes';
    }

    return parts.join(', ');
  }
}

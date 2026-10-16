import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/tmdb_config.dart';
import '../../../shared/widgets/media_poster_card.dart';
import '../data/models/media_result.dart';
import 'search_providers.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final resultsAsync = ref.watch(searchResultsProvider);
    final recommendationsAsync = ref.watch(recommendationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search movies & TV shows',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          ref.read(searchQueryProvider.notifier).state = '';
                          setState(() {});
                        },
                      ),
              ),
              onChanged: (value) {
                ref.read(searchQueryProvider.notifier).state = value;
                setState(() {}); // refresh the clear-button visibility
              },
            ),
            const SizedBox(height: 12),
            if (!TmdbConfig.hasApiKey) const _MissingApiKeyBanner(),
            Expanded(
              child: query.trim().isEmpty
                  ? _buildRecommendations(context, recommendationsAsync)
                  : _buildSearchResults(context, resultsAsync),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    AsyncValue<List<MediaResult>> resultsAsync,
  ) {
    return switch (resultsAsync) {
      AsyncData(:final value) when value.isEmpty => const Center(
          child: Text(
            'No results found.',
            textAlign: TextAlign.center,
          ),
        ),
      AsyncData(:final value) => _buildGrid(value),
      AsyncError(:final error) => _SearchErrorState(error: error),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }

  Widget _buildRecommendations(
    BuildContext context,
    AsyncValue<List<MediaResult>> recommendationsAsync,
  ) {
    return switch (recommendationsAsync) {
      AsyncData(:final value) when value.isEmpty => const Center(
          child: Text(
            'Search for a movie or TV show to get started.',
            textAlign: TextAlign.center,
          ),
        ),
      AsyncData(:final value) => _buildGrid(value),
      AsyncError(:final error) => _SearchErrorState(error: error),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }

  Widget _buildGrid(List<MediaResult> items) {
    return GridView.builder(
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 0.55,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final result = items[index];
        return MediaPosterCard(
          result: result,
          onTap: () {
            context.push('/detail', extra: result);
          },
        );
      },
    );
  }
}


class _SearchErrorState extends StatelessWidget {
  const _SearchErrorState({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          'Couldn\'t reach TMDb: $error',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

class _MissingApiKeyBanner extends StatelessWidget {
  const _MissingApiKeyBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'No TMDb API key set. Run with '
        '--dart-define=TMDB_API_KEY=your_key (see README.md).',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onErrorContainer,
        ),
      ),
    );
  }
}

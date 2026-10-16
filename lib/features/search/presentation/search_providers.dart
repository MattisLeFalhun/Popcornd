import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/tmdb_client.dart';
import '../../library/presentation/library_providers.dart';
import '../data/models/media_result.dart';
import '../data/recommendations_repository.dart';
import '../data/search_repository.dart';

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return SearchRepository(ref.watch(tmdbDioProvider));
});

final recommendationsRepositoryProvider =
    Provider<RecommendationsRepository>((ref) {
  return RecommendationsRepository(ref.watch(tmdbDioProvider));
});

/// The user's current search query, updated as they type. Kept separate from
/// [searchResultsProvider] so the text field can update this synchronously
/// while the actual API call stays a `FutureProvider.family` below.
final searchQueryProvider = StateProvider<String>((ref) => '');

/// Fetches results for the current [searchQueryProvider] value.
///
/// Riverpod automatically re-runs this (and cancels the in-flight request)
/// whenever `searchQueryProvider` changes, which gives basic
/// debounce-free-but-correct search-as-you-type behavior. If this feels too
/// chatty against the TMDb API once real usage starts, add an explicit
/// debounce here.
final searchResultsProvider = FutureProvider<List<MediaResult>>((ref) async {
  final query = ref.watch(searchQueryProvider);
  final repository = ref.watch(searchRepositoryProvider);
  return repository.search(query);
});

/// Fetches personalized recommendations based on the user's library.
/// If the library is empty, returns trending content instead.
final recommendationsProvider = FutureProvider<List<MediaResult>>((ref) async {
  ref.watch(libraryRefreshProvider);

  final moviesAsync = ref.watch(moviesLibraryProvider);
  final tvShowsAsync = ref.watch(tvShowsLibraryProvider);

  // Wait for both to load
  final movies = moviesAsync.valueOrNull ?? [];
  final tvShows = tvShowsAsync.valueOrNull ?? [];

  final libraryItems = <({int tmdbId, MediaType mediaType})>[
    ...movies.map((m) => (tmdbId: m.tmdbId, mediaType: MediaType.movie)),
    ...tvShows.map((t) => (tmdbId: t.tmdbId, mediaType: MediaType.tvShow)),
  ];

  final repository = ref.watch(recommendationsRepositoryProvider);
  return repository.getRecommendations(libraryItems: libraryItems);
});

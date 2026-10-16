import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/tmdb_client.dart';
import '../data/models/media_result.dart';
import '../data/search_repository.dart';
import '../data/trending_repository.dart';

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return SearchRepository(ref.watch(tmdbDioProvider));
});

final trendingRepositoryProvider = Provider<TrendingRepository>((ref) {
  return TrendingRepository(ref.watch(tmdbDioProvider));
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

/// Fetches trending movies and TV shows to display when search is empty.
final trendingProvider = FutureProvider<List<MediaResult>>((ref) async {
  final repository = ref.watch(trendingRepositoryProvider);
  return repository.getTrending();
});

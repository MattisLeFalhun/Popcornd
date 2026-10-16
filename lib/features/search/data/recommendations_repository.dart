import 'dart:math';

import 'package:dio/dio.dart';

import 'models/media_result.dart';

/// Fetches recommendations from TMDb based on user's library items,
/// or trending content if the library is empty.
class RecommendationsRepository {
  RecommendationsRepository(this._dio);

  final Dio _dio;
  final _random = Random();

  /// Get recommendations based on a list of library items.
  /// Picks up to 3 random items and fetches recommendations for each,
  /// then merges and deduplicates the results.
  Future<List<MediaResult>> getRecommendations({
    required List<({int tmdbId, MediaType mediaType})> libraryItems,
  }) async {
    if (libraryItems.isEmpty) {
      return getTrending();
    }

    // Pick up to 3 random items from the library
    final shuffled = List.of(libraryItems)..shuffle(_random);
    final selected = shuffled.take(3).toList();

    final allResults = <MediaResult>[];
    final seenIds = <int>{};

    // Add library item IDs to seenIds so we don't recommend what they already have
    for (final item in libraryItems) {
      seenIds.add(item.tmdbId);
    }

    for (final item in selected) {
      try {
        final results = await _getRecommendationsForItem(
          item.tmdbId,
          item.mediaType,
        );
        for (final result in results) {
          if (!seenIds.contains(result.id)) {
            seenIds.add(result.id);
            allResults.add(result);
          }
        }
      } catch (_) {
        // If one recommendation call fails, continue with others
      }
    }

    // Shuffle to mix recommendations from different sources
    allResults.shuffle(_random);

    // Return up to 20 recommendations
    return allResults.take(20).toList();
  }

  Future<List<MediaResult>> _getRecommendationsForItem(
    int tmdbId,
    MediaType mediaType,
  ) async {
    final endpoint = mediaType == MediaType.movie
        ? '/movie/$tmdbId/recommendations'
        : '/tv/$tmdbId/recommendations';

    final response = await _dio.get<Map<String, dynamic>>(
      endpoint,
      queryParameters: {
        'language': 'en-US',
        'page': 1,
      },
    );

    final results = response.data?['results'] as List<dynamic>? ?? const [];

    return results
        .map((json) {
          final map = json as Map<String, dynamic>;
          // Recommendations endpoint returns items of the same type
          final type = mediaType;
          final title = type == MediaType.movie
              ? (map['title'] as String?) ?? ''
              : (map['name'] as String?) ?? '';
          final dateStr = type == MediaType.movie
              ? map['release_date'] as String?
              : map['first_air_date'] as String?;

          int? year;
          if (dateStr != null && dateStr.length >= 4) {
            year = int.tryParse(dateStr.substring(0, 4));
          }

          return MediaResult(
            id: map['id'] as int,
            mediaType: type,
            title: title,
            overview: (map['overview'] as String?) ?? '',
            posterPath: map['poster_path'] as String?,
            year: year,
            voteAverage: (map['vote_average'] as num?)?.toDouble() ?? 0.0,
          );
        })
        .where((r) => r.title.isNotEmpty)
        .toList();
  }

  /// Get trending movies and TV shows (fallback when library is empty).
  Future<List<MediaResult>> getTrending() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/trending/all/week',
      queryParameters: {
        'language': 'en-US',
      },
    );

    final results = response.data?['results'] as List<dynamic>? ?? const [];
    return MediaResult.fromMultiSearchJsonList(results);
  }
}

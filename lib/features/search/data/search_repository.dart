import 'package:dio/dio.dart';

import 'models/media_result.dart';

/// Talks to TMDb's `/search/multi` endpoint, which searches movies, TV shows,
/// and people in one call. Person results are dropped in [MediaResult].
class SearchRepository {
  SearchRepository(this._dio);

  final Dio _dio;

  Future<List<MediaResult>> search(String query) async {
    if (query.trim().isEmpty) return const [];

    final response = await _dio.get<Map<String, dynamic>>(
      '/search/multi',
      queryParameters: {
        'query': query,
        'include_adult': false,
        'language': 'en-US',
        'page': 1,
      },
    );

    final results = response.data?['results'] as List<dynamic>? ?? const [];
    return MediaResult.fromMultiSearchJsonList(results);
  }
}

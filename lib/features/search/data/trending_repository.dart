import 'package:dio/dio.dart';

import 'models/media_result.dart';

/// Fetches trending movies and TV shows from TMDb.
class TrendingRepository {
  TrendingRepository(this._dio);

  final Dio _dio;

  /// Get trending movies and TV shows for the week.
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

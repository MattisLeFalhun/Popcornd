import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tmdb_config.dart';

/// Thin wrapper around a [Dio] instance configured for TMDb: sets the base
/// URL and injects the API key on every request.
///
/// Feature repositories (e.g. `SearchRepository`) should take a [Dio]
/// instance (via [tmdbDioProvider]) rather than talking to TMDb URLs
/// directly, so the base URL / auth strategy only lives in one place.
final tmdbDioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: TmdbConfig.apiBaseUrl,
      queryParameters: {
        'api_key': TmdbConfig.apiKey,
      },
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  return dio;
});

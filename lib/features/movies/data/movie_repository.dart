import 'package:dio/dio.dart';

/// Simple model for movie details (just the fields we need).
class MovieDetail {
  const MovieDetail({
    required this.id,
    required this.runtime,
  });

  final int id;
  final int? runtime;

  factory MovieDetail.fromJson(Map<String, dynamic> json) {
    return MovieDetail(
      id: json['id'] as int,
      runtime: json['runtime'] as int?,
    );
  }
}

/// Repository for fetching movie data from TMDb.
class MovieRepository {
  MovieRepository(this._dio);

  final Dio _dio;

  /// Fetches detailed information about a movie.
  Future<MovieDetail> getMovieDetail(int movieId) async {
    final response = await _dio.get('/movie/$movieId');
    return MovieDetail.fromJson(response.data as Map<String, dynamic>);
  }
}

import 'package:dio/dio.dart';

import 'models/tv_show_detail.dart';

/// Repository for fetching TV show data from TMDb.
class TvShowRepository {
  TvShowRepository(this._dio);

  final Dio _dio;

  /// Fetches detailed information about a TV show including seasons.
  Future<TvShowDetail> getTvShowDetail(int tvShowId) async {
    final response = await _dio.get('/tv/$tvShowId');
    return TvShowDetail.fromJson(response.data as Map<String, dynamic>);
  }

  /// Fetches episodes for a specific season.
  Future<Season> getSeasonDetail(int tvShowId, int seasonNumber) async {
    final response = await _dio.get('/tv/$tvShowId/season/$seasonNumber');
    return Season.fromJson(response.data as Map<String, dynamic>);
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/features/tv_shows/data/airing.dart';
import 'package:popcornd/features/tv_shows/data/models/tv_show_detail.dart';

Season _season(
  int number,
  int episodeCount, {
  String? airDate,
  List<Episode> episodes = const [],
}) {
  return Season(
    id: number,
    seasonNumber: number,
    name: 'Season $number',
    overview: '',
    episodeCount: episodeCount,
    posterPath: null,
    airDate: airDate,
    episodes: episodes,
  );
}

Episode _episode(int season, int number, [String? airDate]) {
  return Episode(
    id: season * 10000 + number,
    episodeNumber: number,
    seasonNumber: season,
    name: 'Episode $number',
    overview: '',
    stillPath: null,
    airDate: airDate,
    runtime: null,
  );
}

/// Episodes [from]..[to] of a season, all dated [airDate].
List<Episode> _episodes(int season, int from, int to, [String? airDate]) {
  return [for (var n = from; n <= to; n++) _episode(season, n, airDate)];
}

EpisodeToAir _toAir(int season, int episode, [String? airDate]) {
  return EpisodeToAir(
    seasonNumber: season,
    episodeNumber: episode,
    airDate: airDate,
  );
}

final _seasons = [
  _season(1, 10, airDate: '2025-03-01'),
  _season(2, 8, airDate: '2026-12-01'),
  _season(3, 6, airDate: '2027-09-02'),
];

TvShowDetail _show({
  List<Season>? seasons,
  EpisodeToAir? last,
  EpisodeToAir? next,
  String status = 'Returning Series',
}) {
  return TvShowDetail(
    id: 1,
    name: 'Show',
    overview: '',
    posterPath: null,
    seasons: seasons ?? _seasons,
    numberOfSeasons: 3,
    numberOfEpisodes: 24,
    status: status,
    lastEpisodeToAir: last,
    nextEpisodeToAir: next,
  );
}

void main() {
  final now = DateTime(2026, 12, 29, 15);
  final show = _show(last: _toAir(2, 5, '2026-12-22'));
  const info = AiringInfo(
    airedEpisodes: 15,
    airedInLastSeason: 5,
    lastSeason: 2,
    lastEpisode: 5,
  );

  void expectAiring(AiringInfo? actual, int aired, int season, int episode) {
    expect(actual, isNotNull);
    expect(
      (actual!.airedEpisodes, actual.lastSeason, actual.lastEpisode),
      (aired, season, episode),
    );
  }

  group('computeAiring', () {
    test('counts up to last aired', () {
      expectAiring(computeAiring(show, now), 15, 2, 5);
    });

    test('caps absolute numbering', () {
      final absolute = _show(last: _toAir(2, 1080, '2026-12-22'));
      expectAiring(computeAiring(absolute, now), 18, 2, 1080);
    });

    test('nothing aired', () {
      final upcoming = _show(seasons: [
        _season(1, 10, airDate: '2027-01-01'),
        _season(2, 8),
      ]);
      expectAiring(computeAiring(upcoming, now), 0, 0, 0);
    });

    test('ended show without last is unknown', () {
      final ended = _show(seasons: [_season(1, 10)], status: 'Ended');
      expect(computeAiring(ended, now), isNull);
    });

    test('past season without last is unknown', () {
      expect(computeAiring(_show(), now), isNull);
    });

    test('special as last without inspection is unknown', () {
      expect(computeAiring(_show(last: _toAir(0, 3)), now), isNull);
    });

    test('special as last counts up to the inspected season', () {
      final special = _show(last: _toAir(0, 3, '2026-12-24'));
      final inspected = _season(2, 8, episodes: [
        ..._episodes(2, 1, 5, '2026-12-01'),
        ..._episodes(2, 6, 8, '2027-01-05'),
      ]);
      expectAiring(
          computeAiring(special, now, inspected: inspected), 15, 2, 5);
    });

    test('lagging next episode inspects its season', () {
      final lagging = _show(
        last: _toAir(2, 5, '2026-12-22'),
        next: _toAir(2, 6, '2026-12-29'),
      );
      expect(seasonToInspect(lagging, now), 2);

      final inspected = _season(2, 8, episodes: [
        ..._episodes(2, 1, 5, '2026-12-01'),
        _episode(2, 6, '2026-12-29'),
        _episode(2, 7, '2026-12-29'),
        _episode(2, 8, '2027-01-05'),
      ]);
      expectAiring(
        computeAiring(lagging, now, inspected: inspected),
        17,
        2,
        7,
      );
    });

    test('inspected season with nothing aired falls back to last', () {
      final inspected = _season(2, 8, episodes: [
        ..._episodes(2, 1, 5),
        _episode(2, 6),
        _episode(2, 7, '2027-01-05'),
      ]);
      expectAiring(computeAiring(show, now, inspected: inspected), 15, 2, 5);
    });
  });

  group('absolute numbering in an ongoing season', () {
    final absolute = _show(
      seasons: [
        _season(1, 1070, airDate: '1999-10-20'),
        _season(2, 12, airDate: '2026-11-01'),
      ],
      last: _toAir(2, 1075, '2026-12-27'),
    );
    final inspected = _season(2, 12, episodes: [
      ..._episodes(2, 1071, 1075, '2026-12-01'),
      ..._episodes(2, 1076, 1082, '2027-01-05'),
    ]);

    test('inspects the last season', () {
      expect(seasonToInspect(absolute, now), 2);
    });

    test('counts only the episodes up to the position', () {
      final actual = computeAiring(absolute, now, inspected: inspected)!;
      expectAiring(actual, 1075, 2, 1075);
      expect(actual.airedInLastSeason, 5);
      expect(airedInSeason(inspected, actual), 5);
    });

    test('counts undated episodes up to the last aired one', () {
      final undated = _season(2, 12, episodes: _episodes(2, 1071, 1082));
      final actual = computeAiring(absolute, now, inspected: undated)!;
      expectAiring(actual, 1075, 2, 1075);
      expect(actual.airedInLastSeason, 5);
    });
  });

  test('inspected season never moves behind the last aired episode', () {
    final inspected = _season(2, 8, episodes: [
      ..._episodes(2, 1, 4, '2026-12-01'),
      _episode(2, 5),
    ]);
    final actual = computeAiring(show, now, inspected: inspected)!;
    expectAiring(actual, 15, 2, 5);
    expect(actual.airedInLastSeason, 5);
  });

  test('inspected season without episodes falls back to the cap', () {
    final actual = computeAiring(show, now, inspected: _season(2, 8))!;
    expectAiring(actual, 15, 2, 5);
    expect(actual.airedInLastSeason, 5);
  });

  group('seasonToInspect', () {
    test('is null when the next episode is in the future or undated', () {
      expect(seasonToInspect(show, now), isNull);
      expect(seasonToInspect(_show(next: _toAir(2, 6)), now), isNull);
      expect(
        seasonToInspect(_show(next: _toAir(2, 6, '2026-12-30')), now),
        isNull,
      );
    });

    test('ignores a special as next episode', () {
      expect(
        seasonToInspect(_show(next: _toAir(0, 4, '2026-12-29')), now),
        isNull,
      );
    });

    test('special as last inspects latest aired season', () {
      final special = _show(last: _toAir(0, 3, '2026-12-24'));
      expect(seasonToInspect(special, now), 2);
    });
  });

  test('airedInSeason', () {
    expect(_seasons.map((s) => airedInSeason(s, info)), [10, 5, 0]);
    expect(_seasons.map((s) => airedInSeason(s, null)), [10, 8, 6]);
  });

  group('watchedAiredCount', () {
    const watched = {(1, 1), (2, 5), (2, 6)};

    test('ignores later episodes', () {
      expect(watchedAiredCount(watched, info), 2);
      expect(watchedAiredCount(watched, info, seasonNumber: 2), 1);
    });

    test('counts everything when info is null, except specials', () {
      expect(watchedAiredCount({...watched, (0, 1)}, null), 3);
      expect(watchedAiredCount({...watched, (0, 1)}, info), 2);
    });
  });

  group('episodesToMark', () {
    final season = _season(2, 8, episodes: [
      _episode(2, 1, '2026-12-01'),
      _episode(2, 2, '2026-12-08'),
      _episode(2, 3),
      _episode(2, 4, '2026-12-29'),
      _episode(2, 5, '2026-12-22'),
      _episode(2, 6),
      _episode(2, 7, '2027-01-05'),
    ]);

    List<int> numbers(List<Episode> episodes) =>
        episodes.map((e) => e.episodeNumber).toList();

    test('skips watched, future and undated beyond position', () {
      expect(
        numbers(episodesToMark(season, {(2, 1)}, info, now)),
        [2, 3, 4, 5],
      );
    });

    test('includes a dated, aired episode past the position', () {
      final ahead = _season(2, 8, episodes: _episodes(2, 6, 6, '2026-12-28'));
      expect(numbers(episodesToMark(ahead, {}, info, now)), [6]);
    });

    test('before', () {
      expect(
        numbers(episodesToMark(season, {(2, 1)}, info, now, before: 4)),
        [2, 3],
      );
    });

    test('keeps undated episodes when info is null', () {
      expect(
        numbers(episodesToMark(season, {}, null, now)),
        [1, 2, 3, 4, 5, 6],
      );
    });
  });

  test('showProgress', () {
    (TvShowCategory, int, int) progress(
      int watchedAired,
      int? aired,
      int total, {
      required bool ended,
      int? watchedAll,
    }) {
      final result = showProgress(
        (aired: watchedAired, all: watchedAll ?? watchedAired),
        airedEpisodes: aired,
        totalEpisodes: total,
        isEnded: ended,
      );
      return (result.category, result.watched, result.total);
    }

    const watching = TvShowCategory.watching;
    const upToDate = TvShowCategory.upToDate;
    const completed = TvShowCategory.completed;

    expect(progress(15, 15, 24, ended: false), (upToDate, 15, 15));
    expect(progress(14, 15, 24, ended: false), (watching, 14, 15));
    expect(progress(15, 15, 24, ended: true), (upToDate, 15, 15));
    expect(progress(24, 24, 24, ended: true), (completed, 24, 24));
    expect(progress(0, 0, 8, ended: false), (watching, 0, 0));
    expect(progress(0, 0, 0, ended: true), (watching, 0, 0));
    expect(progress(24, null, 24, ended: true), (completed, 24, 24));
    expect(progress(15, null, 24, ended: false), (watching, 15, 24));

    // Ended, with episodes that are not known to have aired.
    expect(progress(10, 10, 20, ended: true, watchedAll: 20),
        (completed, 20, 20));
    expect(progress(10, 10, 20, ended: true, watchedAll: 19),
        (upToDate, 10, 10));
    expect(progress(10, 10, 20, ended: false, watchedAll: 20),
        (upToDate, 10, 10));
  });

  test('seasonAiring is unknown only for an ended show with nothing scheduled',
      () {
    final last = _toAir(2, 5, '2026-12-22');
    final next = _toAir(3, 1, '2027-09-02');

    expect(seasonAiring(_show(last: last, status: 'Ended'), info), isNull);
    expect(seasonAiring(_show(last: last, status: 'Canceled'), info), isNull);
    expect(
      seasonAiring(_show(last: last, next: next, status: 'Ended'), info),
      same(info),
    );
    expect(seasonAiring(_show(last: last), info), same(info));
  });

  group('fromJson', () {
    Map<String, dynamic> showJson(Map<String, dynamic> extra) => {
          'id': 1,
          'seasons': [
            {'id': 2, 'season_number': 1, 'air_date': '2025-03-01'},
            {'id': 3, 'season_number': 2, 'air_date': null},
            {'id': 4, 'season_number': 3},
          ],
          ...extra,
        };

    test('reads season air_date and both episode_to_air objects', () {
      final detail = TvShowDetail.fromJson(showJson({
        'last_episode_to_air': {
          'season_number': 1,
          'episode_number': 5,
          'air_date': '2025-04-01',
        },
        'next_episode_to_air': {
          'season_number': 1,
          'episode_number': 6,
          'air_date': null,
        },
      }));

      expect(detail.seasons.map((s) => s.airDate), ['2025-03-01', null, null]);
      final last = detail.lastEpisodeToAir!;
      expect(
        (last.seasonNumber, last.episodeNumber, last.airDate),
        (1, 5, '2025-04-01'),
      );
      final next = detail.nextEpisodeToAir!;
      expect(
        (next.seasonNumber, next.episodeNumber, next.airDate),
        (1, 6, null),
      );
    });

    test('accepts absent or null episode_to_air objects', () {
      for (final extra in <Map<String, dynamic>>[
        {},
        {'last_episode_to_air': null, 'next_episode_to_air': null},
      ]) {
        final detail = TvShowDetail.fromJson(showJson(extra));
        expect(detail.lastEpisodeToAir, isNull);
        expect(detail.nextEpisodeToAir, isNull);
      }
    });

    test('copyWithEpisodes preserves airDate', () {
      final copy = _season(1, 10, airDate: '2025-03-01').copyWithEpisodes([]);
      expect(copy.airDate, '2025-03-01');
    });
  });
}

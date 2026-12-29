/// Rules deciding what has aired for a TV show.
///
/// `(int, int)` pairs are (seasonNumber, episodeNumber).
library;

import 'dart:math';

import '../../../core/utils/air_dates.dart';
import 'models/tv_show_detail.dart';

/// How far a show has aired. All zeros means nothing has aired yet; a null
/// [AiringInfo] means it is unknown.
class AiringInfo {
  const AiringInfo({
    required this.airedEpisodes,
    required this.airedInLastSeason,
    required this.lastSeason,
    required this.lastEpisode,
  });

  final int airedEpisodes;

  /// Aired episodes of [lastSeason].
  final int airedInLastSeason;
  final int lastSeason;

  /// Not capped to the season's episode count (some shows number episodes
  /// absolutely).
  final int lastEpisode;

  /// Whether the given episode comes after the last aired one.
  bool _isBeyond(int season, int episode) =>
      season > lastSeason || (season == lastSeason && episode > lastEpisode);
}

/// Watch status category for a TV show.
enum TvShowCategory {
  /// In progress - aired episodes left to watch (orange bar)
  watching,

  /// All aired episodes watched, more to come (green bar)
  upToDate,

  /// Fully watched and show has ended (purple bar)
  completed,
}

/// Watched episodes of a show: those that have aired, and all of them.
/// Specials are excluded, except from `aired` while airing is unknown.
typedef WatchedCounts = ({int aired, int all});

/// The category of a show, with the counter to display for it.
typedef ShowProgress = ({TvShowCategory category, int watched, int total});

bool _hasAired(String? airDate, DateTime now) =>
    parseAirDate(airDate) != null && !isFutureAirDate(airDate, now);

/// The season whose episodes are needed to compute airing accurately, or null
/// if the show details are enough.
int? seasonToInspect(TvShowDetail show, DateTime now) {
  // TMDb can lag in moving an aired episode from "next" to "last".
  final next = show.nextEpisodeToAir;
  if (next != null && next.seasonNumber > 0 && _hasAired(next.airDate, now)) {
    return next.seasonNumber;
  }

  final last = show.lastEpisodeToAir;
  if (last == null) return null;

  if (last.seasonNumber == 0) {
    final aired = show.seasons
        .where((s) => _hasAired(s.airDate, now))
        .map((s) => s.seasonNumber);
    return aired.isEmpty ? null : aired.reduce(max);
  }

  // Absolute numbering: only the episode list tells how many have aired.
  final isAbsolute = show.seasons.any((s) =>
      s.seasonNumber == last.seasonNumber &&
      last.episodeNumber > s.episodeCount);
  return isAbsolute ? last.seasonNumber : null;
}

/// Computes how far [show] has aired, or null if unknown.
///
/// [inspected] is the season named by [seasonToInspect], with its episodes.
AiringInfo? computeAiring(
  TvShowDetail show,
  DateTime now, {
  Season? inspected,
}) {
  AiringInfo upTo(int season, int episode) {
    var earlier = 0;
    var inLast = 0;
    for (final s in show.seasons) {
      if (s.seasonNumber < season) {
        earlier += s.episodeCount;
      } else if (s.seasonNumber == season) {
        inLast = inspected?.seasonNumber == season &&
                inspected!.episodes.isNotEmpty
            ? inspected.episodes.where((e) => e.episodeNumber <= episode).length
            : min(episode, s.episodeCount);
      }
    }
    return AiringInfo(
      airedEpisodes: earlier + inLast,
      airedInLastSeason: inLast,
      lastSeason: season,
      lastEpisode: episode,
    );
  }

  final last = show.lastEpisodeToAir;

  if (inspected != null) {
    final aired = inspected.episodes
        .where((e) => _hasAired(e.airDate, now))
        .map((e) => e.episodeNumber);
    if (aired.isNotEmpty) {
      var position = aired.reduce(max);
      // The last aired episode may be undated in the season details.
      if (last != null && last.seasonNumber == inspected.seasonNumber) {
        position = max(position, last.episodeNumber);
      }
      return upTo(inspected.seasonNumber, position);
    }
  }

  if (last != null && last.seasonNumber > 0) {
    return upTo(last.seasonNumber, last.episodeNumber);
  }

  if (show.isEnded || show.seasons.any((s) => _hasAired(s.airDate, now))) {
    return null;
  }
  return const AiringInfo(
    airedEpisodes: 0,
    airedInLastSeason: 0,
    lastSeason: 0,
    lastEpisode: 0,
  );
}

/// Number of aired episodes in [season]; all of them if [info] is unknown.
int airedInSeason(Season season, AiringInfo? info) {
  if (info == null || season.seasonNumber < info.lastSeason) {
    return season.episodeCount;
  }
  if (season.seasonNumber > info.lastSeason) return 0;
  return info.airedInLastSeason;
}

/// Number of [watched] episodes that have aired, excluding specials.
int watchedAiredCount(
  Iterable<(int, int)> watched,
  AiringInfo? info, {
  int? seasonNumber,
}) {
  return watched.where((w) {
    final (season, episode) = w;
    return season > 0 &&
        (seasonNumber == null || season == seasonNumber) &&
        !(info?._isBeyond(season, episode) ?? false);
  }).length;
}

/// Episodes of [season] that a bulk "mark as watched" should cover, optionally
/// only those numbered below [before].
///
/// Undated episodes past the last aired one are likely TMDb placeholders, so
/// they can only be marked individually.
List<Episode> episodesToMark(
  Season season,
  Set<(int, int)> watched,
  AiringInfo? info,
  DateTime now, {
  int? before,
}) {
  return season.episodes.where((e) {
    if (watched.contains((e.seasonNumber, e.episodeNumber))) return false;
    if (before != null && e.episodeNumber >= before) return false;
    if (parseAirDate(e.airDate) == null) {
      return !(info?._isBeyond(e.seasonNumber, e.episodeNumber) ?? false);
    }
    return !isFutureAirDate(e.airDate, now);
  }).toList();
}

/// How far [show] has aired, as its individual seasons should see it.
///
/// Once a show has ended with nothing scheduled, an undated episode is a gap in
/// TMDb's data rather than an upcoming one, so airing is treated as unknown.
AiringInfo? seasonAiring(TvShowDetail show, AiringInfo? info) =>
    show.isEnded && show.nextEpisodeToAir == null ? null : info;

/// Works out the category of a show and its watched/total counter.
///
/// [airedEpisodes] is null when unknown, in which case all episodes count.
ShowProgress showProgress(
  WatchedCounts watched, {
  required int? airedEpisodes,
  required int totalEpisodes,
  required bool isEnded,
}) {
  // TMDb may lack dates for episodes of an old show: having watched them all
  // settles it.
  if (isEnded && totalEpisodes > 0 && watched.all >= totalEpisodes) {
    return (
      category: TvShowCategory.completed,
      watched: watched.all,
      total: totalEpisodes,
    );
  }

  final target = airedEpisodes ?? totalEpisodes;
  final TvShowCategory category;
  if (watched.aired == 0 || target == 0 || watched.aired < target) {
    category = TvShowCategory.watching;
  } else if (isEnded && target >= totalEpisodes) {
    category = TvShowCategory.completed;
  } else {
    category = TvShowCategory.upToDate;
  }
  return (category: category, watched: watched.aired, total: target);
}

/// [showProgress] from the show details and its [watched] episodes.
ShowProgress showDetailProgress(
  TvShowDetail show,
  Set<(int, int)> watched,
  AiringInfo? info,
) =>
    showProgress(
      (
        aired: watchedAiredCount(watched, info),
        all: watchedAiredCount(watched, null),
      ),
      airedEpisodes: info?.airedEpisodes,
      totalEpisodes: show.numberOfEpisodes,
      isEnded: show.isEnded,
    );

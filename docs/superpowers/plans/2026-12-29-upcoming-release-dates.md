# Upcoming Release Dates Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show upcoming season/episode dates, lock unaired episodes, and compute show status from aired episodes only.

**Architecture:** Pure functions derive an `AiringInfo` (aired count + last aired position) from TMDb show details. It is saved on the `library` row (DB v6) so the TV Shows tab works offline, and refreshed in the background. The detail screen uses the same functions for locks, counters and bulk marking.

**Tech Stack:** Flutter, Riverpod 2, dio, sqflite; `sqflite_common_ffi` added as a dev dependency for database tests.

**Spec:** `docs/superpowers/specs/2026-12-29-upcoming-release-dates-design.md`

## Global Constraints

- No watched row is ever deleted or rewritten by this feature.
- Migrations are idempotent and use `_addColumnIfNotExists()`.
- "Today" is the device's local date; an episode airing today can be marked.
- Dates read `Mar 14, 2027`; UI copy is in English. No `intl` dependency.
- `aired_episodes` null = not known yet (current behaviour); zero = nothing aired.
- A show with no aired episode watched is always "Watching".
- Specials (season 0) stay excluded.
- Prerequisite: `flutter` on the PATH. Before Task 1, `flutter pub get && flutter test` must pass; otherwise stop and report.
- Work on branch `feat/upcoming-release-dates`; its first commit is the spec and this plan.

## Review Focus

1. Opening a show offline after it was cached: keep showing the seasons, not an error (Task 4).
2. A background refresh while a season is expanded: it stays expanded, and refreshing never retriggers itself (Task 4).
3. TMDb reports a special (season 0) as the last aired episode: aired count comes from the numbered seasons, not zero (Task 1).
4. Old show with no `last_episode_to_air`: treated as unknown, not as "nothing aired" (Task 1).
5. TV tab first opened with no network: the next opening retries instead of waiting 6 hours (Task 3).

---

### Task 1: Dates, models and airing rules

**Files:**
- Create: `lib/core/utils/air_dates.dart`, `lib/features/tv_shows/data/airing.dart`
- Modify: `lib/features/tv_shows/data/models/tv_show_detail.dart`
- Test: `test/core/air_dates_test.dart`, `test/tv_shows/airing_test.dart`

**Interfaces (produces):**

```dart
// air_dates.dart
DateTime? parseAirDate(String? raw);              // null for null, '' or invalid
bool isFutureAirDate(String? raw, DateTime now);  // compares calendar days; no date => false
String formatAirDate(DateTime date);              // 'Mar 14, 2027'

// tv_show_detail.dart
class EpisodeToAir { final int seasonNumber, episodeNumber; final String? airDate; } // const, named params, fromJson
// Season gains `final String? airDate` (optional; preserved by copyWithEpisodes)
// TvShowDetail gains `final EpisodeToAir? lastEpisodeToAir, nextEpisodeToAir` (optional)

// airing.dart
class AiringInfo { final int airedEpisodes, airedInLastSeason, lastSeason, lastEpisode; }  // const, named params; all 0 = nothing aired
int? seasonToInspect(TvShowDetail show, DateTime now);
AiringInfo? computeAiring(TvShowDetail show, DateTime now, {Season? inspected}); // null = unknown
int airedInSeason(Season season, AiringInfo? info);             // null info => episodeCount
int watchedAiredCount(Iterable<(int, int)> watched, AiringInfo? info, {int? seasonNumber});
List<Episode> episodesToMark(Season season, Set<(int, int)> watched, AiringInfo? info, DateTime now, {int? before});
enum TvShowCategory { watching, upToDate, completed }           // moved here from tv_show_providers.dart
TvShowCategory categorizeShow({required int watchedAired, required int? airedEpisodes, required int totalEpisodes, required bool isEnded});
```

**Rules the signatures don't settle:**
- `seasonToInspect`: `nextEpisodeToAir.seasonNumber` if that season is > 0 and its date is known and not future (TMDb lagging). Otherwise, if `lastEpisodeToAir` is a special, the highest season whose `airDate` is known and not future. Otherwise, if `lastEpisodeToAir.episodeNumber` exceeds its season's `episodeCount` (absolute numbering), that season. Otherwise null.
- `computeAiring`: with `inspected`, the position is its last episode with a known, non-future date. It never goes behind `lastEpisodeToAir` in the same season. If it has none, fall through to `lastEpisodeToAir`. If that is missing or a special: return null (unknown) when the show is ended or any season has a non-future `airDate`; otherwise 0/0/0.
- `airedInLastSeason` = number of inspected episodes numbered at or below the position, or `min(lastEpisode, that season's episodeCount)` without an inspected season. `airedEpisodes` = episode counts of earlier seasons + `airedInLastSeason`; `airedInSeason` uses the same value. `lastEpisode` itself stays uncapped.
- `episodesToMark` (bulk marking): not already watched, number `< before` when given, not future-dated, and, when undated, not beyond the last aired position. This keeps TMDb placeholders from being bulk-marked; they can still be marked individually.
- `categorizeShow`: `watchedAired == 0` is watching. Use `airedEpisodes ?? totalEpisodes` as the target; a target of 0 or `watchedAired < target` is watching. Completed needs `isEnded && target >= totalEpisodes`; else up to date.

- [ ] **Step 1: Write failing tests**, with `now = DateTime(2026, 12, 29, 15)`:

```dart
// air_dates_test.dart
expect(parseAirDate(''), isNull);
expect(parseAirDate('oops'), isNull);
expect(isFutureAirDate('2026-12-29', now), isFalse);
expect(isFutureAirDate('2026-12-30', now), isTrue);
expect(isFutureAirDate(null, now), isFalse);
expect(formatAirDate(DateTime(2027, 3, 14)), 'Mar 14, 2027');

// airing_test.dart; show = S1 (10 eps, aired 2025), S2 (8 eps, aired 2026-12-01), S3 (6 eps, 2027-09-02)
// last = S2E5
test('counts up to last aired', () => expect(computeAiring(show, now)!.airedEpisodes, 15));
test('caps absolute numbering');         // last = S2E1080 => 18
test('nothing aired');                   // no last, only future seasons => 0/0/0, not null
test('ended show without last is unknown');          // => null
test('past season without last is unknown');         // => null
test('lagging next episode inspects its season');    // next = S2E6 dated today => seasonToInspect 2;
                                                     // inspected S2 with E6, E7 today, E8 future => 17, lastEpisode 7
test('special as last inspects latest aired season'); // last = S0E3 => seasonToInspect 2
test('airedInSeason');                   // S1 => 10, S2 => 5, S3 => 0; null info => 10, 8, 6
test('watchedAiredCount ignores later episodes');    // {(1,1),(2,5),(2,6)} => 2; seasonNumber: 2 => 1
test('episodesToMark skips watched, future and undated beyond position');
test('episodesToMark before');           // before: 4, E1 watched => [2, 3]
test('episodesToMark keeps undated episodes when info is null');

// categorizeShow(watchedAired, airedEpisodes, totalEpisodes, isEnded)
// (15, 15, 24, false) => upToDate     (14, 15, 24, false) => watching
// (15, 15, 24, true)  => upToDate     (24, 24, 24, true)  => completed
// (0, 0, 8, false)    => watching     (0, 0, 0, true)     => watching
// (24, null, 24, true) => completed   (15, null, 24, false) => watching
```

Also test `fromJson`: season `air_date`, both `*_episode_to_air` objects, and all of them absent or null.

- [ ] **Step 2:** `flutter test test/core test/tv_shows` fails: files not defined.
- [ ] **Step 3:** Implement the interfaces above. `tv_show_providers.dart` imports and re-exports `TvShowCategory` from `airing.dart`.
- [ ] **Step 4:** `flutter test && flutter analyze`: all pass, no new issue.
- [ ] **Step 5:** Commit `feat(tv): add airing rules and parse air dates`.

### Task 2: Database v6 and aired counts

**Files:**
- Modify: `pubspec.yaml`, `lib/core/database/app_database.dart`, `lib/features/library/data/library_repository.dart`, `lib/features/library/data/models/library_item.dart`, `lib/features/tv_shows/data/episode_watch_repository.dart`
- Test: `test/core/app_database_test.dart`, `test/tv_shows/watched_counts_test.dart`

**Interfaces:**
- Consumes: `AiringInfo`.
- Produces:

```dart
@visibleForTesting AppDatabase.forPath(String path);   // `_database` becomes an instance field
// LibraryItem gains `final int? airedEpisodes` (fromMap/toMap: 'aired_episodes')
Future<void> LibraryRepository.updateTvShowInfo(int tmdbId, String status, int totalEpisodes, {AiringInfo? airing});
Future<Map<int, int>> EpisodeWatchRepository.getAllWatchedAiredCounts();
```

- Columns on `library`: `aired_episodes`, `last_aired_season`, `last_aired_episode`, all nullable `INTEGER`.

- [ ] **Step 1:** Run `flutter pub add dev:sqflite_common_ffi`.
- [ ] **Step 2: Write failing tests** (`sqfliteFfiInit(); databaseFactory = databaseFactoryFfi;`, a temp directory per test):

```dart
test('v5 to v6 keeps every row');        // create a v5 file with one show and two watched rows;
                                         // open => same rows and watched_at, new columns null
test('upgrade works if a column already exists');   // v5 file already having aired_episodes => opens
test('v1 to v6 upgrades');               // library only, without status/runtime columns => opens, row kept
test('fresh install has the new columns');
test('update without airing keeps stored airing');  // set 15/2/5, update with null => still 15/2/5
test('counts only aired episodes');      // position S2E5, watched S1E1, S2E5, S2E6 => {id: 2}
test('counts everything when position is null');    // => {id: 3}
test('counts nothing when nothing has aired');      // position 0/0 => id absent
```

- [ ] **Step 3:** The tests fail.
- [ ] **Step 4:** Implement. Set `version: 6`, add the columns in `_onCreate` and in an `oldVersion < 6` block. The count query LEFT JOINs `library` (`media_type = 'tv'`) and keeps rows where `last_aired_season IS NULL` or the episode is at or before the position. Leave `getAllWatchedCounts` and the profile queries alone.
- [ ] **Step 5:** `flutter test && flutter analyze` pass.
- [ ] **Step 6:** Commit `feat(db): store aired progress per show (v6)`.

### Task 3: Background refresh and TV Shows tab

**Files:**
- Create: `lib/features/tv_shows/presentation/tv_show_refresher.dart`
- Modify: `lib/features/tv_shows/presentation/tv_show_providers.dart`, `lib/features/tv_shows/presentation/tv_shows_screen.dart`, `lib/features/library/presentation/library_providers.dart`, `lib/core/widgets/shell_scaffold.dart`
- Test: `test/tv_shows/tv_show_refresher_test.dart`, `test/tv_shows/categorized_shows_test.dart`

**Interfaces:**
- Consumes: Tasks 1 and 2.
- Produces:

```dart
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);   // tv_show_providers.dart
final showAiringProvider = FutureProvider.family<AiringInfo?, int>(...);      // detail + inspected season
final allWatchedAiredCountsProvider = FutureProvider<Map<int, int>>(...);     // replaces allWatchedCountsProvider
final tvShowRefresherProvider = Provider<TvShowRefresher>(...);
class TvShowRefresher {
  Future<bool> refreshShow(int showId, {bool notify = true}); // false on failure, never throws
  Future<void> refreshLibrary();
}
```

**Behaviour:**
- `showAiringProvider`: if fetching the inspected season fails, compute without it.
- `refreshShow`: invalidate `tvShowDetailProvider(showId)`, await it, invalidate `seasonDetailProvider` for each of its seasons, await `showAiringProvider(showId)`, save with `updateTvShowInfo`, then bump `tvShowsRefreshProvider` if `notify`.
- `refreshLibrary`: shows that are not ended, have null `airedEpisodes`, or have `airedEpisodes < totalEpisodes`, 4 at a time with `notify: false`, then a single bump if any succeeded. Skips if already running or if the last successful run is under 6 hours old by `clockProvider`. A run where every show failed doesn't count.
- `_fetchAndUpdateDetails` calls `refreshShow` for TV shows.
- `ShellScaffold` becomes a `ConsumerStatefulWidget` that calls `refreshLibrary()` (unawaited) each time the current index becomes 1, tracking the previous index in its state.
- `allWatchedAiredCountsProvider` also watches `tvShowsRefreshProvider`. `categorizedTvShowsProvider` uses it with `categorizeShow`.
- `_TvShowCard` passes `totalCount: airedEpisodes ?? totalEpisodes ?? 0` and `isEnded: category == TvShowCategory.completed` to the bar. The screen's `when` uses `skipLoadingOnReload: true` so refreshes don't flicker.

- [ ] **Step 1: Write failing tests** using a `ProviderContainer` with fake repositories and an overridden clock:

```dart
test('refreshes non-ended shows, and ended shows only if airing is unknown or episodes are still to air');
test('second call within 6 hours does nothing, after 6 hours refreshes');
test('a run where every request failed can be retried immediately');
test('one failing show does not stop the others or erase its stored values');
test('notifies once for a whole library refresh');
test('all aired episodes watched => upToDate; new episode aired => back to watching');
test('never started show with nothing aired => watching');
```

- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Implement the behaviour above.
- [ ] **Step 4:** `flutter test && flutter analyze` pass.
- [ ] **Step 5:** Commit `feat(tv): refresh aired progress and use it for show status`.

### Task 4: Detail screen, locks and dates

**Files:**
- Create: `lib/features/tv_shows/presentation/widgets/episodes_section.dart` (move `_EpisodesSection`, `_SeasonTile`, `_SeasonEpisodes` here; only `EpisodesSection` is public)
- Modify: `lib/features/details/presentation/media_detail_screen.dart`, `CLAUDE.md`
- Test: `test/tv_shows/episodes_section_test.dart`, `test/details/media_detail_refresh_test.dart`

**Interfaces:**
- Consumes: `showAiringProvider`, `clockProvider`, `tvShowRefresherProvider`, and the Task 1 functions.
- Produces: `EpisodesSection({required int showId})`.

**Behaviour:**
- Episode tile: if future and unwatched, `Icons.lock_outline` in grey with no tap handler. If future and watched, the green check stays and can be unmarked. Future episodes show the date as subtitle; others show the runtime as today.
- Season tile: green check when `airedInSeason > 0` and all of those are watched. Subtitle is `w/a aired · n episodes` when partly aired, `w/n episodes` when fully aired. With nothing aired: greyed out, lock icon, no mark action, still expandable, and `Coming <date>` if the season date is in the future, else `n episodes`.
- All bulk marking (season, previous seasons, previous episodes) goes through `episodesToMark`, so watched rows aren't rewritten. A previous season counts as unwatched when its watched aired count is below `airedInSeason`. Dialog totals use aired episodes only; no dialog if nothing is left to mark.
- Header counter and `_TvShowProgressBar`: `watchedAiredCount` over `airedEpisodes ?? numberOfEpisodes`. The bar is purple only when `categorizeShow` returns completed.
- `MediaDetailScreen` becomes a `ConsumerStatefulWidget`. After the first frame, for a TV show already in the library, it calls `refreshShow` once. The refresh must not live in `EpisodesSection`, which can remount when the library reloads.
- `isInLibraryAsync.when` uses `skipLoadingOnReload: true`; show and season detail `when`s also use `skipError: true`.

- [ ] **Step 1: Write failing widget tests** (fake repositories, clock at 2026-12-29):

```dart
testWidgets('future episode shows its date and a lock, and tapping marks nothing');
testWidgets('episode airing today and undated episode can be marked');
testWidgets('already marked future episode can be unmarked');
testWidgets('partly aired season reads "5/5 aired · 8 episodes" with a green check');
testWidgets('unaired season reads "Coming Sep 2, 2027" and cannot be marked');
testWidgets('marking a season marks only unwatched aired episodes');
testWidgets('mark previous dialog does not count future episodes');
testWidgets('opening a show refreshes exactly once and keeps an expanded season open');
testWidgets('failed refresh keeps showing cached seasons');
```

- [ ] **Step 2:** The tests fail.
- [ ] **Step 3:** Move the widgets, then implement the behaviour above.
- [ ] **Step 4:** `flutter test && flutter analyze` pass.
- [ ] **Step 5:** Update `CLAUDE.md`: database v6 and its columns, new files in the tree, the aired-only status rules, the refresh policy, and `sqflite_common_ffi` as a dev dependency.
- [ ] **Step 6:** Commit `feat(tv): show upcoming dates and lock unaired episodes`.
- [ ] **Step 7:** On an Android device with existing data, install over the previous version and check: library intact, a currently airing show has locks and dates, and a fully caught-up show is in "Up to Date".

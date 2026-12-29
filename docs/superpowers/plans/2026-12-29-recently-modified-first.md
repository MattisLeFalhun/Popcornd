# Recently Modified First Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show the last movie or show the user modified first in its section.

**Architecture:** A nullable `library.modified_at` (DB v7) is written by the repositories in the same transaction as each watch change. The library queries sort by it, falling back to `added_at`. The TV list also reloads on episode changes.

**Tech Stack:** Flutter, Riverpod 2, sqflite; `sqflite_common_ffi` in tests. No new dependency.

**Spec:** `docs/superpowers/specs/2026-12-29-recently-modified-first-design.md`

## Global Constraints

- Migrations are idempotent and use `_addColumnIfNotExists()`; no other existing value changes.
- Null `modified_at` = not modified since it was added.
- TMDb refreshes (`updateTvShowInfo`, `updateMovieRuntime`) never write `modified_at`.
- Sections and their order do not change.
- Dates are stored as `DateTime.now().toIso8601String()`, like the existing ones.

## Review Focus

1. Upgrading a library with watch history: the order reflects it at once (Task 1).
2. A movie and a show sharing a TMDb id: modifying one must not move the other (Tasks 1 and 2).
3. Unmarking something that isn't marked: nothing moves (Task 2).
4. Marking an episode of a show that isn't in the library: still saved, no error (Task 2).
5. Returning to the TV tab after marking an episode: new order, no spinner (Task 3).

---

### Task 1: Column, migration and sort order

**Files:**
- Modify: `lib/core/database/app_database.dart`, `lib/features/library/data/library_repository.dart`
- Test: `test/core/app_database_test.dart`, `test/library/modified_order_test.dart` (new; same setup as `test/tv_shows/watched_counts_test.dart`)

**Interfaces (produces):** column `library.modified_at TEXT`; `getMovies()`, `getTvShows()`, `getAll()` and `exportLibrary()` sorted by it.

- [ ] **Step 1: Write the failing tests**

In `app_database_test.dart`, expect version 7 (and rename the `to v6` tests), and expect `modified_at` in the exact-row assertions: `'2026-02-02T20:00:00.000'` for v5 with its two episodes, the `added_at` value for v1. New tests:

- `v7 fills modified_at from the latest known date`: from a v5 database with
  - show 42 with episodes 1 and 2 => `'2026-02-02T20:00:00.000'`
  - movie 42, `added_at` `'2026-01-05T00:00:00.000'`, `watched_at` null => its `added_at` (not the show's episodes)
  - movie 43, same `added_at`, `watched_at` `'2026-03-01T00:00:00.000'` => its `watched_at`
- `v7 keeps an existing modified_at`: v5 database with the column already added and set to `'2026-05-01T00:00:00.000'` => unchanged.
- `fresh install has the new columns` also covers `modified_at`.

In `modified_order_test.dart`:

- `items never modified are sorted by add date`: add shows 1 then 2 => ids `[2, 1]`.
- `modified items come before older ones`: add shows 1 then 2, set `modified_at` of 1 to `'2100-01-01T00:00:00.000'` by SQL => `[1, 2]` from `getTvShows()` and `getAll()`; same with movies and `getMovies()`.

- [ ] **Step 2: Run** `flutter test test/core/app_database_test.dart test/library`. Expected: FAIL (version 6, no such column).

- [ ] **Step 3: Implement**

Version 7; column in `_onCreate`; `if (oldVersion < 7)` adds it, then runs:

```sql
UPDATE library SET modified_at = MAX(
  added_at,
  COALESCE(watched_at, ''),
  COALESCE((SELECT MAX(w.watched_at) FROM watched_episodes w
    WHERE library.media_type = 'tv' AND w.show_tmdb_id = library.tmdb_id), '')
) WHERE modified_at IS NULL
```

In the repository, one shared constant for the four queries: `COALESCE(modified_at, added_at) DESC, id DESC`. Update their doc comments.

- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(db): store when a library item was last modified`

### Task 2: Record every modification

**Files:**
- Modify: `lib/features/library/data/library_repository.dart`, `lib/features/tv_shows/data/episode_watch_repository.dart`
- Test: `test/library/modified_order_test.dart`

**Interfaces:** consumes the column and order of Task 1. No public signature changes.

- [ ] **Step 1: Write the failing tests**

Each starts with items 1 then 2 added (so 2 is first) and expects `[1, 2]` after acting on 1:

- `marking a movie moves it first`; `unmarking a movie moves it first` (mark 1, mark 2, unmark 1)
- `marking an episode moves the show first`; `unmarking an episode moves the show first` (mark an episode of 1, then of 2, then unmark 1's)
- `marking a season moves the show first`; `unmarking a season moves the show first` (same pattern)

And, expecting `[2, 1]`:

- `an action that changes nothing does not move the item`: on 1, unmark an unwatched movie, an unwatched episode and an unwatched season, and `markSeasonAsWatched(1, 1, [])`
- `a TMDb refresh does not move the item`: `updateTvShowInfo(1, 'Ended', 10)` and `updateMovieRuntime(1, 120)`
- `an episode does not move the movie sharing its id`: movies 1 then 2 and show 1; mark an episode of show 1 => movies still `[2, 1]`

Finally, `an episode of a show missing from the library is saved`: `markAsWatched(99, 1, 1)` => `isWatched(99, 1, 1)` is true.

- [ ] **Step 2: Run** `flutter test test/library`. Expected: the six "moves first" tests FAIL.

- [ ] **Step 3: Implement**

- Movies: write `modified_at` in the same `update` as `watched_at`. Unmarking only matches rows with `watched_at IS NOT NULL`.
- Episodes: private `Future<void> _touchShow(DatabaseExecutor db, int showTmdbId, String now)` updating the `tv` row. The four mark/unmark methods run inside `db.transaction` and call it; unmarking only if the delete removed rows, marking a season only if the list isn't empty.

- [ ] **Step 4: Run** `flutter test test/library test/tv_shows`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(library): record each change made by the user`

### Task 3: Reload the TV list, and docs

**Files:**
- Modify: `lib/features/library/presentation/library_providers.dart`, `CLAUDE.md`
- Test: `test/tv_shows/categorized_shows_test.dart`

**Interfaces:** consumes `episodeWatchRefreshProvider` from `tv_show_providers.dart`.

- [ ] **Step 1: Write the failing widget test** `watching an episode reorders the shows without a spinner`

Library fake with shows 1 and 2, `TvShowsScreen` pumped and settled. Replace the fake's `items` content so that 2 comes before 1, call `toggleEpisode(2, 1, 1, true)` on `episodeWatchNotifierProvider`, then `pump()`: no `CircularProgressIndicator`. After `pumpAndSettle()`, the `MediaPosterCard` widgets' `result.id` read `[2, 1]`.

- [ ] **Step 2: Run** `flutter test test/tv_shows/categorized_shows_test.dart`. Expected: FAIL, order still `[1, 2]`.

- [ ] **Step 3: Implement**: `tvShowsLibraryProvider` also watches `episodeWatchRefreshProvider`. Not a bump of `tvShowsRefreshProvider`, which would also reload the detail screen's library providers.

- [ ] **Step 4: Update `CLAUDE.md`**: database v7 and `modified_at` (meaning of null, upgrade fill), a "Recently modified first" entry with what counts and what doesn't, `library/` in the test folder list.

- [ ] **Step 5: Run** `flutter test && flutter analyze`. Expected: all tests pass; no issue beyond the 19 there before.
- [ ] **Step 6: Commit** `feat(tv): show recently modified items first`

# Popcornd — CLAUDE.md

> **Standing instruction to Claude**: this file is the single source of truth for
> project context across sessions. Whenever a decision changes, a new feature
> lands, an architecture choice shifts, or a dependency is added/removed —
> **update this file in the same session**, in the relevant section below. Don't
> let it drift out of sync with the actual code. If you're not sure whether a
> change is worth documenting here, err on the side of documenting it.

## What this app is

Popcornd is an Android app modeled closely on **TVTime**. Its purpose is to let
the user track the movies and TV shows they've watched.

- For **movies**: mark a movie as watched (and later, rate/review it).
- For **TV shows**: track watch status at a fine grain — the user can mark a
  single episode as watched, or mark a whole season as watched in one action,
  and see aggregate progress per show (e.g. "12/24 episodes watched" or
  "Season 3 complete").
- The app connects to a **public media API** (see below) so the user can search
  for and discover any movie or TV show that exists, rather than the app
  maintaining its own catalog.

This is Mattis's personal project (full-stack dev, Java/Spring Boot + Angular/
React background, based in Nantes). Android only for now — no iOS target.

## Mandatory rules

- **Retrocompatibility is MANDATORY**: Every code change must be backward-compatible
  with existing user data on their devices. Database migrations must be idempotent
  (check if columns/tables exist before creating them). Never assume a fresh install.
  Always use `_addColumnIfNotExists()` helper for ALTER TABLE operations. Test
  migrations mentally against users who have older database versions. Breaking
  existing user data is unacceptable.

## Key decisions

- **Data source: [TMDb](https://www.themoviedb.org/documentation/api)** (The
  Movie Database), REST API v3. Chosen over OMDb/TVmaze because it's free,
  covers both movies and TV, and — critically for this app — exposes full
  season/episode-level data (needed for per-episode watched tracking).
  Requires a free API key from a TMDb account.
- **State management: Riverpod** (`flutter_riverpod`). Current standard
  recommendation for new Flutter apps; good fit for async API-backed state
  (search results, watch-status caches) without heavy boilerplate.
- **Routing: `go_router`**, using a shell route for the persistent bottom
  navigation bar (Movies / TV Shows / Search / Profile).
- **Networking: `dio`**, with a thin `TmdbClient` wrapper that injects the API
  key on every request.
- **JSON models are hand-written** (manual `fromJson`/`toJson`), not generated
  via `json_serializable`/`build_runner`. This was a deliberate simplification
  so the project builds immediately with just `flutter pub get` — no code-gen
  step required. Revisit this if models get complex enough that hand-writing
  becomes error-prone.
- **Local persistence: `sqflite`** (SQLite). User data is stored locally on
  the device in a SQLite database (`popcornd_library.db` in the app's documents
  directory). This ensures the user owns their data — the database file can be
  backed up or exported directly. No code generation required (unlike `drift`),
  keeping the build simple.

## Tech stack

- Flutter (Android target only for now)
- Dart, null-safety, SDK `>=3.3.0 <4.0.0`
- `flutter_riverpod` — state management
- `go_router` — navigation/routing
- `dio` — HTTP client
- `cached_network_image` — poster/backdrop image loading + caching
- `sqflite` + `path_provider` — local SQLite database for user's library
- `flutter_lints` — lint rules (dev dependency)
- `sqflite_common_ffi` — runs SQLite on the host in tests (dev dependency)

## Architecture

Feature-first folder layout under `lib/`:

```
lib/
  main.dart                  — entrypoint, runs the app
  app.dart                   — MaterialApp.router setup, theme, router wiring
  core/
    database/
      app_database.dart         — SQLite database singleton, schema creation
    network/
      tmdb_config.dart          — base URLs, API key retrieval (--dart-define)
      tmdb_client.dart          — dio instance + interceptor for the TMDb key
    router/
      app_router.dart           — go_router config, StatefulShellRoute for bottom nav
    theme/
      app_theme.dart            — dark Material 3 theme
    utils/
      air_dates.dart            — parsing/formatting of TMDb air dates
    widgets/
      shell_scaffold.dart       — bottom nav bar shared by every tab; refreshes shows on the TV Shows tab
  features/
    search/
      data/
        models/media_result.dart    — unified movie/TV search result model
        search_repository.dart      — calls TMDb /search/multi
      presentation/
        search_screen.dart          — search box + results grid
        search_providers.dart       — Riverpod providers for search state
    details/
      presentation/
        media_detail_screen.dart    — unified detail view for movies/TV shows
    library/
      data/
        models/library_item.dart    — saved movie/show model for local DB
        library_repository.dart     — CRUD operations for user's library
      presentation/
        library_providers.dart      — Riverpod providers for library state
    movies/
      data/movie_repository.dart        — fetches movie details from TMDb
      presentation/movies_screen.dart   — grid of user's saved movies
    tv_shows/
      data/
        airing.dart                     — rules for what has aired, show categories
        models/tv_show_detail.dart      — TV show, season, episode models
        tv_show_repository.dart         — fetches TV show details from TMDb
        episode_watch_repository.dart   — CRUD for watched episodes
      presentation/
        tv_shows_screen.dart            — grid of user's saved TV shows
        tv_show_providers.dart          — Riverpod providers for TV show state
        tv_show_refresher.dart          — keeps stored airing progress up to date
        widgets/episodes_section.dart   — seasons and episodes on the detail screen
    profile/
      presentation/profile_screen.dart  — placeholder, not built out yet
  shared/
    widgets/
      media_poster_card.dart  — reusable poster tile (used by search, later by lists)
      media_grid_section.dart — titled section of posters, as a lazy grid sliver (Movies and TV Shows tabs)
    tv_progress_bar.dart    — watch progress bar of a TV show (TV tab, detail screen)
test/
  widget_test.dart            — smoke test that the app boots
  core/, details/, library/, tv_shows/  — unit and widget tests (tv_shows/fakes.dart: fake repositories)
docs/
  solutions/                  — documented solutions to past problems (bugs, best practices), organized by category with YAML frontmatter (module, tags, problem_type)
```

Convention going forward: each new feature gets its own folder under
`lib/features/<feature>/` with `data/` (models, repositories, API calls) and
`presentation/` (screens, widgets, Riverpod providers) subfolders. Shared
widgets that aren't feature-specific go in `lib/shared/widgets/`.

## Current status (as of this session)

Built:
- Project skeleton (`pubspec.yaml`, lint config, `.gitignore`, `README.md`).
- App shell: dark Material 3 theme, `go_router` with a bottom nav bar across
  four tabs (Movies, TV Shows, Search, Profile).
- **Search**: hits TMDb's `/search/multi` endpoint. Shows trending content
  when search is empty. Results displayed as poster cards with title, year,
  and movie/TV badge.
- **Media detail screen**: poster, title, year, rating, overview. For movies:
  "Add to my list" → "Mark as watched" flow. For TV shows: expandable seasons
  with checkable episodes.
- **Local library persistence**: SQLite database (v7) stores movies/shows with
  watch status. Database migrations are idempotent for retrocompatibility.
  v6 adds three nullable columns to `library`, filled for TV shows:
  `aired_episodes`, `last_aired_season`, `last_aired_episode`. Null means
  unknown (not refreshed since the upgrade, or TMDb's data can't settle it),
  and all episodes then count.
  v7 adds `modified_at` to `library`: when the user last changed the item. Null
  means not since it was added. The upgrade fills it from the latest add or
  watch date known.
- **Recently modified first**: within each section of the Movies and TV Shows
  tabs, the item the user changed last comes first (`modified_at`, or `added_at`
  when null). Adding an item and marking or unmarking a movie, episode or season
  count; TMDb refreshes and actions that change nothing don't. The repositories
  write the date in the same transaction as the change: any new user action on
  an item must do so too.
- **Movies tab**: organized into "To Watch" (blue) and "Watched" (green) sections.
- **TV Shows tab**: organized into "Watching" (orange), "Up to Date" (green),
  and "Completed" (purple) sections with color-coded progress bars.
- **Library layout** (both tabs): every title is on one page that scrolls down,
  with a poster grid per section (`MediaGridSection`; 3 columns on phones, more
  on wider screens). No sideways rows. Posters are built lazily, and reloads
  keep the scroll position (`skipLoadingOnReload`).
- **Aired-only status**: counters, progress bars and categories use aired
  episodes only. A show is "Up to Date" when all aired episodes are watched,
  and "Completed" only if it has also ended with nothing left to air. Watched
  episodes that have not aired yet are kept, but not counted until they air.
- **Ended shows with undated episodes** (gaps in TMDb's data; rules in
  `airing.dart`, shared by the TV tab and the detail screen): an ended show with
  as many watched episodes (specials excluded) as its total is "Completed", and
  its counter and bar use those raw numbers (`showProgress`). On the detail
  screen, seasons of an ended show with no next episode treat airing as unknown
  (`seasonAiring`): full episode counts, and undated episodes are covered by
  bulk marking. Future-dated episodes stay locked.
- **Upcoming episodes**: an episode airing after today (device's local date)
  shows its date and a lock, and cannot be marked as watched; one already
  marked can still be unmarked. A season with nothing aired is greyed out and
  locked, with "Coming <date>" when its date is in the future; its undated
  episodes are locked too (in a partly aired season, undated episodes can be
  marked individually). Dates read `Mar 14, 2027`.
- **Episode tracking**: mark individual episodes or entire seasons as watched.
  Dialog prompts to mark previous unwatched episodes/seasons when marking later
  ones. Episode runtime stored for watch time calculation. Bulk marking goes
  through `episodesToMark`: it never rewrites watched rows, and skips future
  episodes and undated ones past the last aired episode (the latter can only
  be marked individually). If a season's episodes can't be loaded, the ones
  cached earlier are used; without any, nothing is marked for that season and a
  SnackBar says so.
- **Refresh policy**: show info and airing progress are fetched again (a) when
  a show is added, (b) once each time the detail screen of a library show is
  opened, and (c) when the TV Shows tab is shown, or the app is resumed on it,
  at most every 6 hours, for shows that may have changed (not ended, airing
  unknown, or episodes left to air). Within those 6 hours, only the shows that
  failed in the last run are retried. A failed refresh leaves the stored values
  and cached data as they are.
- **Profile tab**: shows total watch time stats for TV shows and movies,
  formatted as months/days/hours, with episode/movie counts.
- **Android permissions**: `INTERNET` is declared in the `main` manifest, so
  release builds can reach TMDb (Flutter's template only declares it for debug
  and profile).
- Unit and widget tests, without network access.

**Not built yet**:
1. Data export feature (JSON export for easy backup/portability).
2. Any account/sync story (currently 100% local, single-device, no auth).

## Running the project

See `README.md` for setup steps (getting a TMDb key, generating the Android
platform folder, running the app). The short version:

```
flutter create --platforms android --org com.mattis.popcornd .   # only if android/ is missing
flutter pub get
flutter run --dart-define=TMDB_API_KEY=your_tmdb_key_here
```

## Notes on how this base was built

This scaffold was generated by Claude in a cloud session that had **no shell
access to the local machine** — only the ability to read/write files on it via
a device bridge. That's why:
- The `android/` (and any `ios/`) platform folder is **not** included — it must
  be generated locally by running `flutter create` once (see above), since it
  contains a Gradle wrapper binary and generated files that can't be safely
  hand-authored.
- JSON models are hand-written rather than code-generated, avoiding a
  dependency on running `build_runner` before the project builds.

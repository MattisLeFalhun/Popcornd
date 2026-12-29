# Upcoming release dates: design

Date: 2026-12-29. Status: approved by Mattis on 2026-12-29.

## Intent

Show when announced seasons and episodes come out. The date is purely
informative. Since unaired episodes can't be watched, they must not be
markable, and must not stop a show from being "Up to Date".

## Requirements (from Mattis)

1. An episode whose air date is after today cannot be marked as watched.
2. Known future dates are shown on the episode and/or the season.
3. When every *aired* episode is watched, the show is "Up to Date", even if
   more episodes are announced.
4. A show that was never started never goes past "Watching".

Non-goals: calendar, notifications, movie release dates, offline day-of-release
updates.

Constraint: existing user data must survive. No watched row is ever deleted or
rewritten by this feature.

## Approaches

- **A. Store the last aired position per show (chosen).** TMDb returns it with
  the show details, so it costs one call per show. Offline, the status is as of
  the last refresh.
- **B. Store every episode's air date.** Exact offline, but needs a call per
  season, a new table and sync logic. Only worth it for a calendar or
  notifications.

## Behaviour

"Today" is the device's local date. All rows below were proposed in
conversation and approved by Mattis.

| Case | Result |
|------|--------|
| Episode airs after today | Lock icon, date shown, cannot be marked |
| Episode airs today or earlier | Can be marked |
| Episode has no date | Can be marked (TMDb has gaps on old episodes) |
| Future episode already marked | Kept, can be unmarked, not counted until it airs |
| Mark season / mark previous | Skips future episodes, including in the dialog's count |
| All aired episodes of a season watched | Season shows the green check |
| Season with nothing aired | Greyed out, cannot be marked, "Coming <date>" if known |
| Ended show with episodes still to air | "Up to Date", then "Completed" once all are aired and watched |
| Ended show with as many watched episodes (specials excluded) as its total, whatever their dates | "Completed"; the counter and bar use the watched count over the total |
| Seasons of an ended show with no next episode | Airing is treated as unknown: full episode counts, undated episodes covered by "mark season" and "mark previous". Future-dated episodes stay locked and are never marked |
| Show never started (no aired episode watched), including one with nothing aired yet | Always "Watching", never "Up to Date" or "Completed" (except an ended show with every episode watched, above) |

Season subtitle: `5/5 aired · 8 episodes`; unchanged (`8/8 episodes`) when the
whole season has aired. Dates use the UI's English style: `Mar 14, 2027`.
Show-level progress (bars and the `x/y` counter) uses aired episodes.

## Data

- Models: parse `air_date` on seasons, plus `last_episode_to_air` and
  `next_episode_to_air` on the show.
- Aired count: episodes in seasons before the last aired one, plus the last
  aired episode number, capped at that season's episode count. Specials
  (season 0) stay excluded.
- If `next_episode_to_air` is dated today or earlier, TMDb is lagging: fetch
  that season once and count from its episode dates.
- Database v6: nullable `aired_episodes`, `last_aired_season` and
  `last_aired_episode` on `library`, added in both `_onCreate` and `_onUpgrade`
  (the latter with `_addColumnIfNotExists`).
- `aired_episodes` null means "not refreshed yet": fall back to the current
  `total_episodes` behaviour. Zero means nothing has aired.
- Watched counts used for progress include only episodes up to the last aired
  position. Profile statistics are unchanged.

## Refresh

- On opening the TV Shows tab, or resuming the app on it: refresh shows that aren't ended, plus any show
  with a null `aired_episodes` or with episodes still to air. At most once every 6 hours per app session,
  a few requests at a time. Shows that failed in the last run are retried, alone,
  the next time within those 6 hours.
- On opening a show's detail screen: refetch and save that show.
- Runs in the background. On failure, stored values stay as they are.

## Builder's calls

- Aired/date logic goes in pure functions that take "today" as a parameter, so
  it can be unit-tested without a clock or a database.
- A small hand-written date formatter; no `intl` dependency.
- Tests cover parsing, date boundaries, aired counts, categories, season
  marking and the locked episode tile.
- `CLAUDE.md` is updated in the same change (database v6, feature, behaviour).

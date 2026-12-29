# Recently modified first: design

Date: 2026-12-29. Status: approved by Mattis on 2026-12-29.

## Intent

The movie or show the user modified last comes first in its tab, so what they
are currently watching is always within reach.

## Behaviour

- Counts as a modification: adding an item; marking or unmarking a movie, an
  episode or a season, including "mark previous".
- Does not count: background TMDb refreshes, opening a page, an action that
  changes nothing.
- The sections and their order do not change. The last modified item comes
  first within its section (left of the row). If its category changes, it comes
  first in the new section.

Non-goals: sort options, showing the date, scrolling the row back to its start.

## Approaches

- **Store `modified_at` on each library row (chosen).** Covers every action.
  Costs a migration.
- **Derive the order from watch dates.** No migration, but unmarking erases
  those dates, so it can't count as a modification.
- **SQLite triggers.** Can't be forgotten by future code, but hide the logic
  from the Dart code.

## Data

- Database v7: nullable `library.modified_at TEXT`, added with
  `_addColumnIfNotExists()`. Null means "not modified since it was added".
- The upgrade fills it, where null, with the latest of the add date, the
  movie's watch date and the show's episode watch dates. Past unmarking can't
  be recovered.
- Lists sort by `modified_at`, or `added_at` when null, newest first.
- The date is written in the same transaction as the watch change.
- No other existing value is changed.

## Left to the builder

Watching an episode must reload the TV list, which today only reloads when the
library itself changes. No spinner may flash.

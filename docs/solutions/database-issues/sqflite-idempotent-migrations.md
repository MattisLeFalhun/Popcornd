---
title: SQLite migrations must be idempotent in sqflite
date: 2026-10-17
category: database-issues
module: core/database
problem_type: database_issue
component: database
symptoms:
  - "DatabaseException (duplicate column name: runtime)"
  - App crashes on launch for users upgrading from older database versions
root_cause: config_error
resolution_type: code_fix
severity: high
tags: [sqflite, sqlite, migration, flutter, retrocompatibility]
---

# SQLite migrations must be idempotent in sqflite

## Problem

When users with existing app installations (older database versions) upgraded the app, the database migration failed with a "duplicate column name" error. The app crashed on launch, making it unusable for existing users while working fine for new installations.

## Symptoms

- `DatabaseException (duplicate column name: runtime)` on app launch
- App works on fresh install but crashes for users upgrading from older versions
- Error occurs during the `onUpgrade` callback in sqflite's `openDatabase`

## What Didn't Work

The initial implementation used raw `ALTER TABLE ADD COLUMN` statements in the `onUpgrade` callback without any guards:

```dart
// Broken: fails if column already exists
Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
  if (oldVersion < 4) {
    await db.execute('ALTER TABLE library ADD COLUMN runtime INTEGER');
    await db.execute('ALTER TABLE library ADD COLUMN watched_at TEXT');
  }
}
```

This fails because:
1. SQLite's `ALTER TABLE ADD COLUMN` throws an error if the column already exists
2. The `onUpgrade` callback runs for *any* user upgrading from *any* older version
3. Users who upgraded through intermediate versions may already have some columns

## Solution

Add a helper function that checks column existence before running `ALTER TABLE`:

```dart
/// Safely adds a column to a table if it doesn't already exist.
Future<void> _addColumnIfNotExists(
  Database db,
  String table,
  String column,
  String type,
) async {
  final columns = await db.rawQuery('PRAGMA table_info($table)');
  final columnExists = columns.any((c) => c['name'] == column);
  if (!columnExists) {
    await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }
}
```

Then use it in migrations:

```dart
Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
  if (oldVersion < 4) {
    await _addColumnIfNotExists(db, 'library', 'runtime', 'INTEGER');
    await _addColumnIfNotExists(db, 'library', 'watched_at', 'TEXT');
  }
}
```

## Why This Works

SQLite's `PRAGMA table_info(table_name)` returns a list of all columns in a table, each with metadata including the column name. By querying this before `ALTER TABLE`, we can safely skip columns that already exist.

The root cause is that sqflite's `onUpgrade` is designed to handle *any* upgrade path (v1→v5, v2→v5, v3→v5, etc.), not just the sequential path the developer tested. A user who installed at v2 and skipped v3 has a different schema state than a user who installed at v1 and upgraded through every version.

## Prevention

1. **Always use `_addColumnIfNotExists()` for `ALTER TABLE ADD COLUMN`** — never run raw `ALTER TABLE` in migrations
2. **Apply the same pattern for table creation**: check `sqlite_master` before `CREATE TABLE`
   ```dart
   final tables = await db.rawQuery(
     "SELECT name FROM sqlite_master WHERE type='table' AND name='watched_episodes'",
   );
   if (tables.isEmpty) {
     await _createWatchedEpisodesTable(db);
   }
   ```
3. **Test migrations against multiple starting versions** — not just fresh installs
4. **Document retrocompatibility as a mandatory rule** — added to CLAUDE.md for this project

## Related Issues

- Commit `aa9326c`: fix(database): make migrations idempotent for retrocompatibility
- CLAUDE.md now contains a mandatory retrocompatibility rule for all database changes

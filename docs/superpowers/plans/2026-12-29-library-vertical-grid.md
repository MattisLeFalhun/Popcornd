# Library Vertical Grid Implementation Plan

**Goal:** show every saved movie and show on one vertically scrolling page per tab.

**Architecture:** a shared sliver widget renders a section (header + lazy grid).
Both screens put their sections in a `CustomScrollView`.

**Tech Stack:** Flutter slivers, no new dependency.

**Spec:** `docs/superpowers/specs/2026-12-29-library-vertical-grid-design.md`

## Review Focus
- Large library: only the visible posters are built.
- Narrow (320) and usual (360, 430) phones: 3 columns; wide screens: more.
- Reload while scrolled down: position kept.
- TV cards keep their progress bar.

### Task 1: Section widget, used by both tabs

**Files:**
- Create: `lib/shared/widgets/media_grid_section.dart`
- Modify: `lib/features/movies/presentation/movies_screen.dart`,
  `lib/features/tv_shows/presentation/tv_shows_screen.dart`, `CLAUDE.md`
- Test: `test/library/library_grid_test.dart`

**Interfaces:** `MediaGridSection({required String title, required Color color,
required int itemCount, required NullableIndexedWidgetBuilder itemBuilder})`,
a sliver.

- [x] Write the tests: no horizontal list, last title reachable by scrolling
  down, columns per width, lazy building, scroll position kept on reload.
- [x] Run them: they fail on the horizontal rows.
- [x] Implement the widget (max tile width 136, spacing 8, ratio 0.55) and use
  it in both screens; `skipLoadingOnReload: true` on the Movies tab.
- [x] Run the full tests and `flutter analyze`.
- [x] Update `CLAUDE.md` and commit.

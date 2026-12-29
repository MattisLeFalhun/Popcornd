# Library vertical grid: design

**Why:** the Movies and TV Shows tabs hide most titles in rows that slide
sideways. Every title should be on the page, reached by scrolling down.

**Goals**
- Both tabs keep their sections, headers and counts; each row becomes a poster
  grid, and only the page scrolls.
- Three columns on phones, more on wider screens.
- Cards are unchanged: TV progress bar, tap opens the detail screen.
- Posters are built as they scroll into view.
- Returning to a tab after a change keeps the scroll position.

**Non-goals:** merging the tabs, changing the order or the sections, sorting,
filtering, any database change.

**Approaches**
1. *Slivers: one scroll view, one lazy grid per section* (picked). Stays fast
   with a large library.
2. *Shrink-wrapped `GridView` in the current `ListView`.* Smaller change, but
   builds every poster of a section at once.
3. *One merged tab for movies and shows.* Different sections, and the bottom
   navigation would have to change.

**Builder's calls:** poster shape and spacing match Search (ratio 0.55, spacing
8). The section widget is shared by both tabs. The Movies tab no longer shows
its spinner on reload, as it would reset the scroll position.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/features/library/data/models/library_item.dart';
import 'package:popcornd/features/library/presentation/library_providers.dart';
import 'package:popcornd/features/movies/presentation/movies_screen.dart';
import 'package:popcornd/features/search/data/models/media_result.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_shows_screen.dart';
import 'package:popcornd/shared/widgets/media_poster_card.dart';
import 'package:popcornd/shared/widgets/tv_progress_bar.dart';

import '../tv_shows/fakes.dart';

LibraryItem _movie(int id, {bool watched = false}) => LibraryItem(
      id: id,
      tmdbId: id,
      mediaType: MediaType.movie,
      title: 'Movie $id',
      overview: '',
      posterPath: null,
      year: 2020,
      voteAverage: 7,
      addedAt: DateTime(2026),
      watchedAt: watched ? DateTime(2026) : null,
    );

class _FakeLibrary extends FakeLibraryRepository {
  _FakeLibrary({this.movies = const [], List<LibraryItem> shows = const []})
      : super(shows);

  final List<LibraryItem> movies;

  @override
  Future<List<LibraryItem>> getMovies() async => movies;
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget screen,
    _FakeLibrary library, {
    double width = 360,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: fakeOverrides(library: library, tmdb: FakeTvShowRepository()),
      child: MaterialApp(home: screen),
    ));
    await tester.pumpAndSettle();
  }

  void expectOnlyVertical(WidgetTester tester) {
    for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
      expect(axisDirectionToAxis(s.axisDirection), Axis.vertical);
    }
    expect(find.byType(Scrollable), findsOneWidget);
  }

  /// Number of cards on the first line of posters.
  int columns(WidgetTester tester) {
    final tops = [
      for (final card in find.byType(MediaPosterCard).evaluate())
        tester.getTopLeft(find.byWidget(card.widget)).dy,
    ];
    return tops.where((top) => top == tops.first).length;
  }

  testWidgets('movies: scrolling down reaches every section', (tester) async {
    await pump(
      tester,
      const MoviesScreen(),
      _FakeLibrary(movies: [
        for (var i = 1; i <= 20; i++) _movie(i),
        for (var i = 21; i <= 40; i++) _movie(i, watched: true),
      ]),
    );

    expectOnlyVertical(tester);
    expect(find.text('To Watch'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Watched'), 200);
    await tester.scrollUntilVisible(find.text('Movie 40'), 200);
    expect(find.text('Movie 40'), findsOneWidget);
  });

  testWidgets('shows: scrolling down reaches the last one, with its bar',
      (tester) async {
    await pump(
      tester,
      const TvShowsScreen(),
      _FakeLibrary(shows: [
        for (var i = 1; i <= 40; i++) libraryShow(i, total: 10, aired: 5),
      ]),
    );

    expectOnlyVertical(tester);
    expect(find.text('Watching'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Show 40'), 200);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('Show 40'),
          matching: find.byType(MediaPosterCard),
        ),
        matching: find.byType(TvProgressBar),
      ),
      findsOneWidget,
    );
  });

  for (final (width, expected) in [(320.0, 3), (360.0, 3), (430.0, 3)]) {
    testWidgets('$expected columns at width $width', (tester) async {
      await pump(tester, const MoviesScreen(),
          _FakeLibrary(movies: [for (var i = 1; i <= 20; i++) _movie(i)]),
          width: width);
      expect(columns(tester), expected);
    });
  }

  testWidgets('more columns on a wide screen', (tester) async {
    await pump(tester, const MoviesScreen(),
        _FakeLibrary(movies: [for (var i = 1; i <= 20; i++) _movie(i)]),
        width: 800);
    expect(columns(tester), greaterThan(3));
  });

  testWidgets('only builds the posters near the screen', (tester) async {
    await pump(tester, const MoviesScreen(),
        _FakeLibrary(movies: [for (var i = 1; i <= 500; i++) _movie(i)]));
    // More than the 3 a sideways row shows, far fewer than all of them.
    expect(find.byType(MediaPosterCard).evaluate().length,
        inInclusiveRange(9, 30));
  });

  testWidgets('movies: a reload keeps the scroll position', (tester) async {
    await pump(tester, const MoviesScreen(),
        _FakeLibrary(movies: [for (var i = 1; i <= 60; i++) _movie(i)]));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    double offset() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;
    final before = offset();
    expect(before, greaterThan(500));

    ProviderScope.containerOf(tester.element(find.byType(MoviesScreen)))
        .read(moviesRefreshProvider.notifier)
        .state++;
    await tester.pumpAndSettle();
    expect(offset(), before);
  });
}

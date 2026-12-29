import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/features/details/presentation/media_detail_screen.dart';
import 'package:popcornd/features/search/data/models/media_result.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_providers.dart';
import 'package:popcornd/shared/widgets/tv_progress_bar.dart';

import '../tv_shows/fakes.dart';

const _media = MediaResult(
  id: 1,
  mediaType: MediaType.tvShow,
  title: 'Show 1',
  overview: '',
  posterPath: null,
  year: 2020,
  voteAverage: 7,
);

void main() {
  late FakeLibraryRepository library;
  late FakeTvShowRepository tmdb;
  late FakeEpisodeWatchRepository episodes;
  late ProviderContainer container;

  setUp(() {
    library = FakeLibraryRepository([libraryShow(1)]);
    tmdb = FakeTvShowRepository();
    episodes = FakeEpisodeWatchRepository();
    // Ten episodes, four aired.
    tmdb.details[1] = showDetail(1, aired: 4);
    container = ProviderContainer(
      overrides:
          fakeOverrides(library: library, tmdb: tmdb, episodes: episodes),
    );
    addTearDown(container.dispose);
  });

  /// As after an earlier visit to the screen.
  Future<void> cacheShow() => container.read(showAiringProvider(1).future);

  Future<void> openScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: MediaDetailScreen(media: _media)),
    ));
  }

  testWidgets('opening a show refreshes exactly once and keeps an expanded '
      'season open', (tester) async {
    await cacheShow();
    final gate = Completer<void>();
    tmdb.gate = gate.future;
    tmdb.requested.clear();
    tmdb.seasons[1] = season(10, episodes: [episode(1, '2026-01-01')]);

    await openScreen(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Season 1'));
    await tester.pumpAndSettle();
    expect(find.text('E1: Episode 1'), findsOneWidget);

    gate.complete();
    // The refresh reloads the library providers: nothing may flash meanwhile.
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('E1: Episode 1'), findsOneWidget);
    }
    await tester.pumpAndSettle();

    expect(library.updates, 1);
    expect(tmdb.requested, [1]);
  });

  testWidgets('a show that is not in the library is not refreshed',
      (tester) async {
    library.items.clear();

    await openScreen(tester);
    await tester.pumpAndSettle();

    expect(tmdb.requested, isEmpty);
    expect(library.updates, 0);
  });

  testWidgets('failed refresh keeps showing cached seasons', (tester) async {
    await cacheShow();
    tmdb.failing.add(1);
    tmdb.requested.clear();

    await openScreen(tester);
    await tester.pumpAndSettle();

    expect(tmdb.requested, [1]);
    expect(container.read(tvShowDetailProvider(1)).hasError, isTrue);
    expect(find.text('Season 1'), findsOneWidget);
    expect(find.text('0/4'), findsOneWidget);
    expect(find.byType(TvProgressBar), findsOneWidget);
    expect(find.textContaining('Error'), findsNothing);
  });

  testWidgets('progress bar of a caught-up show counts aired episodes, and is '
      'purple only once completed', (tester) async {
    // Over, yet TMDb has no dates for its last six episodes.
    tmdb.details[1] = showDetail(1, aired: 4, status: 'Ended');
    episodes.watched.addAll({for (var n = 1; n <= 4; n++) (1, n)});

    await openScreen(tester);
    await tester.pumpAndSettle();

    var bar = tester.widget<TvProgressBar>(find.byType(TvProgressBar));
    expect((bar.watchedCount, bar.totalCount, bar.isEnded), (4, 4, false));

    episodes.watched.addAll({for (var n = 5; n <= 10; n++) (1, n)});
    container.read(episodeWatchRefreshProvider.notifier).state++;
    await tester.pumpAndSettle();

    bar = tester.widget<TvProgressBar>(find.byType(TvProgressBar));
    expect((bar.watchedCount, bar.totalCount, bar.isEnded), (10, 10, true));
    expect(find.text('10/10'), findsOneWidget);
  });
}

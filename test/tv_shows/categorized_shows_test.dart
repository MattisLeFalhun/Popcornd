import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/features/library/presentation/library_providers.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_providers.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_refresher.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_shows_screen.dart';
import 'package:popcornd/shared/widgets/media_poster_card.dart';
import 'package:popcornd/shared/widgets/tv_progress_bar.dart';

import 'fakes.dart';

void main() {
  late FakeLibraryRepository library;
  late FakeTvShowRepository tmdb;
  late FakeEpisodeWatchRepository episodes;

  setUp(() {
    library = FakeLibraryRepository([libraryShow(1)]);
    tmdb = FakeTvShowRepository();
    episodes = FakeEpisodeWatchRepository();
  });

  List<Override> overrides() =>
      fakeOverrides(library: library, tmdb: tmdb, episodes: episodes);

  ProviderContainer makeContainer() {
    final container = ProviderContainer(overrides: overrides());
    addTearDown(container.dispose);
    container.listen(categorizedTvShowsProvider, (_, __) {});
    return container;
  }

  Future<CategorizedTvShow> categorized(ProviderContainer container) async {
    await container.read(tvShowsLibraryProvider.future);
    await container.read(allWatchedCountsProvider.future);
    final byCategory = await container.read(categorizedTvShowsProvider.future);
    return byCategory.values.expand((shows) => shows).single;
  }

  test('all aired episodes watched => upToDate; new episode aired => back to '
      'watching', () async {
    final container = makeContainer();
    final refresher = container.read(tvShowRefresherProvider);
    episodes.counts[1] = (aired: 4, all: 4);

    tmdb.details[1] = showDetail(1, aired: 4);
    await refresher.refreshShow(1);
    var show = await categorized(container);
    expect(show.category, TvShowCategory.upToDate);
    expect(show.watchedCount, 4);

    tmdb.details[1] = showDetail(1, aired: 5);
    await refresher.refreshShow(1);
    show = await categorized(container);
    expect(show.category, TvShowCategory.watching);
  });

  test('never started show with nothing aired => watching', () async {
    library = FakeLibraryRepository([libraryShow(1, total: 10, aired: 0)]);

    final show = await categorized(makeContainer());

    expect(show.category, TvShowCategory.watching);
    expect(show.watchedCount, 0);
  });

  testWidgets('progress bar measures against aired episodes', (tester) async {
    library = FakeLibraryRepository(
        [libraryShow(1, status: 'Ended', total: 10, aired: 4)]);
    episodes.counts[1] = (aired: 4, all: 4);

    await tester.pumpWidget(ProviderScope(
      overrides: overrides(),
      child: const MaterialApp(home: TvShowsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Up to Date'), findsOneWidget);
    final bar = tester.widget<TvProgressBar>(find.byType(TvProgressBar));
    expect(bar.totalCount, 4);
    expect(bar.isEnded, isFalse);
  });

  testWidgets('ended show with every episode watched is completed even if some '
      'are not known to have aired', (tester) async {
    library = FakeLibraryRepository(
        [libraryShow(1, status: 'Ended', total: 20, aired: 10)]);
    episodes.counts[1] = (aired: 10, all: 20);

    await tester.pumpWidget(ProviderScope(
      overrides: overrides(),
      child: const MaterialApp(home: TvShowsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Completed'), findsOneWidget);
    final bar = tester.widget<TvProgressBar>(find.byType(TvProgressBar));
    expect((bar.watchedCount, bar.totalCount, bar.isEnded), (20, 20, true));
  });

  testWidgets('a library refresh does not flash a spinner', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(),
      child: const MaterialApp(home: TvShowsScreen()),
    ));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
        tester.element(find.byType(TvShowsScreen)));
    container.read(tvShowsRefreshProvider.notifier).state++;
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('watching an episode reorders the shows without a spinner',
      (tester) async {
    library = FakeLibraryRepository([libraryShow(1), libraryShow(2)]);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides(),
      child: const MaterialApp(home: TvShowsScreen()),
    ));
    await tester.pumpAndSettle();
    List<int> shown() => tester
        .widgetList<MediaPosterCard>(find.byType(MediaPosterCard))
        .map((card) => card.result.id)
        .toList();
    expect(shown(), [1, 2]);

    // The order the database returns once show 2 has been modified.
    library.items[1] = library.items.remove(1)!;
    final container = ProviderScope.containerOf(
        tester.element(find.byType(TvShowsScreen)));
    await container
        .read(episodeWatchNotifierProvider)
        .toggleEpisode(2, 1, 1, true);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.pumpAndSettle();
    expect(shown(), [2, 1]);
  });
}

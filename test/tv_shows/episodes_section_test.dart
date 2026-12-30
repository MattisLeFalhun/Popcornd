import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/features/tv_shows/data/models/tv_show_detail.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_providers.dart';
import 'package:popcornd/features/tv_shows/presentation/widgets/episodes_section.dart';

import 'fakes.dart';

/// Today, per the fake clock, is 2026-12-29.
void main() {
  late FakeTvShowRepository tmdb;
  late FakeEpisodeWatchRepository episodes;

  setUp(() {
    tmdb = FakeTvShowRepository();
    episodes = FakeEpisodeWatchRepository();
  });

  Episode ep(int season, int number, String? airDate) => Episode(
        id: season * 100 + number,
        episodeNumber: number,
        seasonNumber: season,
        name: 'Ep $season-$number',
        overview: '',
        stillPath: null,
        airDate: airDate,
        runtime: 42,
      );

  Season seasonOf(int number, List<Episode> list, {String? airDate}) => Season(
        id: number,
        seasonNumber: number,
        name: 'Season $number',
        overview: '',
        episodeCount: list.length,
        posterPath: null,
        airDate: airDate,
        episodes: list,
      );

  /// Serves a show made of [seasons], aired up to [last].
  void serve(
    List<Season> seasons, {
    required (int, int) last,
    String status = 'Returning Series',
    EpisodeToAir? next,
  }) {
    tmdb.details[1] = TvShowDetail(
      id: 1,
      name: 'Show',
      overview: '',
      posterPath: null,
      seasons: seasons,
      numberOfSeasons: seasons.length,
      numberOfEpisodes: seasons.fold(0, (sum, s) => sum + s.episodeCount),
      status: status,
      nextEpisodeToAir: next,
      lastEpisodeToAir: EpisodeToAir(
        seasonNumber: last.$1,
        episodeNumber: last.$2,
        airDate: '2026-12-01',
      ),
    );
    for (final s in seasons) {
      tmdb.numberedSeasons[(1, s.seasonNumber)] = s;
    }
  }

  /// Five aired episodes, then [upcoming] ones.
  Season firstSeason([List<String?> upcoming = const [
    '2027-01-05',
    '2027-01-12',
    '2027-01-19',
  ]]) =>
      seasonOf(1, [
        for (var n = 1; n <= 5; n++) ep(1, n, '2026-11-0$n'),
        for (var i = 0; i < upcoming.length; i++) ep(1, 6 + i, upcoming[i]),
      ]);

  Widget app(Widget body) => ProviderScope(
        overrides: fakeOverrides(
          library: FakeLibraryRepository([]),
          tmdb: tmdb,
          episodes: episodes,
        ),
        child: MaterialApp(home: Scaffold(body: body)),
      );

  Future<void> pumpSection(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        app(const SingleChildScrollView(child: EpisodesSection(showId: 1))));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder tile(String title) => find.widgetWithText(ListTile, title);

  Finder episodeTile(int season, int number) =>
      tile('E$number: Ep $season-$number');

  Finder iconIn(Finder tile, IconData icon) =>
      find.descendant(of: tile, matching: find.byIcon(icon));

  Finder textIn(Finder tile, String text) =>
      find.descendant(of: tile, matching: find.text(text));

  const unchecked = Icons.radio_button_unchecked;

  testWidgets('future episode shows its date and a lock, and tapping marks '
      'nothing', (tester) async {
    serve([firstSeason()], last: (1, 5));
    await pumpSection(tester);
    await tap(tester, find.text('Season 1'));

    final future = episodeTile(1, 6);
    expect(textIn(future, 'Jan 5, 2027'), findsOneWidget);
    expect(textIn(episodeTile(1, 5), '42 min'), findsOneWidget);
    expect(iconIn(future, unchecked), findsNothing);

    await tap(tester, iconIn(future, Icons.lock_outline));
    expect(episodes.written, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('episode airing today and undated episode can be marked',
      (tester) async {
    serve([firstSeason(['2026-12-29', null])], last: (1, 5));
    episodes.watched.addAll({for (var n = 1; n <= 5; n++) (1, n)});
    await pumpSection(tester);
    await tap(tester, find.text('Season 1'));

    await tap(tester, iconIn(episodeTile(1, 6), unchecked));
    await tap(tester, iconIn(episodeTile(1, 7), unchecked));

    expect(episodes.written, [(1, 6), (1, 7)]);
  });

  testWidgets('already marked future episode can be unmarked', (tester) async {
    serve([firstSeason()], last: (1, 5));
    episodes.watched.add((1, 6));
    await pumpSection(tester);
    // Not counted until it airs.
    expect(find.text('0/5'), findsOneWidget);
    await tap(tester, find.text('Season 1'));

    await tap(tester, iconIn(episodeTile(1, 6), Icons.check_circle));

    expect(episodes.watched, isEmpty);
    expect(iconIn(episodeTile(1, 6), Icons.lock_outline), findsOneWidget);
  });

  testWidgets('partly aired season reads "5/5 aired · 8 episodes" with a '
      'green check', (tester) async {
    serve([firstSeason()], last: (1, 5));
    episodes.watched.addAll({for (var n = 1; n <= 5; n++) (1, n)});
    await pumpSection(tester);

    final season = tile('Season 1');
    expect(textIn(season, '5/5 aired · 8 episodes'), findsOneWidget);
    expect(iconIn(season, Icons.check_circle), findsOneWidget);
    expect(find.text('5/5'), findsOneWidget);
  });

  testWidgets('fully aired season reads "1/2 episodes"', (tester) async {
    serve([
      seasonOf(1, [ep(1, 1, '2026-01-01'), ep(1, 2, '2026-01-08')]),
    ], last: (1, 2));
    episodes.watched.add((1, 1));
    await pumpSection(tester);

    expect(textIn(tile('Season 1'), '1/2 episodes'), findsOneWidget);
  });

  testWidgets('unaired season reads "Coming Sep 2, 2027" and cannot be marked',
      (tester) async {
    serve([
      firstSeason(const []),
      seasonOf(2, [ep(2, 1, '2027-09-02')], airDate: '2027-09-02'),
      seasonOf(3, [ep(3, 1, null), ep(3, 2, null)]),
    ], last: (1, 5));
    await pumpSection(tester);

    final season = tile('Season 2');
    expect(textIn(season, 'Coming Sep 2, 2027'), findsOneWidget);
    expect(textIn(tile('Season 3'), '2 episodes'), findsOneWidget);
    expect(iconIn(season, unchecked), findsNothing);
    expect(tester.widget<ListTile>(season).textColor, Colors.grey);

    // Tapping the lock only expands the season.
    await tap(tester, iconIn(season, Icons.lock_outline));
    expect(episodes.written, isEmpty);
    expect(episodeTile(2, 1), findsOneWidget);
  });

  testWidgets('undated episodes of an unaired season are locked',
      (tester) async {
    serve([
      firstSeason(const []),
      seasonOf(2, [ep(2, 1, null), ep(2, 2, '')]),
    ], last: (1, 5));
    await pumpSection(tester);
    await tap(tester, find.text('Season 2'));

    for (final number in [1, 2]) {
      final episode = episodeTile(2, number);
      expect(iconIn(episode, unchecked), findsNothing);
      await tap(tester, iconIn(episode, Icons.lock_outline));
    }
    expect(episodes.written, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('already marked undated episode of an unaired season can be '
      'unmarked', (tester) async {
    serve([
      firstSeason(const []),
      seasonOf(2, [ep(2, 1, null)]),
    ], last: (1, 5));
    episodes.watched.add((2, 1));
    await pumpSection(tester);
    await tap(tester, find.text('Season 2'));

    await tap(tester, iconIn(episodeTile(2, 1), Icons.check_circle));

    expect(episodes.watched, isEmpty);
    expect(iconIn(episodeTile(2, 1), Icons.lock_outline), findsOneWidget);
  });

  testWidgets('marking a season marks only unwatched aired episodes',
      (tester) async {
    serve([firstSeason(['2027-01-05', null])], last: (1, 5));
    episodes.watched.add((1, 2));
    await pumpSection(tester);

    await tap(tester, iconIn(tile('Season 1'), unchecked));

    expect(episodes.written, [(1, 1), (1, 3), (1, 4), (1, 5)]);
    expect(episodes.runtimes,
        {(1, 1): 42, (1, 3): 42, (1, 4): 42, (1, 5): 42});
  });

  group('ended show with undated later episodes', () {
    final dated = seasonOf(1, [ep(1, 1, '2025-01-01'), ep(1, 2, '2025-01-08')]);
    final undated = seasonOf(2, [ep(2, 1, null), ep(2, 2, null)]);
    const all = {(1, 1), (1, 2), (2, 1), (2, 2)};

    testWidgets('counts every episode once all are watched', (tester) async {
      serve([dated, undated], last: (1, 2), status: 'Ended');
      episodes.watched.addAll(all);
      await pumpSection(tester);

      expect(find.text('4/4'), findsOneWidget);
      final season = tile('Season 2');
      expect(textIn(season, '2/2 episodes'), findsOneWidget);
      expect(iconIn(season, Icons.check_circle), findsOneWidget);
    });

    testWidgets('counts aired episodes only until then', (tester) async {
      serve([dated, undated], last: (1, 2), status: 'Canceled');
      episodes.watched.addAll({(1, 1), (1, 2)});
      await pumpSection(tester);

      expect(find.text('2/2'), findsOneWidget);
      expect(textIn(tile('Season 2'), '0/2 episodes'), findsOneWidget);
    });

    testWidgets('an undated season can be marked, future episodes excepted',
        (tester) async {
      serve([
        dated,
        seasonOf(2, [ep(2, 1, null), ep(2, 2, null), ep(2, 3, '2027-01-05')]),
      ], last: (1, 2), status: 'Ended');
      episodes.watched.addAll({(1, 1), (1, 2)});
      await pumpSection(tester);

      await tap(tester, iconIn(tile('Season 2'), unchecked));
      expect(episodes.written, [(2, 1), (2, 2)]);

      await tap(tester, find.text('Season 2'));
      expect(iconIn(episodeTile(2, 3), Icons.lock_outline), findsOneWidget);
    });

    testWidgets('"mark previous" covers undated seasons', (tester) async {
      serve([dated, undated, seasonOf(3, [ep(3, 1, null)])],
          last: (1, 2), status: 'Ended');
      episodes.watched.addAll({(1, 1), (1, 2)});
      await pumpSection(tester);
      await tap(tester, find.text('Season 3'));

      await tap(tester, iconIn(episodeTile(3, 1), unchecked));
      expect(
        find.text('You have 2 unwatched episodes in 1 previous season. '
            'Mark them as watched too?'),
        findsOneWidget,
      );
      await tap(tester, find.text('Yes, mark all'));

      expect(episodes.written, [(2, 1), (2, 2), (3, 1)]);
    });

    testWidgets('undated seasons stay locked while an episode is scheduled',
        (tester) async {
      serve(
        [dated, undated],
        last: (1, 2),
        status: 'Ended',
        next: const EpisodeToAir(
          seasonNumber: 2,
          episodeNumber: 1,
          airDate: '2027-01-05',
        ),
      );
      await pumpSection(tester);

      expect(iconIn(tile('Season 2'), Icons.lock_outline), findsOneWidget);
    });
  });

  group('marking offline', () {
    const message = "Couldn't load episodes. Check your connection.";

    test('uses the episodes known before a failed refetch', () async {
      serve([firstSeason()], last: (1, 5));
      final container = ProviderContainer(
        overrides: fakeOverrides(
          library: FakeLibraryRepository([]),
          tmdb: tmdb,
          episodes: episodes,
        ),
      );
      addTearDown(container.dispose);
      final provider = seasonDetailProvider((showId: 1, seasonNumber: 1));
      await container.read(provider.future);
      final airing = await container.read(showAiringProvider(1).future);

      tmdb.failSeasons = true;
      container.invalidate(provider);
      await container
          .read(episodeWatchNotifierProvider)
          .markAiredEpisodes(1, 1, airing);

      expect(tmdb.seasonRequests, 2);
      expect(episodes.written, [for (var n = 1; n <= 5; n++) (1, n)]);
    });

    testWidgets('says so and marks nothing when no episodes are known, then '
        'works once back online', (tester) async {
      serve([firstSeason()], last: (1, 5));
      tmdb.failSeasons = true;
      await pumpSection(tester);

      await tap(tester, iconIn(tile('Season 1'), unchecked));
      expect(find.text(message), findsOneWidget);
      expect(episodes.written, isEmpty);

      tmdb.failSeasons = false;
      await tap(tester, iconIn(tile('Season 1'), unchecked));
      expect(episodes.written, [for (var n = 1; n <= 5; n++) (1, n)]);
    });

    testWidgets('still marks the tapped episode when a previous season cannot '
        'be loaded', (tester) async {
      serve([
        seasonOf(1, [ep(1, 1, '2025-01-01')]),
        seasonOf(2, [ep(2, 1, '2026-01-01')]),
      ], last: (2, 1));
      await pumpSection(tester);
      await tap(tester, find.text('Season 2'));
      tmdb.failSeasons = true;

      await tap(tester, iconIn(episodeTile(2, 1), unchecked));
      await tap(tester, find.text('Yes, mark all'));

      expect(find.text(message), findsOneWidget);
      expect(episodes.written, [(2, 1)]);
    });
  });

  testWidgets('marking previous seasons leaves watched rows alone',
      (tester) async {
    serve([
      seasonOf(1, [ep(1, 1, '2025-01-01'), ep(1, 2, '2025-01-08')]),
      seasonOf(2, [ep(2, 1, '2026-01-01'), ep(2, 2, '2027-01-08')]),
    ], last: (2, 1));
    episodes.watched.add((1, 1));
    await pumpSection(tester);

    await tap(tester, iconIn(tile('Season 2'), unchecked));
    await tap(tester, find.text('Yes, mark all'));

    expect(episodes.written, [(1, 2), (2, 1)]);
  });

  testWidgets('previous season with its aired episodes watched is not offered',
      (tester) async {
    serve([
      seasonOf(1, [ep(1, 1, '2025-01-01')]),
      seasonOf(2, [ep(2, 1, '2026-01-01')]),
    ], last: (2, 1));
    episodes.watched.add((1, 1));
    await pumpSection(tester);

    await tap(tester, iconIn(tile('Season 2'), unchecked));

    expect(find.byType(AlertDialog), findsNothing);
    expect(episodes.written, [(2, 1)]);
  });

  testWidgets('mark previous dialog does not count future episodes',
      (tester) async {
    serve([firstSeason(['2027-01-05', '2027-01-12', '2027-01-19', null])],
        last: (1, 5));
    await pumpSection(tester);
    await tap(tester, find.text('Season 1'));

    await tap(tester, iconIn(episodeTile(1, 9), unchecked));
    expect(
      find.text('You have 5 unwatched episodes earlier in this season. '
          'Mark them as watched too?'),
      findsOneWidget,
    );

    await tap(tester, find.text('Yes, mark all'));
    expect(episodes.written,
        [(1, 1), (1, 2), (1, 3), (1, 4), (1, 5), (1, 9)]);
  });

  testWidgets('episode dialog totals previous seasons by aired episodes',
      (tester) async {
    serve([
      seasonOf(1, [ep(1, 1, '2025-01-01'), ep(1, 2, '2025-01-08')]),
      seasonOf(2, [ep(2, 1, '2026-01-01'), ep(2, 2, '2026-01-08')]),
    ], last: (2, 2));
    episodes.watched.add((1, 1));
    await pumpSection(tester);
    await tap(tester, find.text('Season 2'));

    await tap(tester, iconIn(episodeTile(2, 2), unchecked));

    expect(
      find.text('You have 2 unwatched episodes across 1 previous season and '
          'earlier in this season. Mark them as watched too?'),
      findsOneWidget,
    );
  });

  testWidgets('"mark previous" completes if the screen is left meanwhile',
      (tester) async {
    serve([
      seasonOf(1, [ep(1, 1, '2025-01-01')]),
      seasonOf(2, [ep(2, 1, '2026-01-01')]),
    ], last: (2, 1));
    await pumpSection(tester);
    final gate = Completer<void>();
    tmdb.seasonGate = gate.future;

    await tap(tester, iconIn(tile('Season 2'), unchecked));
    await tap(tester, find.text('Yes, mark all'));
    // Same ProviderScope, but the section is gone.
    await tester.pumpWidget(app(const SizedBox()));
    gate.complete();
    await tester.pumpAndSettle();

    expect(episodes.written, [(1, 1), (2, 1)]);
  });
}

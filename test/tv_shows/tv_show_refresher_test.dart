import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popcornd/features/library/data/models/library_item.dart';
import 'package:popcornd/features/library/presentation/library_providers.dart';
import 'package:popcornd/features/tv_shows/data/models/tv_show_detail.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_providers.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_refresher.dart';

import 'fakes.dart';

void main() {
  late FakeLibraryRepository library;
  late FakeTvShowRepository tmdb;
  late ProviderContainer container;
  late DateTime now;
  late int notifications;

  void setUpShows(List<LibraryItem> items) {
    library = FakeLibraryRepository(items);
    tmdb = FakeTvShowRepository();
    for (final item in items) {
      tmdb.details[item.tmdbId] = showDetail(item.tmdbId, aired: 4);
    }
    now = DateTime(2026, 12, 29, 12);
    notifications = 0;
    container = ProviderContainer(
      overrides:
          fakeOverrides(library: library, tmdb: tmdb, clock: () => now),
    );
    addTearDown(container.dispose);
    container.listen(tvShowsRefreshProvider, (_, __) => notifications++);
  }

  TvShowRefresher refresher() => container.read(tvShowRefresherProvider);

  int? storedAired(int id) => library.items[id]!.airedEpisodes;

  test(
      'refreshes non-ended shows, and ended shows only if airing is unknown '
      'or episodes are still to air', () async {
    setUpShows([
      libraryShow(1, total: 10, aired: 10),
      libraryShow(2, status: 'Ended', total: 10),
      libraryShow(3, status: 'Ended', total: 10, aired: 8),
      libraryShow(4, status: 'Ended', total: 10, aired: 10),
      libraryShow(5, status: 'Canceled', total: 10, aired: 10),
    ]);

    await refresher().refreshLibrary();

    expect(tmdb.requested, unorderedEquals([1, 2, 3]));
    expect(storedAired(1), 4);
  });

  test('second call within 6 hours does nothing, after 6 hours refreshes',
      () async {
    setUpShows([libraryShow(1)]);
    await refresher().refreshLibrary();

    now = now.add(const Duration(hours: 5, minutes: 59));
    await refresher().refreshLibrary();
    expect(tmdb.requested, [1]);

    now = now.add(const Duration(minutes: 1));
    await refresher().refreshLibrary();
    expect(tmdb.requested, [1, 1]);
  });

  test('a run where every request failed can be retried immediately', () async {
    setUpShows([libraryShow(1), libraryShow(2)]);
    tmdb.failing.addAll([1, 2]);
    await refresher().refreshLibrary();
    expect(notifications, 0);

    tmdb.failing.clear();
    await refresher().refreshLibrary();

    expect(tmdb.requested, [1, 2, 1, 2]);
    expect(storedAired(1), 4);
  });

  test('one failing show does not stop the others or erase its stored values',
      () async {
    setUpShows([
      for (var id = 1; id <= 6; id++) libraryShow(id, total: 10, aired: 2),
    ]);
    tmdb.failing.add(2);

    await refresher().refreshLibrary();

    expect([for (var id = 1; id <= 6; id++) storedAired(id)],
        [4, 2, 4, 4, 4, 4]);
    expect(library.items[2]!.totalEpisodes, 10);
    expect(notifications, 1);
  });

  test('shows that failed are retried alone within 6 hours, until they succeed',
      () async {
    setUpShows([for (var id = 1; id <= 3; id++) libraryShow(id)]);
    tmdb.failing.addAll([1, 2]);
    await refresher().refreshLibrary();
    tmdb.requested.clear();

    now = now.add(const Duration(hours: 1));
    tmdb.failing.remove(1);
    await refresher().refreshLibrary();
    expect(tmdb.requested, [1, 2]);
    expect(storedAired(1), 4);
    expect(notifications, 2);

    tmdb.requested.clear();
    tmdb.failing.clear();
    await refresher().refreshLibrary();
    expect(tmdb.requested, [2]);
    expect(storedAired(2), 4);

    tmdb.requested.clear();
    await refresher().refreshLibrary();
    expect(tmdb.requested, isEmpty);
  });

  test('retrying failed shows does not delay the next full refresh', () async {
    setUpShows([libraryShow(1), libraryShow(2)]);
    tmdb.failing.add(2);
    await refresher().refreshLibrary();

    now = now.add(const Duration(hours: 5));
    tmdb.failing.clear();
    await refresher().refreshLibrary();
    tmdb.requested.clear();

    now = now.add(const Duration(hours: 1));
    await refresher().refreshLibrary();
    expect(tmdb.requested, [1, 2]);
  });

  test('notifies once for a whole library refresh', () async {
    setUpShows([for (var id = 1; id <= 6; id++) libraryShow(id)]);

    await refresher().refreshLibrary();

    expect(notifications, 1);
  });

  test('refreshes 4 shows at a time', () async {
    setUpShows([for (var id = 1; id <= 6; id++) libraryShow(id)]);
    final gate = Completer<void>();
    tmdb.gate = gate.future;

    final run = refresher().refreshLibrary();
    await pumpEventQueue();
    expect(tmdb.requested, [1, 2, 3, 4]);

    gate.complete();
    await run;
    expect(tmdb.requested, [1, 2, 3, 4, 5, 6]);
  });

  test('a call while a refresh is running does nothing', () async {
    setUpShows([libraryShow(1)]);
    final gate = Completer<void>();
    tmdb.gate = gate.future;

    final run = refresher().refreshLibrary();
    await pumpEventQueue();
    await refresher().refreshLibrary();
    gate.complete();
    await run;

    expect(tmdb.requested, [1]);
  });

  test('requests each show once, and no season it does not need', () async {
    setUpShows([libraryShow(1)]);

    await refresher().refreshShow(1);

    expect(tmdb.requested, [1]);
    expect(tmdb.seasonRequests, 0);
  });

  test('refreshShow saves and notifies', () async {
    setUpShows([libraryShow(1)]);

    expect(await refresher().refreshShow(1), isTrue);

    expect(storedAired(1), 4);
    expect(library.items[1]!.totalEpisodes, 10);
    expect(notifications, 1);
  });

  test('refreshShow returns false and keeps stored values on failure', () async {
    setUpShows([libraryShow(1, total: 8, aired: 2)]);
    tmdb.failing.add(1);

    expect(await refresher().refreshShow(1), isFalse);

    expect(storedAired(1), 2);
    expect(library.items[1]!.totalEpisodes, 8);
    expect(notifications, 0);
  });

  test('refreshShow refetches the inspected season', () async {
    setUpShows([libraryShow(1)]);
    // Absolute numbering: the episode list tells how many have aired.
    tmdb.details[1] = showDetail(1, aired: 100);
    tmdb.seasons[1] =
        season(10, episodes: [episode(99, '2026-01-01'), episode(100, '2026-02-01')]);
    await refresher().refreshShow(1);
    expect(storedAired(1), 2);

    tmdb.seasons[1] = season(10, episodes: [
      episode(99, '2026-01-01'),
      episode(100, '2026-02-01'),
      episode(101, '2026-03-01'),
    ]);
    await refresher().refreshShow(1);

    expect(storedAired(1), 3);
  });

  test('refreshShow is not fooled by values a screen is still watching',
      () async {
    setUpShows([libraryShow(1)]);
    tmdb.details[1] = showDetail(1, aired: 100);
    tmdb.seasons[1] = season(10, episodes: [episode(100, '2026-02-01')]);
    container.listen(showAiringProvider(1), (_, __) {});
    await container.read(showAiringProvider(1).future);

    tmdb.seasons[1] = season(10, episodes: [
      episode(100, '2026-02-01'),
      episode(101, '2026-03-01'),
    ]);
    await refresher().refreshShow(1);

    expect(storedAired(1), 2);
    expect((await container.read(showAiringProvider(1).future))!.airedEpisodes,
        2);
    expect(tmdb.requested, [1, 1]);
  });

  test('a failed season fetch saves nothing, and can be retried', () async {
    setUpShows([libraryShow(1, total: 8, aired: 2)]);
    // Absolute numbering, so the season has to be inspected.
    tmdb.details[1] = showDetail(1, aired: 100, status: 'Ended');
    tmdb.seasons[1] = season(10, episodes: [
      episode(98, '2026-01-01'),
      episode(99, '2026-02-01'),
      episode(100, '2026-03-01'),
    ]);
    tmdb.failSeasons = true;

    expect(await refresher().refreshShow(1), isFalse);

    expect(library.items[1]!.status, 'Returning Series');
    expect(library.items[1]!.totalEpisodes, 8);
    expect(storedAired(1), 2);
    expect(notifications, 0);

    tmdb.failSeasons = false;
    expect(await refresher().refreshShow(1), isTrue);

    expect(library.items[1]!.status, 'Ended');
    expect(library.items[1]!.totalEpisodes, 10);
    expect(storedAired(1), 3);
  });

  test('retries an inspected season that the show does not list', () async {
    setUpShows([libraryShow(1)]);
    tmdb.details[1] = TvShowDetail(
      id: 1,
      name: 'Show 1',
      overview: '',
      posterPath: null,
      seasons: [season(10)],
      numberOfSeasons: 1,
      numberOfEpisodes: 10,
      status: 'Returning Series',
      nextEpisodeToAir: const EpisodeToAir(
        seasonNumber: 2,
        episodeNumber: 1,
        airDate: '2026-01-01',
      ),
    );
    tmdb.seasons[1] = season(10);
    tmdb.failSeasons = true;
    expect(await refresher().refreshShow(1), isFalse);

    tmdb.failSeasons = false;
    await refresher().refreshShow(1);

    expect(tmdb.seasonRequests, 2);
  });

  test('computes airing without the season if it cannot be fetched', () async {
    setUpShows([libraryShow(1)]);
    tmdb.details[1] = showDetail(1, aired: 100);
    tmdb.failSeasons = true;

    final airing = await container.read(showAiringProvider(1).future);

    expect(airing!.airedEpisodes, 10);
    expect(airing.lastEpisode, 100);
  });

  test('adding a show to the library fetches its airing', () async {
    setUpShows([]);
    tmdb.details[1] = showDetail(1, aired: 4);

    await container
        .read(libraryNotifierProvider)
        .addToLibrary(libraryShow(1).toMediaResult());
    await pumpEventQueue();

    expect(storedAired(1), 4);
  });
}

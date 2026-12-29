import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:popcornd/core/widgets/shell_scaffold.dart';
import 'package:popcornd/features/tv_shows/presentation/tv_show_refresher.dart';

class _FakeRefresher extends Fake implements TvShowRefresher {
  int refreshes = 0;

  @override
  Future<void> refreshLibrary() async => refreshes++;
}

GoRouter _router(String initialLocation) {
  GoRoute page(String path, {List<RouteBase> routes = const []}) => GoRoute(
        path: path,
        builder: (context, state) => const SizedBox(),
        routes: routes,
      );

  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            ShellScaffold(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [page('/movies')]),
          StatefulShellBranch(
            routes: [
              page('/tv-shows', routes: [page('child')]),
            ],
          ),
          StatefulShellBranch(routes: [page('/search')]),
          StatefulShellBranch(routes: [page('/profile')]),
        ],
      ),
    ],
  );
}

void main() {
  late _FakeRefresher refresher;

  Future<GoRouter> pumpShell(WidgetTester tester, String location) async {
    refresher = _FakeRefresher();
    final router = _router(location);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [tvShowRefresherProvider.overrideWithValue(refresher)],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('refreshes each time the TV tab becomes current', (tester) async {
    await pumpShell(tester, '/search');
    expect(refresher.refreshes, 0);

    await openTab(tester, 'TV Shows');
    expect(refresher.refreshes, 1);

    await openTab(tester, 'Movies');
    expect(refresher.refreshes, 1);

    await openTab(tester, 'TV Shows');
    expect(refresher.refreshes, 2);
  });

  /// Sends the app to the background and back.
  Future<void> leaveAndResume(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('refreshes when the app resumes on the TV tab', (tester) async {
    await pumpShell(tester, '/tv-shows');
    expect(refresher.refreshes, 1);

    await leaveAndResume(tester);
    expect(refresher.refreshes, 2);

    // Once the shell is gone, nothing listens any more.
    await tester.pumpWidget(const SizedBox());
    await leaveAndResume(tester);
    expect(refresher.refreshes, 2);
  });

  testWidgets('does not refresh when the app resumes on another tab',
      (tester) async {
    await pumpShell(tester, '/tv-shows');
    await openTab(tester, 'Movies');

    await leaveAndResume(tester);

    expect(refresher.refreshes, 1);
  });

  testWidgets('does not refresh on rebuilds of the same tab', (tester) async {
    final router = await pumpShell(tester, '/tv-shows');
    expect(refresher.refreshes, 1);

    router.go('/tv-shows/child');
    await tester.pumpAndSettle();
    await openTab(tester, 'TV Shows');

    expect(refresher.refreshes, 1);
  });
}

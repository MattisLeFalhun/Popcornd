import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/details/presentation/media_detail_screen.dart';
import '../../features/movies/presentation/movies_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/search/data/models/media_result.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/tv_shows/presentation/tv_shows_screen.dart';
import '../widgets/shell_scaffold.dart';

/// App-wide router.
///
/// Uses a [StatefulShellRoute.indexedStack] so each bottom-nav tab keeps its
/// own navigation stack and scroll position when switching tabs (the
/// go_router-recommended pattern for a persistent bottom nav bar).
final GoRouter appRouter = GoRouter(
  initialLocation: '/search',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return ShellScaffold(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/movies',
              builder: (context, state) => const MoviesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tv-shows',
              builder: (context, state) => const TvShowsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/search',
              builder: (context, state) => const SearchScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
    // Detail screen outside the shell - it has its own bottom bar
    GoRoute(
      path: '/detail',
      builder: (context, state) {
        final media = state.extra as MediaResult;
        return MediaDetailScreen(media: media);
      },
    ),
  ],
);

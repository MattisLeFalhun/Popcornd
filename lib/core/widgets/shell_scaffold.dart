import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/tv_shows/presentation/tv_show_refresher.dart';

/// Scaffold shared by every bottom-nav tab: hosts the current branch's
/// content plus the persistent [NavigationBar].
///
/// Paired with `StatefulShellRoute.indexedStack` in `app_router.dart` — the
/// [navigationShell] is what lets each tab keep its own navigation state.
///
/// Also refreshes the TV show library each time its tab is opened.
class ShellScaffold extends ConsumerStatefulWidget {
  const ShellScaffold({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<ShellScaffold> createState() => _ShellScaffoldState();
}

class _ShellScaffoldState extends ConsumerState<ShellScaffold> {
  static const _tvShowsIndex = 1;

  int? _previousIndex;

  @override
  void initState() {
    super.initState();
    _onTabShown();
  }

  @override
  void didUpdateWidget(ShellScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    _onTabShown();
  }

  void _onTabShown() {
    final index = widget.navigationShell.currentIndex;
    if (index == _tvShowsIndex && _previousIndex != _tvShowsIndex) {
      unawaited(ref.read(tvShowRefresherProvider).refreshLibrary());
    }
    _previousIndex = index;
  }

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.movie_outlined),
            selectedIcon: Icon(Icons.movie),
            label: 'Movies',
          ),
          NavigationDestination(
            icon: Icon(Icons.live_tv_outlined),
            selectedIcon: Icon(Icons.live_tv),
            label: 'TV Shows',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

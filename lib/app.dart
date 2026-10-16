import 'package:flutter/material.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

/// Root widget of the Popcornd app.
///
/// Wires together the theme and the [go_router]-based navigation defined in
/// `core/router/app_router.dart`. Kept intentionally thin — app-wide setup
/// only, no feature logic here.
class PopcorndApp extends StatelessWidget {
  const PopcorndApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Popcornd',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
    );
  }
}

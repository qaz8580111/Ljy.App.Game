import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'catalog/catalog_view_model.dart';
import 'catalog/game_card.dart';
import 'games/game_registry.dart';
import 'games/game_session_coordinator.dart';
import 'router/app_router.dart';
import 'router/route_paths.dart';

class GameLobbyApp extends StatefulWidget {
  const GameLobbyApp({
    super.key,
    required this.registry,
    required this.coordinator,
    required this.catalog,
    this.initialLocation = RoutePaths.games,
  });

  final GameRegistry registry;
  final GameSessionCoordinator coordinator;
  final CatalogViewModel catalog;
  final String initialLocation;

  @override
  State<GameLobbyApp> createState() => _GameLobbyAppState();
}

class _GameLobbyAppState extends State<GameLobbyApp> {
  late final GoRouter _router = createAppRouter(
    registry: widget.registry,
    coordinator: widget.coordinator,
    catalog: widget.catalog,
    initialLocation: widget.initialLocation,
  );

  static final ThemeData _theme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: catalogAccent,
      brightness: Brightness.dark,
      primary: catalogAccent,
      surface: catalogSurface,
      onSurface: catalogInk,
    ),
    scaffoldBackgroundColor: catalogBackground,
    appBarTheme: const AppBarTheme(backgroundColor: catalogBackground),
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: '佳游',
    debugShowCheckedModeBanner: false,
    theme: _theme,
    routerConfig: _router,
  );
}

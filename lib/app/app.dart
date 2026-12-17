import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _GameLobbyAppState extends State<GameLobbyApp>
    with WidgetsBindingObserver {
  static const _deviceChannel = MethodChannel('ljy.app.game/device');
  static const _gameOrientations = [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];
  static const _lobbyOrientations = [DeviceOrientation.portraitUp];

  late final GoRouter _router = createAppRouter(
    registry: widget.registry,
    coordinator: widget.coordinator,
    catalog: widget.catalog,
    initialLocation: widget.initialLocation,
  );

  bool _isPhone = false;
  bool _foreground = false;
  bool _gamePresentationRequested = false;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    final lifecycle = binding.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    binding.addObserver(this);
    _router.routerDelegate.addListener(_onRouteChanged);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      unawaited(_loadDeviceIdiom());
    }
  }

  Future<void> _loadDeviceIdiom() async {
    try {
      final isPhone = await _deviceChannel.invokeMethod<bool>('isPhone');
      if (!mounted || isPhone != true) return;
      _isPhone = true;
      _onRouteChanged();
    } on MissingPluginException {
      // Without a native idiom, leave orientation and overlays alone.
    } on PlatformException catch (error) {
      debugPrint('无法读取 iOS 设备类型：$error');
    }
  }

  void _onRouteChanged() => _syncPresentation();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _foreground;
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && !wasForeground) _syncPresentation(resuming: true);
  }

  void _syncPresentation({bool resuming = false}) {
    if (!_isPhone || !_foreground) return;

    // The router's leaf page includes imperative pushes but excludes dialogs.
    final config = _router.routerDelegate.currentConfiguration;
    final route = config.matches.isEmpty || config.isError
        ? null
        : _router.state;
    final gameId = route?.pathParameters[RoutePaths.gameParameter];
    final inGame =
        route?.path == RoutePaths.player &&
        gameId != null &&
        widget.registry.lookup(gameId) != null;
    if (inGame == _gamePresentationRequested && !(inGame && resuming)) return;

    _gamePresentationRequested = inGame;
    unawaited(_applyPresentation(inGame));
  }

  Future<void> _applyPresentation(bool inGame) async {
    try {
      // Send both requests before awaiting either so a rapid route change can't
      // leave a stale overlay request queued behind the newer one.
      await Future.wait<void>([
        SystemChrome.setPreferredOrientations(
          inGame ? _gameOrientations : _lobbyOrientations,
        ),
        if (inGame)
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: [])
        else
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
      ]);
    } on PlatformException catch (error) {
      debugPrint('无法切换游戏显示模式：$error');
    }
  }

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
    WidgetsBinding.instance.removeObserver(this);
    _router.routerDelegate.removeListener(_onRouteChanged);
    if (_gamePresentationRequested) unawaited(_applyPresentation(false));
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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../catalog/catalog_page.dart';
import '../catalog/catalog_view_model.dart';
import '../games/game_player_page.dart';
import '../games/game_registry.dart';
import '../games/game_session_coordinator.dart';
import 'route_paths.dart';

GoRouter createAppRouter({
  required GameRegistry registry,
  required GameSessionCoordinator coordinator,
  required CatalogViewModel catalog,
  String initialLocation = RoutePaths.games,
}) {
  var opening = false;
  return GoRouter(
    navigatorKey: GlobalKey<NavigatorState>(debugLabel: 'root'),
    initialLocation: initialLocation,
    routes: [
      GoRoute(path: '/', redirect: (_, _) => RoutePaths.games),
      GoRoute(
        path: RoutePaths.games,
        builder: (context, state) => CatalogPage(
          model: catalog,
          onPlay: (id) {
            if (opening || registry.lookup(id) == null) return;
            opening = true;
            unawaited(
              GoRouter.of(context)
                  .push<void>(RoutePaths.game(id))
                  .whenComplete(() {
                    opening = false;
                  }),
            );
          },
        ),
      ),
      GoRoute(
        path: RoutePaths.player,
        pageBuilder: (context, state) {
          final id = state.pathParameters[RoutePaths.gameParameter]!;
          final module = registry.lookup(id);
          void exit() {
            final router = GoRouter.of(context);
            if (router.canPop()) {
              router.pop();
            } else {
              router.go(RoutePaths.games);
            }
          }

          return MaterialPage<void>(
            key: ValueKey('${state.pageKey.value}:$id'),
            child: module == null
                ? _RouteError(message: '找不到这个游戏。', exit: exit)
                : GamePlayerPage(
                    module: module,
                    coordinator: coordinator,
                    onPlayed: () => catalog.recordPlay(id),
                    onExit: exit,
                  ),
          );
        },
      ),
    ],
    errorBuilder: (context, _) => _RouteError(
      message: '找不到这个页面。',
      exit: () => context.go(RoutePaths.games),
    ),
  );
}

class _RouteError extends StatelessWidget {
  const _RouteError({required this.message, required this.exit});

  final String message;
  final VoidCallback exit;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            TextButton(onPressed: exit, child: const Text('返回大厅')),
          ],
        ),
      ),
    ),
  );
}

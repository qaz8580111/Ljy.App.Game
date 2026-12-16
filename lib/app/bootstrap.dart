import 'package:flutter/material.dart';
import 'package:game_demo_canvas/game_demo_canvas.dart';
import 'package:game_demo_counter/game_demo_counter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'catalog/catalog_view_model.dart';
import 'games/game_registry.dart';
import 'games/game_session_coordinator.dart';
import 'platform/game_store_impl.dart';

void bootstrap() {
  WidgetsFlutterBinding.ensureInitialized();
  final data = LocalGameData(SharedPreferencesAsync());
  final registry = GameRegistry(const [CounterModule(), CanvasModule()]);
  final coordinator = GameSessionCoordinator(
    storeFor: data.forGame,
    log: debugPrint,
  );
  final catalog = CatalogViewModel(
    games: registry.manifests,
    readRecent: data.readRecent,
    writeRecent: data.writeRecent,
  );
  runApp(
    GameLobbyApp(
      registry: registry,
      coordinator: coordinator,
      catalog: catalog,
    ),
  );
}

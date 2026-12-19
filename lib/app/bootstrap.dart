import 'package:flutter/material.dart';
import 'package:game_tidy/game_tidy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'catalog/catalog_view_model.dart';
import 'games/game_registry.dart';
import 'games/game_session_coordinator.dart';
import 'platform/game_store_impl.dart';
import 'tidy_remote_adapter.dart';

void bootstrap() {
  WidgetsFlutterBinding.ensureInitialized();
  final data = LocalGameData(SharedPreferencesAsync());
  const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  const staticBaseUrl = String.fromEnvironment('STATIC_BASE_URL');
  final cdn = Uri.tryParse(staticBaseUrl);
  final remote = apiBaseUrl.isEmpty
      ? null
      : TidyRemoteAdapter(
          baseUrl: Uri.parse(apiBaseUrl),
          transport: TidyAnonymousTransport(),
          cdnHosts: {if (cdn != null && cdn.scheme == 'https') cdn.host},
        );

  final registry = GameRegistry([TidyModule(remote: remote)]);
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

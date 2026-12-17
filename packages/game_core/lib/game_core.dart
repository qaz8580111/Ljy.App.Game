import 'package:flutter/widgets.dart';

class GameAsset {
  const GameAsset({required this.package, required this.path});
  final String package;
  final String path;
}

class GameManifest {
  const GameManifest({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.order,
    this.icon,
    this.cover,
    this.edgeToEdge = false,
  });
  final String id, title, description, category;
  final int order;
  final GameAsset? icon, cover;
  final bool edgeToEdge;
}

abstract interface class GameModule {
  GameManifest get manifest;
  GameSession createSession(GameContext context);
}

abstract interface class GameStore {
  Future<String?> read(String slot);
  Future<void> write(String slot, String json);
}

class GameContext {
  const GameContext({
    required this.gameId,
    required this.store,
    required this.requestExit,
    required this.log,
  });
  final String gameId;
  final GameStore store;
  final VoidCallback requestExit;
  final void Function(String) log;
}

class GameCancellation {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

abstract class GameSession {
  bool get needsExitConfirmation => false;
  Future<void> load(GameCancellation cancellation);
  Widget buildView(BuildContext context);
  void pause();
  void resume();
  Future<void> save();
  Future<void> dispose();
}

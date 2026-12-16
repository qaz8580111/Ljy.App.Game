import 'package:game_core/game_core.dart';

final class GameRegistry {
  GameRegistry(Iterable<GameModule> modules) {
    for (final module in modules) {
      final manifest = module.manifest;
      if (!_slug.hasMatch(manifest.id) || _modules.containsKey(manifest.id)) {
        throw ArgumentError.value(manifest.id, 'id', '无效或重复的游戏 ID');
      }
      _modules[manifest.id] = module;
      _manifests.add(manifest);
    }
    _manifests.sort((a, b) {
      final order = a.order.compareTo(b.order);
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
  }

  static final _slug = RegExp(r'^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$');
  final _modules = <String, GameModule>{};
  final _manifests = <GameManifest>[];

  List<GameManifest> get manifests => List.unmodifiable(_manifests);
  GameModule? lookup(String id) => _modules[id];
}

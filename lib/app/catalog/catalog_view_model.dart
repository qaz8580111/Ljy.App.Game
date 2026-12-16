import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

class CatalogViewModel extends ChangeNotifier {
  CatalogViewModel({
    required List<GameManifest> games,
    required Future<List<String>> Function() readRecent,
    required Future<void> Function(List<String>) writeRecent,
  }) : games = List.unmodifiable(
         [...games]..sort((a, b) {
           final order = a.order.compareTo(b.order);
           return order == 0 ? a.id.compareTo(b.id) : order;
         }),
       ),
       _byId = {for (final game in games) game.id: game},
       _readRecent = readRecent,
       _writeRecent = writeRecent;

  final List<GameManifest> games;
  final Map<String, GameManifest> _byId;
  final Future<List<String>> Function() _readRecent;
  final Future<void> Function(List<String>) _writeRecent;

  List<String> _recentIds = const [];
  Future<void>? _loading;
  Future<void> _writeTail = Future<void>.value();
  bool _loaded = false;
  bool _disposed = false;

  List<GameManifest> get recentGames =>
      List.unmodifiable(_recentIds.map((id) => _byId[id]!));

  Future<void> loadRecent() {
    if (_loaded || _disposed) return Future<void>.value();
    return _loading ??= _restoreRecent().whenComplete(() => _loading = null);
  }

  Future<void> _restoreRecent() async {
    final saved = await _readRecent();
    if (_disposed) return;
    _loaded = true;
    // Play selections made during the read stay ahead of disk history.
    _setRecent({..._recentIds, ...saved.where(_byId.containsKey)}.toList());
  }

  Future<void> recordPlay(String gameId) {
    if (_disposed || !_byId.containsKey(gameId)) return Future<void>.value();
    final write = _writeTail.then((_) async {
      await loadRecent();
      await _writeRecent(List.of(_recentIds));
    });
    // A failed write is observable to its caller but cannot block later writes.
    _writeTail = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    _setRecent([gameId, ..._recentIds.where((id) => id != gameId)]);
    return write;
  }

  void _setRecent(List<String> ids) {
    if (listEquals(_recentIds, ids)) return;
    _recentIds = ids;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

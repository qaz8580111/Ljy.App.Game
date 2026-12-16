import 'package:game_core/game_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

final class LocalGameData {
  LocalGameData(this._preferences);

  final SharedPreferencesAsync _preferences;
  static const _recentKey = 'catalog.recent';

  GameStore forGame(String id) => _ScopedGameStore(_preferences, id);

  Future<List<String>> readRecent() async =>
      await _preferences.getStringList(_recentKey) ?? const [];

  Future<void> writeRecent(List<String> ids) =>
      _preferences.setStringList(_recentKey, ids);
}

final class _ScopedGameStore implements GameStore {
  _ScopedGameStore(this._preferences, this._id);

  final SharedPreferencesAsync _preferences;
  final String _id;
  static final _slotPattern = RegExp(r'^[a-zA-Z0-9_-]+$');

  String _key(String slot) {
    if (!_slotPattern.hasMatch(slot)) {
      throw ArgumentError.value(slot, 'slot', '无效的存档槽位');
    }
    return 'game.$_id.save.$slot';
  }

  @override
  Future<String?> read(String slot) => _preferences.getString(_key(slot));

  @override
  Future<void> write(String slot, String json) =>
      _preferences.setString(_key(slot), json);
}

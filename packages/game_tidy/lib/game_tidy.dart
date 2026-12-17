import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart';

import 'src/rules.dart';
import 'src/tidy_page.dart';
import 'src/tidy_state.dart';

final class TidyModule implements GameModule {
  const TidyModule();

  @override
  GameManifest get manifest => const GameManifest(
    id: 'tidy',
    title: '我会整理',
    description: '在儿童房、厨房和书房自由摆放物品，整理完再看看得分。',
    category: '生活启蒙',
    order: 1,
    edgeToEdge: true,
    cover: GameAsset(package: 'game_tidy', path: 'assets/tidy_lobby_cover.png'),
  );

  @override
  GameSession createSession(GameContext context) => _TidySession(context);
}

final class _TidySession extends GameSession {
  _TidySession(this.context);

  final GameContext context;
  final _random = Random();
  TidyState? _state;
  Future<void> _writes = Future<void>.value();

  @override
  Future<void> load(GameCancellation cancellation) async {
    int stars = 0;
    var kitchenUnlocked = false;
    var studyUnlocked = false;
    var advancedUnlocked = false;
    final raw = await context.store.read('progress');
    if (cancellation.isCancelled) return;
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        if (data is Map && data['schemaVersion'] == 1) {
          final balance = data['stars'];
          if (balance is int && balance >= 0) stars = balance;
          kitchenUnlocked = data['kitchenUnlocked'] == true;
          studyUnlocked = data['studyUnlocked'] == true;
          advancedUnlocked = data['advancedUnlocked'] == true;
        }
      } on FormatException {
        context.log('整理成长记录无效。');
      }
    }
    _state = TidyState(
      round: Round.generate(_random),
      random: _random,
      stars: stars,
      kitchenUnlocked: kitchenUnlocked,
      studyUnlocked: studyUnlocked,
      advancedUnlocked: advancedUnlocked,
      onProgressChanged: () => unawaited(_writeProgress()),
    );
  }

  Future<void> _writeProgress() {
    final state = _state!;
    final snapshot = jsonEncode({
      'schemaVersion': 1,
      'stars': state.stars,
      'kitchenUnlocked': state.kitchenUnlocked,
      'studyUnlocked': state.studyUnlocked,
      'advancedUnlocked': state.advancedUnlocked,
    });
    _writes = _writes.then((_) async {
      try {
        await context.store.write('progress', snapshot);
      } catch (error) {
        context.log('保存整理成长记录失败：$error');
      }
    });
    return _writes;
  }

  @override
  Widget buildView(BuildContext context) =>
      TidyPage(state: _state!, onExit: this.context.requestExit);

  @override
  void pause() => _state?.setActive(false);

  @override
  void resume() => _state?.setActive(true);

  @override
  Future<void> save() => _writes;

  @override
  Future<void> dispose() async {
    _state?.dispose();
    _state = null;
  }
}

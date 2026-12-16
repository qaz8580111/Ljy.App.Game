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
    description: '走进随机房间，把散落的物品送回合适的位置。',
    category: '生活启蒙',
    order: 1,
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
    final raw = await context.store.read('round');
    if (cancellation.isCancelled) return;
    Round? restored;
    if (raw != null) {
      try {
        restored = Round.decode(jsonDecode(raw));
      } on FormatException {
        context.log('整理游戏存档格式无效，将开启新局。');
      }
    }
    final canContinue = restored != null && !restored.complete;
    _state = TidyState(
      round: canContinue
          ? restored
          : Round.generate(_random, previous: restored?.room),
      askToContinue: canContinue,
      random: _random,
      onChanged: () => unawaited(save()),
    );
    if (!canContinue) unawaited(save());
  }

  @override
  Widget buildView(BuildContext context) =>
      TidyPage(state: _state!, onExit: this.context.requestExit);

  @override
  void pause() => _state?.setActive(false);

  @override
  void resume() => _state?.setActive(true);

  @override
  Future<void> save() {
    final state = _state;
    if (state == null) return _writes;
    final snapshot = jsonEncode(state.round.toJson());
    _writes = _writes.then((_) async {
      try {
        await context.store.write('round', snapshot);
      } catch (error) {
        context.log('保存整理游戏进度失败：$error');
      }
    });
    return _writes;
  }

  @override
  Future<void> dispose() async {
    _state?.dispose();
    _state = null;
    await _writes;
  }
}

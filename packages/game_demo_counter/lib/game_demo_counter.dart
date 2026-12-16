import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

final class CounterModule implements GameModule {
  const CounterModule();
  @override
  GameManifest get manifest => const GameManifest(
    id: 'counter',
    title: '计数实验室',
    description: '点击计数，退出后可继续上次进度。',
    category: '存档验证',
    order: 0,
  );
  @override
  GameSession createSession(GameContext context) => _CounterSession(context);
}

final class _CounterSession extends GameSession {
  _CounterSession(this.context);
  final GameContext context;
  final model = ValueNotifier(0);
  bool _active = false;
  bool _disposed = false;
  int _saved = 0;
  Future<void> _writes = Future.value();

  @override
  Future<void> load(GameCancellation cancellation) async {
    final raw = await context.store.read('main');
    if (cancellation.isCancelled || raw == null) return;
    final data = jsonDecode(raw);
    if (data is! Map ||
        data['schemaVersion'] != 1 ||
        data['count'] is! int ||
        (data['count'] as int) < 0) {
      throw const FormatException('存档损坏或版本不受支持');
    }
    model.value = _saved = data['count'] as int;
  }

  @override
  Widget buildView(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: ValueListenableBuilder<int>(
        valueListenable: model,
        builder: (context, count, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('本地计数'),
            Text('$count', style: Theme.of(context).textTheme.displayLarge),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () async {
                if (!_active || _disposed) return;
                model.value++;
                try {
                  await save();
                } catch (error) {
                  this.context.log('计数检查点保存失败：$error');
                }
              },
              style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
              child: const Text('加一'),
            ),
          ],
        ),
      ),
    ),
  );
  @override
  void pause() => _active = false;
  @override
  void resume() => _active = true;
  @override
  Future<void> save() {
    final count = model.value;
    final task = _writes.then((_) async {
      if (_saved == count) return;
      await context.store.write(
        'main',
        jsonEncode({'schemaVersion': 1, 'count': count}),
      );
      _saved = count;
    });
    _writes = task.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return task;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    pause();
    await _writes;
    model.dispose();
  }
}

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:ljy_app_game/app/games/game_registry.dart';
import 'package:ljy_app_game/app/games/game_session_coordinator.dart';

void main() {
  test('注册表排序、拒绝重复 ID，且不创建会话', () {
    final a = _Module('a');
    final b = _Module('b');
    expect(GameRegistry([b, a]).manifests.map((m) => m.id), ['a', 'b']);
    expect(() => GameRegistry([a, a]), throwsArgumentError);
    expect(a.sessions, isEmpty);
  });

  test('后台加载不恢复，退出按顺序暂停、保存和释放', () async {
    final module = _Module('demo');
    final run = _coordinator().open(module, requestExit: () {})!;
    await _flush();
    final session = module.sessions.single;
    session.loaded.complete();
    await _flush();
    expect(run.phase, GamePhase.paused);
    expect(session.events, isEmpty);
    run.setActive(true);
    expect(run.phase, GamePhase.running);
    await run.close();
    expect(run.phase, GamePhase.closed);
    expect(session.events, ['resume', 'pause', 'save', 'dispose']);
  });

  test('关闭超时不重复启动，迟到加载只释放旧资源', () async {
    final coordinator = _coordinator();
    final module = _Module('demo');
    final run = coordinator.open(module, requestExit: () {})!;
    run.setActive(true);
    await _flush();
    final session = module.sessions.single;
    await run.close();
    expect(session.cancellation.isCancelled, isTrue);
    expect(coordinator.open(module, requestExit: () {}), isNull);
    session.loaded.complete();
    await _flush();
    expect(session.events, ['dispose']);
    expect(run.phase, GamePhase.closed);
    final next = coordinator.open(module, requestExit: () {})!;
    expect(next, isNot(same(run)));
    await next.close();
  });

  test('加载失败先清理，不写存档；可创建新会话重试', () async {
    final coordinator = _coordinator();
    final module = _Module('demo');
    final run = coordinator.open(module, requestExit: () {})!;
    await _flush();
    final session = module.sessions.single;
    session.loaded.completeError(StateError('load failed'));
    await _flush();
    expect(run.phase, GamePhase.failed);
    expect(session.events, ['dispose']);
    await run.close();
    final next = coordinator.open(module, requestExit: () {})!;
    expect(next, isNot(same(run)));
    await next.close();
  });
}

GameSessionCoordinator _coordinator() => GameSessionCoordinator(
  storeFor: (_) => _Store(),
  log: (_) {},
  operationTimeout: const Duration(milliseconds: 15),
);

Future<void> _flush() => Future<void>.delayed(Duration.zero);

final class _Module implements GameModule {
  _Module(this.id);
  final String id;
  final sessions = <_Session>[];

  @override
  GameManifest get manifest => GameManifest(
    id: id,
    title: id,
    description: id,
    category: '测试',
    order: 0,
  );

  @override
  GameSession createSession(GameContext context) {
    final session = _Session();
    sessions.add(session);
    return session;
  }
}

final class _Session implements GameSession {
  final loaded = Completer<void>();
  final events = <String>[];
  late GameCancellation cancellation;

  @override
  bool get needsExitConfirmation => false;
  @override
  Future<void> load(GameCancellation cancellation) {
    this.cancellation = cancellation;
    return loaded.future;
  }

  @override
  Widget buildView(BuildContext context) => const SizedBox.shrink();
  @override
  void pause() => events.add('pause');
  @override
  void resume() => events.add('resume');
  @override
  Future<void> save() async => events.add('save');
  @override
  Future<void> dispose() async => events.add('dispose');
}

final class _Store implements GameStore {
  @override
  Future<String?> read(String slot) async => null;
  @override
  Future<void> write(String slot, String json) async {}
}

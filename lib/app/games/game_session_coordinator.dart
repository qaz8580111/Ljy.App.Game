import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

enum GamePhase { loading, running, paused, closing, failed, closed }

final class GameSessionCoordinator {
  GameSessionCoordinator({
    required this.storeFor,
    required this.log,
    this.operationTimeout = const Duration(seconds: 2),
  });

  final GameStore Function(String gameId) storeFor;
  final void Function(String message) log;
  final Duration operationTimeout;
  GameRun? _current;

  GameRun? open(GameModule module, {required VoidCallback requestExit}) {
    if (_current != null) return null;
    final run = GameRun._(
      module: module,
      storeFor: storeFor,
      log: log,
      operationTimeout: operationTimeout,
      requestExit: requestExit,
      onClosed: (run) {
        if (identical(_current, run)) _current = null;
      },
    );
    _current = run;
    return run;
  }
}

final class GameRun extends ChangeNotifier {
  GameRun._({
    required GameModule module,
    required GameStore Function(String) storeFor,
    required void Function(String) log,
    required Duration operationTimeout,
    required VoidCallback requestExit,
    required void Function(GameRun) onClosed,
  }) : _module = module,
       _storeFor = storeFor,
       _log = log,
       _operationTimeout = operationTimeout,
       _onClosed = onClosed {
    // 留出一轮同步时间，让播放器先提交路由与 App 的可见状态。
    _loadFuture = Future<void>.microtask(() => _load(requestExit));
  }

  final GameModule _module;
  final GameStore Function(String) _storeFor;
  final void Function(String) _log;
  final Duration _operationTimeout;
  final void Function(GameRun) _onClosed;
  final _cancellation = GameCancellation();
  late final Future<void> _loadFuture;
  Future<void> _pendingSave = Future<void>.value();
  Future<void>? _closeFuture;
  GameSession? _session;
  GamePhase _phase = GamePhase.loading;
  Object? _error;
  bool _active = false;
  bool _loaded = false;
  bool _closing = false;

  GamePhase get phase => _phase;
  GameSession? get session => _session;
  Object? get error => _error;
  bool get needsExitConfirmation =>
      _loaded && (_session?.needsExitConfirmation ?? false);

  void _update(GamePhase phase) {
    _phase = phase;
    notifyListeners();
  }

  Future<void> _load(VoidCallback requestExit) async {
    if (_closing) return;
    final id = _module.manifest.id;
    try {
      final session = _module.createSession(
        GameContext(
          gameId: id,
          store: _storeFor(id),
          requestExit: () {
            if (!_closing) requestExit();
          },
          log: _log,
        ),
      );
      _session = session;
      await session.load(_cancellation);
      if (_closing) return;
      _loaded = true;
      if (_active) session.resume();
      _update(_active ? GamePhase.running : GamePhase.paused);
    } catch (error, stack) {
      _log('加载 $id 失败：$error\n$stack');
      _loaded = false;
      if (_closing) return;
      await _disposeSession();
      if (_closing) return;
      _error = error;
      _update(GamePhase.failed);
    }
  }

  void setActive(bool active) {
    if (_active == active || _closing) return;
    _active = active;
    final session = _session;
    if (!_loaded || session == null) return;
    if (active) {
      session.resume();
      _update(GamePhase.running);
    } else {
      session.pause();
      _queueSave(session);
      _update(GamePhase.paused);
    }
  }

  void _queueSave(GameSession session) {
    _pendingSave = _pendingSave.then((_) async {
      try {
        await session.save();
      } catch (error) {
        _log('保存 ${_module.manifest.id} 失败：$error');
      }
    });
  }

  Future<void> close() {
    final existing = _closeFuture;
    if (existing != null) return existing;
    _closing = true;
    _cancellation.cancel();
    final acknowledgement = _finishClose().timeout(
      _operationTimeout,
      onTimeout: () => _log('游戏仍在清理，释放前不会启动下一局。'),
    );
    _closeFuture = acknowledgement;
    _update(GamePhase.closing);
    return acknowledgement;
  }

  Future<void> _finishClose() async {
    final session = _session;
    if (session != null && _loaded) {
      try {
        session.pause();
      } catch (error) {
        _log('退出暂停失败：$error');
      }
      _queueSave(session);
    }
    await _loadFuture;
    // 超时只放行返回界面，不视为底层写入或清理已完成。
    await _pendingSave;
    await _disposeSession();
    _onClosed(this);
    _update(GamePhase.closed);
  }

  Future<void> _disposeSession() async {
    final session = _session;
    _session = null;
    if (session == null) return;
    try {
      await session.dispose();
    } catch (error) {
      _log('释放 ${_module.manifest.id} 资源失败：$error');
    }
  }
}

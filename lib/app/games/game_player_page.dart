import 'dart:async';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';
import 'package:game_ui/game_ui.dart';

import 'game_session_coordinator.dart';

class GamePlayerPage extends StatefulWidget {
  const GamePlayerPage({
    super.key,
    required this.module,
    required this.coordinator,
    required this.onPlayed,
    required this.onExit,
  });

  final GameModule module;
  final GameSessionCoordinator coordinator;
  final Future<void> Function() onPlayed;
  final VoidCallback onExit;

  @override
  State<GamePlayerPage> createState() => _GamePlayerPageState();
}

class _GamePlayerPageState extends State<GamePlayerPage>
    with WidgetsBindingObserver {
  GameRun? _run;
  bool _foreground = false;
  bool _routeVisible = false;
  bool _activityScheduled = false;
  bool _recorded = false;
  bool _retrying = false;
  bool _exitRequested = false;
  bool _leaving = false;
  bool _closeAcknowledged = false;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _foreground = switch (binding.lifecycleState) {
      null || AppLifecycleState.resumed => true,
      _ => false,
    };
    binding.addObserver(this);
    _open();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = ModalRoute.isCurrentOf(context) ?? true;
    // Updating a run can notify listeners synchronously. Do not do this while
    // the Navigator is rebuilding its route subtrees.
    if (_activityScheduled) return;
    _activityScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _activityScheduled = false;
      if (!mounted) return;
      _syncActivity();
      _finishExitIfCurrent();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncActivity();
  }

  void _syncActivity() {
    _run?.setActive(_foreground && _routeVisible && !_leaving && !_retrying);
  }

  void _open() {
    final run = widget.coordinator.open(
      widget.module,
      requestExit: _requestExit,
    );
    _run = run;
    run?.addListener(_onRunChanged);
    _syncActivity();
    _recordIfReady();
  }

  void _onRunChanged() {
    _recordIfReady();
    if (mounted) setState(() {});
  }

  void _recordIfReady() {
    if (_recorded || _leaving) return;
    final phase = _run?.phase;
    if (phase == GamePhase.running || phase == GamePhase.paused) {
      _recorded = true;
      unawaited(_recordPlay());
    }
  }

  Future<void> _recordPlay() async {
    try {
      await widget.onPlayed();
    } catch (error) {
      debugPrint('无法保存最近游玩记录：$error');
    }
  }

  Future<void> _retry() async {
    if (_retrying || _exitRequested) return;
    setState(() => _retrying = true);
    final previous = _run;
    if (previous != null) {
      await previous.close();
      if (!mounted || _leaving) return;
      previous.removeListener(_onRunChanged);
      _run = null;
    }
    setState(() {
      _retrying = false;
      _open();
    });
  }

  Future<void> _requestExit() async {
    if (!mounted || _exitRequested || !_routeVisible) return;
    _exitRequested = true;
    try {
      if (_run?.needsExitConfirmation ?? false) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('退出游戏？'),
            content: const Text('确定要退出并返回游戏大厅吗？'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('继续游戏'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('退出游戏'),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
      }
      setState(() => _leaving = true);
      await _run?.close();
      _closeAcknowledged = true;
      _finishExitIfCurrent();
    } finally {
      if (!_leaving) _exitRequested = false;
    }
  }

  void _finishExitIfCurrent() {
    if (!mounted || !_closeAcknowledged) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    _closeAcknowledged = false;
    widget.onExit();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final run = _run;
    if (run != null) {
      run.removeListener(_onRunChanged);
      unawaited(run.close());
    }
    super.dispose();
  }

  bool get _moduleLoaded =>
      _run?.phase == GamePhase.running || _run?.phase == GamePhase.paused;

  @override
  Widget build(BuildContext context) => PopScope<void>(
    // A loaded module owns navigation. Only host status screens handle back.
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_moduleLoaded) unawaited(_requestExit());
    },
    child: Scaffold(
      appBar: _moduleLoaded && !_leaving && !_retrying
          ? null
          : AppBar(
              toolbarHeight:
                  MediaQuery.orientationOf(context) == Orientation.landscape
                  ? 44
                  : kToolbarHeight,
              automaticallyImplyLeading: false,
              leading: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const BackButtonIcon(),
                onPressed: _leaving ? null : _requestExit,
              ),
              title: Text(widget.module.manifest.title),
            ),
      body:
          _moduleLoaded &&
              !_leaving &&
              !_retrying &&
              widget.module.manifest.edgeToEdge
          ? _buildBody()
          : SafeArea(child: _buildBody()),
    ),
  );

  Widget _buildBody() {
    final run = _run;
    if (_leaving) return const GameStatusView(message: '正在退出游戏…');
    if (_retrying) return const GameStatusView(message: '正在重新启动游戏…');
    if (run == null) {
      return GameStatusView(message: '上一局还在清理，请稍后重试。', retry: _retry);
    }
    return switch (run.phase) {
      GamePhase.loading => const GameStatusView(message: '正在加载游戏…'),
      GamePhase.running || GamePhase.paused => Builder(
        builder: (context) => run.session!.buildView(context),
      ),
      GamePhase.closing => const GameStatusView(message: '正在退出游戏…'),
      GamePhase.failed => GameStatusView(message: '游戏加载失败。', retry: _retry),
      GamePhase.closed => GameStatusView(message: '游戏已结束。', retry: _retry),
    };
  }
}

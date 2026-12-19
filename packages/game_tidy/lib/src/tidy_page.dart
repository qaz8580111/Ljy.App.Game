import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'room_art.dart';
import 'rules.dart';
import 'store_room.dart';
import 'tidy_shop.dart';
import 'tidy_state.dart';

enum _GameAction { menu, restart }

enum _TidyView { home, levels, shop, space, game }

const _categorySprites = {
  Storage.books: 'picturebook',
  Storage.clothes: 'shirt',
  Storage.toys: 'blocks',
  Storage.dishes: 'bowl',
  Storage.fruit: 'apple',
  Storage.cookware: 'pot',
  Storage.stationery: 'pencil',
  Storage.studyBooks: 'workbook',
  Storage.documents: 'folder',
};

class TidyPage extends StatefulWidget {
  const TidyPage({super.key, required this.state, required this.onExit});

  final TidyState state;
  final VoidCallback onExit;

  @override
  State<TidyPage> createState() => _TidyPageState();
}

class _TidyPageState extends State<TidyPage>
    with SingleTickerProviderStateMixin {
  late final _patrol = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );
  final _scene = GlobalKey();
  final _taskCharacter = GlobalKey();
  bool _settingsOpen = false;
  ({String id, int generation, Offset grab, Offset center})? _drag;
  Size? _viewport;

  Round? _patrolRound;
  Timer? _patrolPause;
  bool _returning = false;
  bool _requestingRoom = false;
  String? _roomError;
  _TidyView _view = _TidyView.home;

  @override
  void dispose() {
    _patrolPause?.cancel();
    _patrol.dispose();
    super.dispose();
  }

  void _stopPatrol() {
    _patrolPause?.cancel();
    _patrolPause = null;
    _patrol.stop();
  }

  void _clearPatrol() {
    _stopPatrol();
    _patrolRound = null;
  }

  static Widget _art(Room room) => switch (room) {
    Room.bedroom => const RoomArt(),
    Room.kitchen => const KitchenArt(),
    Room.study => const StudyArt(),
  };

  void _openHome() => setState(() {
    _clearPatrol();
    _drag = null;
    _view = _TidyView.home;
    _roomError = null;
  });

  static String _requestError(TidyRemoteException failure, String fallback) {
    final message = TidyState.remoteError(failure, fallback);
    final wait = failure.retryAfter;
    return wait == null ? message : '$message（请在 ${wait.inSeconds} 秒后重试）';
  }

  Future<void> _startRound(TidyState state, {Room? room}) async {
    if (_requestingRoom) return;
    final target = room ?? state.round.room;
    if (state.isRemote) {
      final origin = _view;
      setState(() {
        _requestingRoom = true;
        _roomError = null;
      });
      String? error;
      try {
        if (!state.hasRemoteProgress) {
          await state.refreshRemoteProgress();
        }
        if (!state.isRoomUnlocked(target)) {
          error = '${state.roomLabel(target)}尚未解锁，请先解锁后再开始。';
        }
      } on TidyRemoteException catch (failure) {
        error = _requestError(failure, '进入房间失败，请重试。');
      } catch (failure) {
        error = TidyState.remoteError(failure, '进入房间失败，请重试。');
      } finally {
        if (mounted) {
          setState(() {
            _requestingRoom = false;
            if (_view == origin) _roomError = error;
          });
        }
      }
      if (!mounted ||
          state.isDisposed ||
          !state.active ||
          _view != origin ||
          error != null) {
        return;
      }
    }
    state.newRound(room: target);
    _clearPatrol();
    setState(() {
      _drag = null;
      _view = _TidyView.game;
    });
  }

  Widget _actionButton(
    String label,
    IconData icon,
    VoidCallback? onPressed, {
    Key? key,
    double width = 200,
    double height = 44,
  }) => SizedBox(
    width: width,
    child: FilledButton.icon(
      key: key,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xff176044),
        foregroundColor: Colors.white,
        minimumSize: Size(0, height),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: height >= 52 ? 26 : 24),
      label: Text(label, style: TextStyle(fontSize: height >= 52 ? 17 : null)),
    ),
  );

  Widget _flowPage(
    EdgeInsets padding,
    Widget Function(Size viewport) content, {
    double maxWidth = 760,
  }) => SafeArea(
    child: LayoutBuilder(
      builder: (context, bounds) => SingleChildScrollView(
        padding: padding,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              minHeight: math.max(0.0, bounds.maxHeight - padding.vertical),
            ),
            child: content(bounds.biggest),
          ),
        ),
      ),
    ),
  );

  Widget _startPage(TidyState state) => _flowPage(
    const EdgeInsets.fromLTRB(12, 8, 12, 16),
    (viewport) => Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TidyBackButton(
            tooltip: '返回大厅',
            onPressed: () {
              if (state.active) widget.onExit();
            },
            home: true,
          ),
        ),
        _progressStatus(state),
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, viewport.height - 76),
          ),
          child: Center(
            child: Row(
              children: [
                for (final (view, label, key, picture) in [
                  (_TidyView.levels, '开始游戏', 'tidy-start', const StudyArt()),
                  (
                    _TidyView.shop,
                    '星星商店',
                    'tidy-shop-open',
                    const ColoredBox(
                      color: Color(0xffffe3a0),
                      child: LayoutBuilder(builder: _shopIllustration),
                    ),
                  ),
                  (
                    _TidyView.space,
                    '我的空间',
                    'tidy-storage-room-open',
                    Stack(
                      fit: StackFit.expand,
                      children: [
                        const PersonalRoomArt(),
                        Align(
                          alignment: const Alignment(.35, .75),
                          child: FractionallySizedBox(
                            widthFactor: .5,
                            heightFactor: .55,
                            child: PersonalAvatarArt(
                              outfit: state.avatarOutfit,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ])
                  Expanded(
                    child: _choice(
                      key: ValueKey(key),
                      label: label,
                      hint: null,
                      onTap: state.active
                          ? () => setState(() => _view = view)
                          : null,
                      picture: picture,
                      height: (viewport.height * .42)
                          .clamp(72.0, 224.0)
                          .toDouble(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  static Widget _shopIllustration(
    BuildContext context,
    BoxConstraints bounds,
  ) => Stack(
    alignment: Alignment.center,
    children: [
      Icon(
        Icons.storefront_rounded,
        color: const Color(0xff9a4f40),
        size: bounds.biggest.shortestSide * .78,
      ),
      Align(
        alignment: const Alignment(.76, -.76),
        child: Icon(
          Icons.star_rounded,
          color: const Color(0xffa65b00),
          size: bounds.biggest.shortestSide * .34,
        ),
      ),
    ],
  );

  Widget _progressStatus(TidyState state) {
    if (!state.isRemote) return const SizedBox.shrink();
    if (state.loadingRemoteProgress) return const LinearProgressIndicator();
    final error = state.remoteProgressError;
    if (error == null) return const SizedBox.shrink();
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(error),
        TextButton(
          onPressed: state.active
              ? () {
                  state.refreshRemoteProgress();
                  setState(() {});
                }
              : null,
          child: const Text('重试进度'),
        ),
      ],
    );
  }

  Widget _levelsPage(TidyState state) => _flowPage(
    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    (viewport) => Column(
      spacing: viewport.height >= 340 ? 12 : 2,
      children: [
        Row(
          children: [
            TidyBackButton(tooltip: '返回菜单', onPressed: _openHome),
            const SizedBox(width: 8),
            Text('选择场景', style: Theme.of(context).textTheme.headlineSmall),
          ],
        ),
        _progressStatus(state),
        if (state.isRemote && state.remoteRoomsError != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(state.remoteRoomsError!),
              TextButton(
                onPressed: state.active
                    ? () {
                        state.refreshRemoteProgress();
                        setState(() {});
                      }
                    : null,
                child: const Text('重试场景列表'),
              ),
            ],
          ),
        if (_requestingRoom) const LinearProgressIndicator(),
        if (_roomError case final error?) Text('$error 可再次点击房间重试。'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final room in Room.values)
              Expanded(
                child: _choice(
                  key: ValueKey('tidy-select-${room.name}'),
                  label: state.roomLabel(room),
                  hint:
                      state.isRemote && !state.hasRemoteProgress ||
                          state.isRoomUnlocked(room)
                      ? null
                      : '未解锁',
                  onTap: state.active && !_requestingRoom
                      ? () => _selectRoom(state, room)
                      : null,
                  picture: _art(room),
                  height: viewport.height < 340 ? 64 : 110,
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _choice({
    required Key key,
    required String label,
    required String? hint,
    required VoidCallback? onTap,
    required Widget picture,
    required double height,
  }) => Padding(
    padding: const EdgeInsets.all(3),
    child: Material(
      color: const Color(0xfffffcf4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xffe2cbb3), width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: key,
        onTap: onTap,
        child: Column(
          children: [
            SizedBox(
              height: height,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hint == null)
                    picture
                  else
                    ColorFiltered(
                      colorFilter: const ColorFilter.mode(
                        Color(0xffadadad),
                        BlendMode.saturation,
                      ),
                      child: picture,
                    ),
                  if (hint != null)
                    const Align(
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Color(0xff51485a),
                        child: Icon(
                          Icons.lock_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
              child: Text(
                hint == null ? label : '$label · $hint',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _selectRoom(TidyState state, Room room) async {
    if (state.isRemote) {
      if (!state.hasRemoteProgress) {
        setState(() {
          _requestingRoom = true;
          _roomError = null;
        });
        await state.refreshRemoteProgress();
        if (!mounted) return;
        setState(() => _requestingRoom = false);
        if (!state.hasRemoteProgress) {
          setState(() {
            _roomError = state.remoteProgressError ?? '进度读取失败，请重试。';
          });
          return;
        }
      }
      if (state.isRoomUnlocked(room)) {
        await _startRound(state, room: room);
        return;
      }
      final label = state.roomLabel(room);
      final price = state.roomPrice(room);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('解锁$label？'),
          content: Text('现有 ${state.stars} 星，将花费 $price 星。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: state.stars >= price
                  ? () => Navigator.pop(context, true)
                  : null,
              child: Text(state.stars >= price ? '确认解锁' : '星星不足'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      final origin = _view;
      setState(() {
        _requestingRoom = true;
        _roomError = null;
      });
      String? error;
      try {
        if (!await state.requestRemoteRoom(room)) {
          error = '服务端未允许解锁$label，请重试。';
        }
      } catch (failure) {
        error = failure is TidyRemoteException
            ? _requestError(failure, '解锁房间失败，请重试。')
            : TidyState.remoteError(failure, '解锁房间失败，请重试。');
      } finally {
        if (mounted) {
          setState(() {
            _requestingRoom = false;
            if (_view == origin) _roomError = error;
          });
        }
      }
      if (!mounted ||
          state.isDisposed ||
          !state.active ||
          _view != origin ||
          error != null) {
        return;
      }
      await _startRound(state, room: room);
      return;
    }
    if (!state.isRoomUnlocked(room)) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('解锁${room.label}？'),
          content: Text('现有 ${state.stars} 星，将花费 ${room.cost} 星。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: state.stars >= room.cost
                  ? () => Navigator.pop(context, true)
                  : null,
              child: Text(state.stars >= room.cost ? '确认解锁' : '星星不足'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || !state.unlockRoom(room)) return;
    }
    _startRound(state, room: room);
  }

  Future<void> _retrySettle(TidyState state) async {
    if (state.settleUncertain) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('确认重新结算？'),
          content: Text(
            '结算没有幂等保护，重复提交可能再次发放星星。请先确认当前共享余额'
            '（${state.stars} 星）未入账；也可返回主菜单在「星星记录」中核对。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认未入账，重新结算'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    await state.retrySubmit();
  }

  Future<void> _settings(TidyState state) async {
    _patrol.stop();
    setState(() {
      _settingsOpen = true;
      _drag = null;
    });
    final action = await showDialog<_GameAction>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('游戏设置', textAlign: TextAlign.center),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        children: [
          for (final (label, icon, action) in const [
            ('继续游戏', Icons.play_arrow_rounded, null),
            ('重新开始', Icons.replay_rounded, _GameAction.restart),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: _actionButton(
                label,
                icon,
                () => Navigator.pop(context, action),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: TidyBackButton(
              tooltip: '主菜单',
              onPressed: () => Navigator.pop(context, _GameAction.menu),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _settingsOpen = false);
    switch (action) {
      case _GameAction.menu:
        _openHome();
      case _GameAction.restart:
        await _startRound(state);
      case null:
        break;
    }
  }

  Offset _roomPoint(Offset global) =>
      (_scene.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        global,
      );

  static const _taskProp = 'room-task-prop';
  static const _characterSpot = Offset(555, 100);
  static const _propSpot = Offset(405, 43);
  static const _characterSize = Size(80, 64);

  void _endDrag(Offset? release) {
    final drag = _drag;
    if (drag == null) return;
    setState(() => _drag = null);
    if (release == null) return;
    final state = widget.state;
    if (!state.canMove(drag.generation)) return;
    if (state.roomTask == RoomTask.waiting &&
        (state.catTask ? state.isCatTaskItem(drag.id) : drag.id == _taskProp)) {
      final target =
          _taskCharacter.currentContext?.findRenderObject() as RenderBox?;
      if (target != null &&
          (Offset.zero & target.size)
              .inflate(4)
              .contains(target.globalToLocal(release))) {
        final spot = _roomPoint(
          target.localToGlobal(target.size.center(Offset.zero)),
        );
        // 把真实物品放在猫脚边，避免与猫的绘制重叠。
        final itemSpot = spot + Offset(target.size.width / 2 + 12, 15);
        state.deliverRoomTask(drag.id, drag.generation, spot, itemSpot);
        return;
      }
    }
    if (drag.id != _taskProp) {
      state.move(drag.id, drag.center, drag.generation);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      _syncPatrol(state);
      return SizedBox.expand(
        child: ColoredBox(
          color: const Color(0xfffff4df),
          child: switch (_view) {
            _TidyView.home => _startPage(state),
            _TidyView.levels => _levelsPage(state),
            _TidyView.shop =>
              state.isRemote
                  ? TidyRemoteShop(state: state, onClose: _openHome)
                  : TidyShop(state: state, onClose: _openHome),
            _TidyView.space => StoreRoom(state: state, onClose: _openHome),
            _TidyView.game => state.reviewing ? _results(state) : _play(state),
          },
        ),
      );
    },
  );

  Widget _play(TidyState state) => Stack(
    fit: StackFit.expand,
    children: [
      _room(state),
      SafeArea(
        minimum: const EdgeInsets.fromLTRB(8, 6, 8, 0),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton.filledTonal(
                tooltip: '游戏设置',
                onPressed: state.active && !state.submitting
                    ? () => _settings(state)
                    : null,
                icon: const Icon(Icons.settings_rounded),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_requestingRoom || _roomError != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(_roomError ?? '正在确认房间权限…'),
                      ),
                    ),
                  if (state.submitting)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 8),
                            Text('正在结算本局…'),
                          ],
                        ),
                      ),
                    ),
                  if (!state.submitting && state.roundError != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              state.roundError!,
                              textAlign: TextAlign.center,
                            ),
                            if (state.submitRetryAfter case final wait?)
                              Text('请 ${wait.inSeconds} 秒后重试'),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              children: [
                                if (state.canRetrySubmit)
                                  TextButton(
                                    onPressed: () {
                                      _retrySettle(state);
                                    },
                                    child: Text(
                                      state.settleUncertain
                                          ? '确认未入账，重新结算'
                                          : '重试结算',
                                    ),
                                  ),
                                if (state.settleTerminal)
                                  TextButton(
                                    onPressed: _openHome,
                                    child: const Text('返回主菜单'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.topLeft,
              child: IconButton.filled(
                tooltip: '整理好了',
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xff176044),
                  foregroundColor: Colors.white,
                ),
                onPressed: state.canSubmit ? state.finish : null,
                icon: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    SizedBox.square(
                      dimension: 32,
                      child: FittedBox(child: _sprite('blocks')),
                    ),
                    const CircleAvatar(
                      radius: 10,
                      backgroundColor: Color(0xffffe4a7),
                      child: Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: Color(0xff176044),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 56),
                  child: Chip(
                    backgroundColor: const Color(0xffffecbb),
                    label: Text(
                      '标准 · ${state.roomLabel(state.round.room)}',
                      style: const TextStyle(color: Color(0xff30243c)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _scoreStamp(TidyState state, {double scale = 1}) {
    const red = Color(0xffb12535);
    return TweenAnimationBuilder<double>(
      key: const ValueKey('tidy-score-stamp'),
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 360),
      curve: Curves.easeOut,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.scale(
          scale: 1 + .55 * (1 - progress) - .16 * math.sin(math.pi * progress),
          child: child,
        ),
      ),
      child: Transform.rotate(
        angle: -.10,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: red, width: 3 * scale),
            borderRadius: BorderRadius.circular(10 * scale),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12 * scale,
              vertical: 3 * scale,
            ),
            child: Semantics(
              label: '整理得分',
              child: Text(
                '${state.displayScore} 分',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: red,
                  fontWeight: FontWeight.w900,
                  fontSize: 24 * scale,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(TidyState state) => _flowPage(const EdgeInsets.all(16), (
    viewport,
  ) {
    // iPad 等大屏上放大并铺开结算卡片，减少大面积留白。
    final spacious = viewport.width >= 700 && viewport.height >= 600;
    final contentWidth = math.min(viewport.width - 32, 1400);
    final gap = spacious
        ? (contentWidth >= 900 ? 28.0 : 20.0)
        : (viewport.width >= 600 ? 32.0 : 20.0);
    final cardScale = spacious ? (contentWidth >= 900 ? 1.6 : 1.45) : 1.0;
    final cardWidth = (contentWidth - gap * 2) / 3;
    final cardMinHeight = spacious
        ? (cardWidth * 1.1).clamp(240.0, 380.0).toDouble()
        : 0.0;
    final cards = [
      for (final storage in state.round.room.categories)
        _categoryResult(
          state.round,
          categoryLabels[storage]!,
          _categorySprites[storage]!,
          state.countsFor(storage),
          [
            for (final id in state.round.positions.keys)
              if (state.round.itemDetails(id).storage == storage &&
                  !state.round.isCorrect(id) &&
                  !state.isDeliveredItem(id))
                id,
          ],
          scale: cardScale,
          minHeight: cardMinHeight,
        ),
    ];
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: _scoreStamp(state, scale: spacious ? 1.35 : 1),
            ),
            Text(
              state.isRemote
                  ? state.remoteSettlement == null
                        ? '联网模式 · 正在确认结算'
                        : '本局获得 ${state.roundStars} 星（整理 ${state.remoteSettlement!.scoreStars} 星 · 任务 ${state.remoteSettlement!.taskStars} 星）· 共 ${state.stars} 星'
                  : '本局获得 ${state.roundStars} 星 · 共 ${state.stars} 星',
              style: TextStyle(
                color: const Color(0xff30243c),
                fontSize: spacious ? 18 : 14,
                fontWeight: spacious ? FontWeight.w600 : null,
              ),
            ),
            SizedBox(
              height: spacious ? 28 : (viewport.height >= 520 ? 24 : 12),
            ),
            if (spacious)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) SizedBox(width: gap),
                      Expanded(child: cards[i]),
                    ],
                  ],
                ),
              )
            else
              Wrap(
                alignment: WrapAlignment.center,
                spacing: gap,
                runSpacing: viewport.height >= 520 ? 24 : 16,
                children: cards,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Column(
          children: [
            if (_requestingRoom) const LinearProgressIndicator(),
            if (_roomError case final error?) Text(error),
            _actionButton(
              '再来一局',
              Icons.replay_rounded,
              state.active && !_requestingRoom
                  ? () => _startRound(state)
                  : null,
              width: spacious ? 260 : 200,
              height: spacious ? 52 : 44,
            ),
            SizedBox(
              height: viewport.height >= 520
                  ? 18
                  : viewport.height >= 340
                  ? 10
                  : 6,
            ),
            TidyBackButton(
              tooltip: '主菜单',
              onPressed: () {
                if (state.active) _openHome();
              },
            ),
          ],
        ),
      ],
    );
  }, maxWidth: 1400);

  Widget _categoryResult(
    Round round,
    String label,
    String sprite,
    ({int correct, int incorrect}) counts,
    List<String> misplaced, {
    double scale = 1,
    double minHeight = 0,
  }) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _sprite(sprite, scale: scale),
        SizedBox(height: 4 * scale),
        Text(
          label,
          style: TextStyle(
            color: const Color(0xff30243c),
            fontWeight: FontWeight.bold,
            fontSize: 14 * scale,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _count(
              Icons.check_circle,
              '放对',
              counts.correct,
              const Color(0xff176044),
              scale: scale,
            ),
            SizedBox(width: 16 * scale),
            _count(
              Icons.cancel,
              '待调整',
              counts.incorrect,
              const Color(0xff8c342b),
              scale: scale,
            ),
          ],
        ),
        if (misplaced.isNotEmpty)
          SizedBox(
            width: 146 * scale,
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              minTileHeight: 40 * scale,
              title: Text('查看待调整', style: TextStyle(fontSize: 13 * scale)),
              children: [
                Wrap(
                  spacing: 8 * scale,
                  runSpacing: 6 * scale,
                  children: [
                    for (final id in misplaced)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _sprite(round.itemArtId(id), scale: scale),
                          Text(
                            round.itemDetails(id).name,
                            style: TextStyle(fontSize: 14 * scale),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
    return Material(
      key: ValueKey('tidy-result-$label'),
      color: const Color(0xfff0e9fb),
      borderRadius: BorderRadius.circular(12 * scale),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 14 * scale,
            vertical: 10 * scale + (minHeight > 0 ? 8 * scale : 0),
          ),
          child: minHeight > 0 ? Center(child: content) : content,
        ),
      ),
    );
  }

  Widget _count(
    IconData icon,
    String label,
    int count,
    Color color, {
    double scale = 1,
  }) => Semantics(
    container: true,
    label: '$label $count 件',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16 * scale),
        SizedBox(width: 2 * scale),
        Text(
          '$count',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 14 * scale,
          ),
        ),
      ],
    ),
  );

  Widget _room(TidyState state) => LayoutBuilder(
    builder: (context, bounds) {
      if (_viewport != bounds.biggest ||
          (_drag != null && !state.canMove(_drag!.generation))) {
        _drag = null;
      }
      _viewport = bounds.biggest;
      final scale = math.min(
        bounds.maxWidth / roomSize.width,
        bounds.maxHeight / roomSize.height,
      );
      if (scale <= 0) return const SizedBox.shrink();
      final drag = _drag;
      final scaleX = bounds.maxWidth / roomSize.width;
      final scaleY = bounds.maxHeight / roomSize.height;
      final spriteSize = Size(
        objectSize.width * scale / scaleX,
        objectSize.height * scale / scaleY,
      );
      final hitSize = Size(
        math.max(objectSize.width, math.min(90, 44 / scaleX)),
        math.max(objectSize.height, math.min(76, 44 / scaleY)),
      );
      Widget sprite(String id) {
        final art = _sprite(
          id == _taskProp
              ? state.round.itemArtId(state.character.requestItem)
              : state.round.itemArtId(id),
        );
        return Center(
          child: Transform.scale(
            scaleX: spriteSize.width / itemSize.width,
            scaleY: spriteSize.height / itemSize.height,
            child: state.roomTask == RoomTask.waiting && state.isCatTaskItem(id)
                ? DecoratedBox(
                    key: const ValueKey('tidy-task-glow'),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0xffffe56a), Color(0x00ffdc4d)],
                      ),
                      boxShadow: [
                        BoxShadow(color: Color(0x99ffdc4d), blurRadius: 16),
                      ],
                    ),
                    child: art,
                  )
                : art,
          ),
        );
      }

      final entries = state.round.positions.entries;
      final taskItemOnTop = state.roomTask == RoomTask.waiting;
      return FittedBox(
        fit: BoxFit.fill,
        key: const ValueKey('tidy-room'),
        child: SizedBox.fromSize(
          key: _scene,
          size: roomSize,
          child: Stack(
            children: [
              Positioned.fill(child: _art(state.round.room)),
              if (state.roomTask != RoomTask.hidden)
                Positioned.fill(
                  child: _taskScene(state, sprite, hitSize, scaleX, scaleY),
                ),
              for (final entry in [
                ...entries.where(
                  (entry) => !taskItemOnTop || !state.isCatTaskItem(entry.key),
                ),
                if (taskItemOnTop)
                  ...entries.where((entry) => state.isCatTaskItem(entry.key)),
              ])
                _item(
                  state,
                  entry.key,
                  entry.value,
                  sprite(entry.key),
                  hitSize,
                ),
              if (drag != null)
                Positioned(
                  left: drag.center.dx - objectSize.width / 2,
                  top: drag.center.dy - objectSize.height / 2,
                  width: objectSize.width,
                  height: objectSize.height,
                  child: IgnorePointer(child: sprite(drag.id)),
                ),
            ],
          ),
        ),
      );
    },
  );

  void _syncPatrol(TidyState state) {
    if (_view != _TidyView.game ||
        state.reviewing ||
        !state.catTask ||
        state.roomTask != RoomTask.waiting) {
      _stopPatrol();
      return;
    }
    if (_patrolRound != state.round) {
      _patrolRound = state.round;
      _returning = false;
      _patrol.reset();
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _stopPatrol();
      if (_patrol.value != 1) _patrol.value = 1;
    } else if (!state.active ||
        _settingsOpen ||
        state.isCatTaskItem(_drag?.id)) {
      _stopPatrol();
    } else if (!_patrol.isAnimating && _patrolPause == null) {
      _walkPatrolLeg();
    }
  }

  void _walkPatrolLeg() {
    final atEnd = _returning ? _patrol.isDismissed : _patrol.isCompleted;
    if (atEnd) {
      // 两段路线之间留出静止时间，方便玩家交付道具。
      _patrolPause = Timer(const Duration(milliseconds: 650), () {
        _patrolPause = null;
        _returning = !_returning;
        _walkPatrolLeg();
      });
      return;
    }
    final leg = _returning ? _patrol.reverse() : _patrol.forward();
    leg.then((_) => _walkPatrolLeg());
  }

  static final _patrolPath = TweenSequence<Offset>([
    TweenSequenceItem(
      tween: Tween(begin: const Offset(525, 292), end: const Offset(415, 340)),
      weight: 1,
    ),
    TweenSequenceItem(
      tween: Tween(begin: const Offset(415, 340), end: const Offset(295, 315)),
      weight: 1,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: const Offset(295, 315),
        end: const Offset(365, 275),
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 1,
    ),
  ]);

  Widget _taskScene(
    TidyState state,
    Widget Function(String) sprite,
    Size hitSize,
    double scaleX,
    double scaleY,
  ) {
    final character = state.character;
    final waiting = state.roomTask == RoomTask.waiting;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final scale = math.min(scaleX, scaleY);
    final size = Size(
      _characterSize.width * scale / scaleX,
      _characterSize.height * scale / scaleY,
    );
    final catWalking = waiting && state.catTask;
    final characterArt = IgnorePointer(
      key: _taskCharacter,
      child: KeyedSubtree(
        key: const ValueKey('tidy-task-character'),
        child: CompanionArt(
          character: character,
          outfit: state.outfitFor(character),
        ),
      ),
    );
    Widget scene(BuildContext context, double progress, Widget? art) {
      final t = reducedMotion ? 1.0 : progress;
      final hop = t == 1 || catWalking ? 0.0 : math.sin(math.pi * t);
      final spot = catWalking
          ? _patrolPath.transform(t)
          : (state.catTask ? state.catDeliverySpot : null) ?? _characterSpot;
      final showPrompt = catWalking || !waiting || t == 1;
      return Stack(
        children: [
          Positioned(
            left:
                spot.dx -
                size.width / 2 +
                (waiting && !catWalking
                    ? 96 * (1 - Curves.easeOut.transform(t))
                    : 0),
            top: spot.dy - size.height / 2 - hop * 24,
            width: size.width,
            height: size.height,
            child: Transform.scale(
              scale: waiting ? 1 : 1 + .22 * hop,
              child: art,
            ),
          ),
          if (showPrompt)
            Positioned(
              right: state.catTask ? null : 38,
              left: state.catTask
                  ? (spot.dx - 55.5).clamp(0.0, roomSize.width - 111)
                  : null,
              top: state.catTask ? spot.dy - size.height / 2 - 49 : 40,
              width: 111,
              child: IgnorePointer(
                child: Transform.scale(
                  scale: waiting ? 1 : 1 + .14 * hop,
                  child: Semantics(
                    liveRegion: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: waiting
                            ? const Color(0xfffffcf4)
                            : const Color(0xffffda78),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xffc27b32)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Text(
                          waiting
                              ? state.taskRequest
                              : state.isRemote
                              ? '任务完成'
                              : '任务完成 · +1 星',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xff51324c),
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (!state.catTask && waiting && showPrompt)
            _item(state, _taskProp, _propSpot, sprite(_taskProp), hitSize),
        ],
      );
    }

    if (catWalking) {
      return AnimatedBuilder(
        animation: _patrol,
        builder: (context, child) => scene(context, _patrol.value, child),
        child: characterArt,
      );
    }
    if (state.catTask) return scene(context, 1, characterArt);
    return TweenAnimationBuilder<double>(
      key: ValueKey((state.round, state.roomTask)),
      tween: Tween(begin: 0, end: 1),
      duration: reducedMotion
          ? Duration.zero
          : Duration(milliseconds: waiting ? 650 : 760),
      builder: scene,
      child: characterArt,
    );
  }

  Widget _item(
    TidyState state,
    String id,
    Offset center,
    Widget sprite,
    Size hitSize,
  ) => Positioned(
    width: hitSize.width,
    height: hitSize.height,
    key: ValueKey(id),
    left: center.dx - hitSize.width / 2,
    top: center.dy - hitSize.height / 2,
    child: IgnorePointer(
      ignoring: state.isDeliveredItem(id),
      child: _draggableItem(state, id, center, sprite),
    ),
  );

  Widget _draggableItem(
    TidyState state,
    String id,
    Offset center,
    Widget sprite,
  ) => Semantics(
    label: id == _taskProp
        ? '任务道具：${state.round.itemDetails(state.character.requestItem).name}'
        : state.round.itemDetails(id).name,
    child: GestureDetector(
      key: ValueKey('tidy-item-$id'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: (details) {
        final generation = state.dragGeneration;
        if (_drag != null || !state.canMove(generation)) return;
        if (state.isCatTaskItem(id)) _stopPatrol();
        final grab = _roomPoint(details.globalPosition) - center;
        setState(
          () => _drag = (
            id: id,
            generation: generation,
            grab: grab,
            center: center,
          ),
        );
      },
      onPanUpdate: (details) {
        final drag = _drag;
        if (drag == null || drag.id != id || !state.canMove(drag.generation)) {
          return;
        }
        final position = clampPosition(
          _roomPoint(details.globalPosition) - drag.grab,
          objectSize,
        );
        setState(
          () => _drag = (
            id: id,
            generation: drag.generation,
            grab: drag.grab,
            center: position,
          ),
        );
      },
      onPanEnd: (details) {
        if (_drag?.id == id) _endDrag(details.globalPosition);
      },
      onPanCancel: () {
        if (_drag?.id == id) _endDrag(null);
      },
      child: Opacity(opacity: _drag?.id == id ? 0 : 1, child: sprite),
    ),
  );

  Widget _sprite(String id, {double scale = 1}) => SizedBox(
    width: itemSize.width * scale,
    height: itemSize.height * scale,
    child: ItemArt(id: id),
  );
}

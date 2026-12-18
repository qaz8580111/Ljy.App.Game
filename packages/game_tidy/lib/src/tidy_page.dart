import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import 'room_art.dart';
import 'rules.dart';
import 'tidy_state.dart';

enum _GameAction { menu, restart, task }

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

class _TidyPageState extends State<TidyPage> {
  final _scene = GlobalKey();
  ({String id, int generation, Offset grab, Offset center})? _drag;
  Size? _viewport;

  bool _started = false;

  Room _selectedRoom = Room.bedroom;
  Difficulty _selectedDifficulty = Difficulty.standard;

  static Widget _art(Room room) => switch (room) {
    Room.bedroom => const RoomArt(),
    Room.kitchen => const KitchenArt(),
    Room.study => const StudyArt(),
  };

  void _openStart(TidyState state) => setState(() {
    _selectedRoom = state.round.room;
    _selectedDifficulty = state.round.difficulty;
    _drag = null;
    _started = false;
  });

  Future<void> _startRound(TidyState state, {bool fromMenu = false}) async {
    state.newRound(
      room: fromMenu ? _selectedRoom : null,
      difficulty: fromMenu ? _selectedDifficulty : null,
    );
    setState(() {
      _drag = null;
      _started = true;
    });
    await _taskDialog(state);
  }

  Widget _actionButton(
    String label,
    IconData icon,
    VoidCallback? onPressed, {
    Key? key,
  }) => SizedBox(
    width: 200,
    child: FilledButton.icon(
      key: key,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xff176044),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    ),
  );

  Widget _flowPage(
    EdgeInsets padding,
    Widget Function(Size viewport) content,
  ) => SafeArea(
    child: LayoutBuilder(
      builder: (context, bounds) => SingleChildScrollView(
        padding: padding,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 760,
              minHeight: math.max(0.0, bounds.maxHeight - padding.vertical),
            ),
            child: content(bounds.biggest),
          ),
        ),
      ),
    ),
  );

  Widget _startPage(TidyState state) => _flowPage(
    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    (viewport) => Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          spacing: viewport.height >= 520
              ? 20
              : viewport.height >= 340
              ? 8
              : 0,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 65),
                  child: Text(
                    '我会整理',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: const Color(0xff30243c),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, color: Color(0xffae6200)),
                      Text(
                        '${state.stars} 星',
                        style: const TextStyle(color: Color(0xff30243c)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: viewport.width >= 600
                  ? 16
                  : viewport.width >= 360
                  ? 6
                  : 0,
              children: [
                for (final room in Room.values)
                  Expanded(
                    child: _choice(
                      key: ValueKey('tidy-select-${room.name}'),
                      label: room.label,
                      hint: state.isRoomUnlocked(room)
                          ? null
                          : '${room.cost} 星',
                      selected: room == _selectedRoom,
                      onTap:
                          state.active &&
                              (state.isRoomUnlocked(room) ||
                                  state.stars >= room.cost)
                          ? () => _selectRoom(state, room)
                          : null,
                      picture: _art(room),
                      height: viewport.height < 340 ? 64 : 100,
                    ),
                  ),
              ],
            ),
            Row(
              spacing: viewport.width >= 600
                  ? 16
                  : viewport.width >= 360
                  ? 6
                  : 0,
              children: [
                for (final difficulty in Difficulty.values)
                  Expanded(
                    child: _choice(
                      key: ValueKey('tidy-select-${difficulty.name}'),
                      label:
                          '${difficulty.label} ${difficulty.minItems}–${difficulty.maxItems} 件',
                      hint:
                          difficulty == Difficulty.advanced &&
                              !state.advancedUnlocked
                          ? '标准档放对 75%'
                          : null,
                      selected: difficulty == _selectedDifficulty,
                      onTap:
                          state.active &&
                              (difficulty == Difficulty.standard ||
                                  state.advancedUnlocked)
                          ? () =>
                                setState(() => _selectedDifficulty = difficulty)
                          : null,
                      picture: ColoredBox(
                        color: const Color(0xffffe9ad),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              for (final id in [
                                'car',
                                'ball',
                                if (difficulty == Difficulty.advanced) ...[
                                  'puzzle',
                                  'blocks',
                                  'shirt',
                                ],
                              ])
                                _sprite(id),
                            ],
                          ),
                        ),
                      ),
                      height: 36,
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Column(
          children: [
            _actionButton(
              '开始游戏',
              Icons.play_arrow_rounded,
              state.active ? () => _startRound(state, fromMenu: true) : null,
              key: const ValueKey('tidy-start'),
            ),
            SizedBox(
              height: viewport.height >= 520
                  ? 18
                  : viewport.height >= 340
                  ? 10
                  : 6,
            ),
            _actionButton(
              '返回大厅',
              Icons.home_rounded,
              state.active ? widget.onExit : null,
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
    required bool selected,
    required VoidCallback? onTap,
    required Widget picture,
    required double height,
  }) => Padding(
    padding: const EdgeInsets.all(3),
    child: Semantics(
      selected: selected,
      child: Material(
        color: selected ? const Color(0xffffdfa0) : const Color(0xfffffcf4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? const Color(0xff994a16) : const Color(0xffe2cbb3),
            width: 2,
          ),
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
                    if (selected)
                      const Positioned(
                        top: 4,
                        right: 4,
                        child: Icon(
                          Icons.check_circle,
                          color: Color(0xff176044),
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
    ),
  );

  Future<void> _selectRoom(TidyState state, Room room) async {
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
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确认解锁'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || !state.unlockRoom(room)) return;
    }
    setState(() => _selectedRoom = room);
  }

  Future<void> _taskDialog(TidyState state) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('任务提示', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 84,
            child: FittedBox(
              child: _sprite(_categorySprites[state.round.task]!),
            ),
          ),
          Text(
            '小任务：把${categoryLabels[state.round.task]}都收好',
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        _actionButton('知道了', Icons.check_rounded, () => Navigator.pop(context)),
      ],
    ),
  );

  Future<void> _settings(TidyState state) async {
    final action = await showDialog<_GameAction>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('游戏设置', textAlign: TextAlign.center),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        children: [
          for (final (label, icon, action) in const [
            ('继续游戏', Icons.play_arrow_rounded, null),
            ('任务提示', Icons.lightbulb_outline_rounded, _GameAction.task),
            ('重新开始', Icons.replay_rounded, _GameAction.restart),
            ('主菜单', Icons.grid_view_rounded, _GameAction.menu),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: _actionButton(
                label,
                icon,
                () => Navigator.pop(context, action),
              ),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _GameAction.menu:
        _openStart(state);
      case _GameAction.restart:
        await _startRound(state);
      case _GameAction.task:
        await _taskDialog(state);
      case null:
        break;
    }
  }

  Offset _roomPoint(Offset global) =>
      (_scene.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        global,
      );

  static const _catBall = 'cat-ball';
  static const _catSpot = Offset(198, 247);
  static const _ballSpot = Offset(396, 353);

  void _endDrag({required bool save}) {
    final drag = _drag;
    if (drag == null) return;
    setState(() => _drag = null);
    if (!save) return;
    if (drag.id == _catBall) {
      if ((drag.center - _catSpot).distance <= 62) {
        widget.state.interactWithCat(
          giveBall: true,
          generation: drag.generation,
        );
      }
    } else {
      widget.state.move(drag.id, drag.center, drag.generation);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      return SizedBox.expand(
        child: ColoredBox(
          color: const Color(0xfffff4df),
          child: !_started
              ? _startPage(state)
              : state.reviewing
              ? _results(state)
              : _play(state),
        ),
      );
    },
  );

  Future<void> _openRoomActivity(TidyState state) async {
    if (!state.active || !state.roomActivityAvailable || _drag != null) return;
    final round = state.round;
    void complete() => state.completeRoomActivity(round);
    await showDialog<void>(
      context: context,
      builder: (_) => round.room == Room.kitchen
          ? _PicnicActivity(onComplete: complete)
          : _BookmarkActivity(onComplete: complete),
    );
  }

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
                onPressed: state.active ? () => _settings(state) : null,
                icon: const Icon(Icons.settings_rounded),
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
                onPressed: state.active ? state.finish : null,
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
            if (state.roomActivityAvailable)
              Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 56),
                  child: FilledButton.tonalIcon(
                    onPressed: state.active
                        ? () => _openRoomActivity(state)
                        : null,
                    icon: Icon(
                      state.round.room == Room.kitchen
                          ? Icons.restaurant_rounded
                          : Icons.bookmark_rounded,
                    ),
                    label: Text(
                      state.round.room == Room.kitchen ? '小熊野餐' : '书签记忆',
                    ),
                  ),
                ),
              )
            else
              Align(
                alignment: Alignment.topCenter,
                child: IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 56),
                    child: Chip(
                      backgroundColor: const Color(0xffffecbb),
                      label: Text(
                        '${state.round.difficulty.label} · ${state.round.room.label}',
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

  Widget _scoreStamp(TidyState state) {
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
            border: Border.all(color: red, width: 3),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            child: Semantics(
              label: '整理得分',
              child: Text(
                '${state.round.score} 分',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(color: red, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _results(TidyState state) => _flowPage(
    const EdgeInsets.all(16),
    (viewport) => Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          children: [
            Align(alignment: Alignment.topRight, child: _scoreStamp(state)),
            Text(
              '${state.round.taskComplete ? '小任务完成' : '小任务待完成'} · 共 ${state.stars} 星',
              style: const TextStyle(color: Color(0xff30243c)),
            ),
            if (state.justUnlockedAdvanced)
              const Text(
                '进阶档已解锁',
                style: TextStyle(
                  color: Color(0xff176044),
                  fontWeight: FontWeight.bold,
                ),
              ),
            SizedBox(height: viewport.height >= 520 ? 24 : 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: viewport.width >= 600 ? 32 : 20,
              runSpacing: viewport.height >= 520 ? 24 : 16,
              children: [
                for (final storage in state.round.room.categories)
                  _categoryResult(
                    categoryLabels[storage]!,
                    _categorySprites[storage]!,
                    state.round.countsFor(storage),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        Column(
          children: [
            _actionButton(
              '再来一局',
              Icons.replay_rounded,
              state.active ? () => _startRound(state) : null,
            ),
            SizedBox(
              height: viewport.height >= 520
                  ? 18
                  : viewport.height >= 340
                  ? 10
                  : 6,
            ),
            _actionButton(
              '主菜单',
              Icons.grid_view_rounded,
              state.active ? () => _openStart(state) : null,
            ),
          ],
        ),
      ],
    ),
  );

  Widget _categoryResult(
    String label,
    String sprite,
    ({int correct, int incorrect}) counts,
  ) => DecoratedBox(
    key: ValueKey('tidy-result-$label'),
    decoration: BoxDecoration(
      color: const Color(0xfff0e9fb),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _sprite(sprite),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xff30243c),
              fontWeight: FontWeight.bold,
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
              ),
              const SizedBox(width: 16),
              _count(
                Icons.cancel,
                '待调整',
                counts.incorrect,
                const Color(0xff8c342b),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _count(IconData icon, String label, int count, Color color) =>
      Semantics(
        container: true,
        label: '$label $count 件',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 2),
            Text(
              '$count',
              style: TextStyle(color: color, fontWeight: FontWeight.bold),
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
      Widget sprite(String id) => Center(
        child: Transform.scale(
          scaleX: spriteSize.width / itemSize.width,
          scaleY: spriteSize.height / itemSize.height,
          child: _sprite(id == _catBall ? 'ball' : id),
        ),
      );
      return FittedBox(
        fit: BoxFit.fill,
        key: const ValueKey('tidy-room'),
        child: SizedBox.fromSize(
          key: _scene,
          size: roomSize,
          child: Stack(
            children: [
              Positioned.fill(child: _art(state.round.room)),
              for (final entry in state.round.positions.entries)
                _item(
                  state,
                  entry.key,
                  entry.value,
                  sprite(entry.key),
                  hitSize,
                ),
              if (state.catEvent != CatEvent.hidden)
                ..._catScene(state, sprite, scaleX, scaleY),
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

  List<Widget> _catScene(
    TidyState state,
    Widget Function(String) sprite,
    double scaleX,
    double scaleY,
  ) {
    final event = state.catEvent;
    final waiting = event == CatEvent.waiting;
    final playedBall = event == CatEvent.playedBall;
    final generation = state.dragGeneration;
    final size = Size(
      80 * math.min(scaleX, scaleY) / scaleX,
      64 * math.min(scaleX, scaleY) / scaleY,
    );
    return [
      Positioned(
        left: _catSpot.dx - size.width / 2,
        top: _catSpot.dy - size.height / 2,
        width: size.width,
        height: size.height,
        child: TweenAnimationBuilder<double>(
          key: ValueKey((generation, event)),
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : Duration(milliseconds: waiting ? 850 : 1150),
          builder: (context, progress, child) {
            // 从玩具箱探头后跑到书架旁；回应完成后退出房间。
            final peek = (progress * 4).clamp(0.0, 1.0).toDouble();
            final run = ((progress - .25) / .75).clamp(0.0, 1.0).toDouble();
            final roll = (progress * 1.6).clamp(0.0, 1.0).toDouble();
            final offset = waiting
                ? Offset(
                    297 * (1 - run),
                    28 * (1 - peek) - 13 * math.sin(math.pi * run),
                  )
                : Offset(
                    playedBall ? 18 * roll : -18 * progress,
                    -12 * math.sin(math.pi * roll),
                  );
            return IgnorePointer(
              ignoring: !waiting || progress < 1,
              child: Opacity(
                opacity: waiting
                    ? peek
                    : ((1 - progress) * 4).clamp(0.0, 1.0).toDouble(),
                child: Transform.translate(
                  offset: offset,
                  child: Transform.rotate(
                    angle: playedBall ? 2 * math.pi * roll : 0,
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: Semantics(
            label: waiting ? '捣蛋小猫，点它拿回袜子' : null,
            button: waiting,
            child: GestureDetector(
              key: const ValueKey('tidy-cat'),
              behavior: HitTestBehavior.opaque,
              onTap: waiting && _drag == null
                  ? () => state.interactWithCat(
                      giveBall: false,
                      generation: generation,
                    )
                  : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Positioned.fill(child: CatArt()),
                  Positioned(
                    left:
                        size.width *
                        (waiting
                            ? .24
                            : playedBall
                            ? .52
                            : .04),
                    top: size.height * (waiting ? .52 : .73),
                    width: size.width * .39,
                    height: size.height * .49,
                    child: FittedBox(
                      child: _sprite(playedBall ? 'ball' : 'socks'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (waiting) ...[
        Positioned(
          left: _catSpot.dx - 63,
          top: _catSpot.dy + size.height / 2,
          width: 126,
          child: const IgnorePointer(
            child: Text(
              '点小猫，或拖皮球给它',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xff51324c),
              ),
            ),
          ),
        ),
        _item(state, _catBall, _ballSpot, sprite(_catBall), const Size(56, 54)),
      ],
    ];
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
    child: Semantics(
      label: id == _catBall ? '拖给小猫的皮球' : items[id]!.name,
      child: GestureDetector(
        key: ValueKey('tidy-item-$id'),
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: (details) {
          final generation = state.dragGeneration;
          if (_drag != null || !state.canMove(generation)) return;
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
          if (drag == null ||
              drag.id != id ||
              !state.canMove(drag.generation)) {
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
        onPanEnd: (_) {
          if (_drag?.id == id) _endDrag(save: true);
        },
        onPanCancel: () {
          if (_drag?.id == id) _endDrag(save: false);
        },
        child: Opacity(opacity: _drag?.id == id ? 0 : 1, child: sprite),
      ),
    ),
  );

  Widget _sprite(String id) => _activityItem(id);
}

Widget _activityItem(String id) => SizedBox.fromSize(
  size: itemSize,
  child: ItemArt(id: id),
);

class _PicnicActivity extends StatefulWidget {
  const _PicnicActivity({required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<_PicnicActivity> createState() => _PicnicActivityState();
}

class _PicnicActivityState extends State<_PicnicActivity> {
  bool _hasCup = false;
  String? _fruit;

  static const _reactions = {
    'banana': ('喂？香蕉电话接通啦！', Icons.phone_in_talk_rounded),
    'apple': ('咔嚓！这一口好脆！', Icons.sentiment_very_satisfied_rounded),
    'orange': ('橙子像个小太阳！', Icons.wb_sunny_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final fruit = _fruit;
    final reaction = _reactions[fruit];
    return AlertDialog(
      scrollable: true,
      title: const Text('小熊野餐'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            key: ValueKey(fruit),
            tween: Tween(begin: 0, end: 1),
            duration:
                reaction == null || MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 550),
            builder: (_, progress, child) => Transform.rotate(
              angle: .2 * math.sin(math.pi * progress),
              child: child,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const _PicnicBear(),
                if (fruit != null)
                  Positioned(
                    right: -16,
                    top: fruit == 'banana' ? 4 : 29,
                    child: _activityItem(fruit),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              reaction?.$1 ?? (_hasCup ? '再挑一份水果吧，哪种都可以！' : '野餐要用杯子，帮小熊拿一个吧！'),
              textAlign: TextAlign.center,
            ),
          ),
          if (reaction != null)
            Icon(reaction.$2, color: const Color(0xff9e5525))
          else if (_hasCup)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                for (final id in _reactions.keys)
                  TextButton(
                    onPressed: () {
                      setState(() => _fruit = id);
                      widget.onComplete();
                    },
                    child: Column(
                      children: [_activityItem(id), Text(items[id]!.name)],
                    ),
                  ),
              ],
            )
          else
            TextButton.icon(
              onPressed: () => setState(() => _hasCup = true),
              icon: _activityItem('cup'),
              label: const Text('拿杯子'),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('返回整理'),
        ),
      ],
    );
  }
}

class _PicnicBear extends StatelessWidget {
  const _PicnicBear();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 98,
    height: 76,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          left: 8,
          top: 2,
          child: CircleAvatar(radius: 15, backgroundColor: Color(0xffbd7e50)),
        ),
        Positioned(
          right: 8,
          top: 2,
          child: CircleAvatar(radius: 15, backgroundColor: Color(0xffbd7e50)),
        ),
        Positioned(
          bottom: 0,
          child: CircleAvatar(radius: 35, backgroundColor: Color(0xffd69b68)),
        ),
        Positioned(
          bottom: 7,
          child: CircleAvatar(
            radius: 15,
            backgroundColor: Color(0xffffdfb4),
            child: Icon(Icons.favorite, size: 13, color: Color(0xff613e35)),
          ),
        ),
        Positioned(
          left: 33,
          top: 33,
          child: CircleAvatar(radius: 3, backgroundColor: Color(0xff613e35)),
        ),
        Positioned(
          right: 33,
          top: 33,
          child: CircleAvatar(radius: 3, backgroundColor: Color(0xff613e35)),
        ),
      ],
    ),
  );
}

class _BookmarkActivity extends StatefulWidget {
  const _BookmarkActivity({required this.onComplete});

  final VoidCallback onComplete;

  @override
  State<_BookmarkActivity> createState() => _BookmarkActivityState();
}

class _BookmarkActivityState extends State<_BookmarkActivity> {
  static const _patterns = [
    ('星星', Icons.star_rounded, Color(0xffa65b00)),
    ('爱心', Icons.favorite_rounded, Color(0xffb72856)),
    ('月亮', Icons.nightlight_round, Color(0xff6048a8)),
  ];
  final _answer = math.Random().nextInt(_patterns.length);
  bool _closed = false;
  bool _matched = false;
  bool _retry = false;

  Widget _bookmark(int index) {
    final (label, icon, color) = _patterns[index];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 32, color: color),
        Text('$label书签'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('书签记忆'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_closed || _matched)
          _bookmark(_answer)
        else
          _activityItem('envelope'),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            _matched
                ? '找到了！就是这枚书签。'
                : !_closed
                ? '看一眼书签，准备好了就合上信封。'
                : _retry
                ? '再试一次，也可以再看一眼。'
                : '哪一枚书签藏在信封里？',
            textAlign: TextAlign.center,
          ),
        ),
        if (!_matched)
          if (_closed) ...[
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < _patterns.length; i++)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _matched = i == _answer;
                        _retry = !_matched;
                      });
                      if (_matched) widget.onComplete();
                    },
                    child: _bookmark(i),
                  ),
              ],
            ),
            TextButton(
              onPressed: () => setState(() => _closed = false),
              child: const Text('再看一眼'),
            ),
          ] else
            FilledButton(
              onPressed: () => setState(() {
                _closed = true;
                _retry = false;
              }),
              child: const Text('合上信封'),
            ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('返回整理'),
      ),
    ],
  );
}

import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import 'store_room.dart';

import 'room_art.dart';
import 'rules.dart';
import 'tidy_shop.dart';
import 'tidy_state.dart';

enum _GameAction { menu, restart }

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
  bool _shopOpen = false;
  bool _storageRoomOpen = false;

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

  void _startRound(TidyState state, {bool fromMenu = false}) {
    state.newRound(
      room: fromMenu ? _selectedRoom : null,
      difficulty: fromMenu ? _selectedDifficulty : null,
    );
    setState(() {
      _drag = null;
      _started = true;
    });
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
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '我会整理',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: const Color(0xff30243c),
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                  ),
                ),
                MenuAnchor(
                  menuChildren: [
                    for (final character in state.availableCharacters)
                      MenuItemButton(
                        onPressed: state.active
                            ? () => state.selectCharacter(character)
                            : null,
                        leadingIcon: character == state.character
                            ? const Icon(Icons.check_rounded)
                            : null,
                        child: Text(character.label),
                      ),
                  ],
                  builder: (context, controller, _) => Tooltip(
                    message: '选择伙伴',
                    child: TextButton(
                      key: const ValueKey('tidy-select-character'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: state.active
                          ? () => controller.isOpen
                                ? controller.close()
                                : controller.open()
                          : null,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(state.character.label),
                          const Icon(Icons.arrow_drop_down_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
                const Icon(Icons.star_rounded, color: Color(0xffae6200)),
                Text(
                  '${state.stars} 星',
                  style: const TextStyle(color: Color(0xff30243c)),
                ),
                const SizedBox(width: 4),
                TextButton(
                  key: const ValueKey('tidy-storage-room-open'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: state.active
                      ? () => setState(() => _storageRoomOpen = true)
                      : null,
                  child: const Text('储藏室'),
                ),
                TextButton(
                  key: const ValueKey('tidy-shop-open'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: state.active
                      ? () => setState(() => _shopOpen = true)
                      : null,
                  child: const Text('星星商店'),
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

  Future<void> _settings(TidyState state) async {
    final action = await showDialog<_GameAction>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('游戏设置', textAlign: TextAlign.center),
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        children: [
          for (final (label, icon, action) in const [
            ('继续游戏', Icons.play_arrow_rounded, null),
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
        _startRound(state);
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
    if (drag.id == _taskProp) {
      final delta = _roomPoint(release) - _characterSpot;
      final viewport = _viewport!;
      final scaleX = viewport.width / roomSize.width;
      final scaleY = viewport.height / roomSize.height;
      if (Offset(delta.dx * scaleX, delta.dy * scaleY).distance <=
          _characterSize.width / 2 * math.min(scaleX, scaleY)) {
        widget.state.deliverRoomTask(drag.generation);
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
          child: _storageRoomOpen
              ? StoreRoom(
                  state: state,
                  onClose: () => setState(() => _storageRoomOpen = false),
                )
              : _shopOpen
              ? TidyShop(
                  state: state,
                  onClose: () => setState(() => _shopOpen = false),
                )
              : !_started
              ? _startPage(state)
              : state.reviewing
              ? _results(state)
              : _play(state),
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
              '${state.roomTask == RoomTask.completed ? '任务完成 · ' : ''}共 ${state.stars} 星',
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
                    state.round,
                    categoryLabels[storage]!,
                    _categorySprites[storage]!,
                    state.round.countsFor(storage),
                    [
                      for (final id in state.round.positions.keys)
                        if (state.round.itemDetails(id).storage == storage &&
                            !state.round.isCorrect(id))
                          id,
                    ],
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
    Round round,
    String label,
    String sprite,
    ({int correct, int incorrect}) counts,
    List<String> misplaced,
  ) => Material(
    key: ValueKey('tidy-result-$label'),
    color: const Color(0xfff0e9fb),
    borderRadius: BorderRadius.circular(12),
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
          if (misplaced.isNotEmpty)
            SizedBox(
              width: 146,
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                minTileHeight: 40,
                title: const Text('查看待调整', style: TextStyle(fontSize: 13)),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final id in misplaced)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _sprite(round.itemArtId(id)),
                            Text(round.itemDetails(id).name),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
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
          child: _sprite(
            state.round.itemArtId(
              id == _taskProp ? state.character.requestItem : id,
            ),
          ),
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
              if (state.roomTask != RoomTask.hidden)
                Positioned.fill(
                  child: _taskScene(state, sprite, hitSize, scaleX, scaleY),
                ),
              for (final entry in state.round.positions.entries)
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
    return TweenAnimationBuilder<double>(
      key: ValueKey((state.round, state.roomTask)),
      tween: Tween(begin: 0, end: 1),
      duration: reducedMotion
          ? Duration.zero
          : Duration(milliseconds: waiting ? 650 : 760),
      builder: (context, progress, characterArt) {
        final t = reducedMotion ? 1.0 : progress;
        final hop = t == 1 ? 0.0 : math.sin(math.pi * t);
        final showPrompt = !waiting || t == 1;
        return Stack(
          children: [
            Positioned(
              left:
                  _characterSpot.dx -
                  size.width / 2 +
                  (waiting ? 96 * (1 - Curves.easeOut.transform(t)) : 0),
              top: _characterSpot.dy - size.height / 2 - hop * 24,
              width: size.width,
              height: size.height,
              child: Transform.scale(
                scale: waiting ? 1 : 1 + .22 * hop,
                child: characterArt,
              ),
            ),
            if (showPrompt)
              Positioned(
                right: 38,
                top: 40,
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
                            waiting ? character.requestLine : '任务完成 · +1 星',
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
            if (waiting && showPrompt)
              _item(state, _taskProp, _propSpot, sprite(_taskProp), hitSize),
          ],
        );
      },
      child: IgnorePointer(
        key: const ValueKey('tidy-task-character'),
        child: CompanionArt(
          character: character,
          outfit: state.outfitFor(character),
        ),
      ),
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
    child: Semantics(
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
        onPanEnd: (details) {
          if (_drag?.id == id) _endDrag(details.globalPosition);
        },
        onPanCancel: () {
          if (_drag?.id == id) _endDrag(null);
        },
        child: Opacity(opacity: _drag?.id == id ? 0 : 1, child: sprite),
      ),
    ),
  );

  Widget _sprite(String id) => SizedBox.fromSize(
    size: itemSize,
    child: ItemArt(id: id),
  );
}

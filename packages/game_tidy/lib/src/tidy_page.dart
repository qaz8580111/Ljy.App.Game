import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import 'room_art.dart';
import 'rules.dart';
import 'tidy_state.dart';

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
  bool _canResume = false;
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
    _canResume = true;
    _drag = null;
    _started = false;
  });

  void _start(TidyState state) {
    if (!_canResume ||
        _selectedRoom != state.round.room ||
        _selectedDifficulty != state.round.difficulty ||
        state.reviewing) {
      state.newRound(room: _selectedRoom, difficulty: _selectedDifficulty);
    }
    setState(() => _started = true);
  }

  Widget _startPage(TidyState state) => LayoutBuilder(
    builder: (context, bounds) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _sprite('blocks'),
                  Flexible(
                    child: Text(
                      '我会整理',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.star_rounded, color: Color(0xffae6200)),
                  Text('${state.stars} 星'),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                        onTap: state.active && state.isRoomUnlocked(room)
                            ? () => setState(() => _selectedRoom = room)
                            : null,
                        picture: _art(room),
                        height: bounds.maxHeight < 340 ? 64 : 100,
                      ),
                    ),
                ],
              ),
              Row(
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
                            ? () => setState(
                                () => _selectedDifficulty = difficulty,
                              )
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
              const SizedBox(height: 4),
              FilledButton.icon(
                key: const ValueKey('tidy-start'),
                onPressed: state.active ? () => _start(state) : null,
                icon: const Icon(Icons.play_arrow_rounded, size: 30),
                label: const Text('开始游戏'),
              ),
            ],
          ),
        ),
      ),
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

  Future<void> _newRound({Room? room, Difficulty? difficulty}) async {
    final state = widget.state;
    if (!state.active) return;
    final target = room ?? state.round.room;
    final unlocking = !state.isRoomUnlocked(target);
    if (unlocking && state.stars < target.cost) return;
    if (unlocking || !state.reviewing) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(unlocking ? '解锁${target.label}？' : '开始新局？'),
          content: Text(
            unlocking
                ? '花费 ${target.cost} 星解锁${target.label}，并开始一局新游戏。'
                : '当前房间的摆放会被替换。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('开始新局'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    state.newRound(room: target, difficulty: difficulty);
  }

  Widget _switchDifficulty(TidyState state) {
    final target = state.round.difficulty == Difficulty.standard
        ? Difficulty.advanced
        : Difficulty.standard;
    final locked = target == Difficulty.advanced && !state.advancedUnlocked;
    if (locked) {
      return const TextButton(
        onPressed: null,
        child: Text('进阶未解锁：标准档放对至少 75%'),
      );
    }
    return TextButton(
      style: TextButton.styleFrom(foregroundColor: const Color(0xff30243c)),
      onPressed: state.active ? () => _newRound(difficulty: target) : null,
      child: Text('${target.label} ${target.minItems}–${target.maxItems} 件'),
    );
  }

  Widget _switchRoom(TidyState state, Room target) {
    final locked = !state.isRoomUnlocked(target);
    return TextButton(
      style: TextButton.styleFrom(foregroundColor: const Color(0xff30243c)),
      onPressed: state.active && (!locked || state.stars >= target.cost)
          ? () => _newRound(room: target)
          : null,
      child: Text(
        locked ? '解锁${target.label}（${target.cost} 星）' : '去${target.label}',
      ),
    );
  }

  Offset _roomPoint(Offset global) =>
      (_scene.currentContext!.findRenderObject()! as RenderBox).globalToLocal(
        global,
      );

  void _endDrag({required bool save}) {
    final drag = _drag;
    if (drag == null) return;
    setState(() => _drag = null);
    if (save) widget.state.move(drag.id, drag.center, drag.generation);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      return ColoredBox(
        color: const Color(0xfffff4df),
        child: !_started
            ? _startPage(state)
            : state.reviewing
            ? Center(child: SingleChildScrollView(child: _results(state)))
            : Column(
                children: [
                  Expanded(child: _room(state)),
                  Row(
                    children: [
                      IconButton(
                        onPressed: state.active
                            ? () => _openStart(state)
                            : null,
                        tooltip: '选择房间和难度',
                        icon: const Icon(Icons.grid_view_rounded),
                      ),
                      Expanded(
                        child: Text(
                          '${state.round.room.label} · ${state.stars} 星 · 小任务：把${categoryLabels[state.round.task]}都收好',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xff30243c)),
                        ),
                      ),
                      FilledButton(
                        onPressed: state.active ? state.finish : null,
                        child: const Text('整理好了'),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ],
              ),
      );
    },
  );

  Widget _results(TidyState state) => Card(
    color: const Color(0xfffffcf4),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '整理得分：${state.round.score} 分',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: const Color(0xff30243c),
              fontWeight: FontWeight.bold,
            ),
          ),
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
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final storage in state.round.room.categories)
                _categoryResult(
                  categoryLabels[storage]!,
                  _categorySprites[storage]!,
                  state.round.countsFor(storage),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              FilledButton(
                onPressed: state.active ? _newRound : null,
                child: const Text('再玩一局'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xff30243c),
                ),
                onPressed: state.active ? state.continueRound : null,
                child: const Text('继续调整'),
              ),
              for (final room in Room.values)
                if (room != state.round.room) _switchRoom(state, room),
              TextButton.icon(
                onPressed: state.active ? () => _openStart(state) : null,
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('选择房间和难度'),
              ),
              if (state.justUnlockedAdvanced) _switchDifficulty(state),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xff30243c),
                ),
                onPressed: state.active ? widget.onExit : null,
                child: const Text('返回大厅'),
              ),
            ],
          ),
        ],
      ),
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
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _sprite(sprite),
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
              const SizedBox(width: 8),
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
      final wide = bounds.maxWidth > bounds.maxHeight;
      final scaleX = wide ? bounds.maxWidth / roomSize.width : scale;
      final scaleY = wide ? bounds.maxHeight / roomSize.height : scale;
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
          child: _sprite(id),
        ),
      );
      final board = FittedBox(
        fit: wide ? BoxFit.fill : BoxFit.contain,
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
      return wide ? SizedBox.expand(child: board) : Center(child: board);
    },
  );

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
      label: items[id]!.name,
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

  Widget _sprite(String id) => SizedBox.fromSize(
    size: itemSize,
    child: ItemArt(id: id),
  );
}

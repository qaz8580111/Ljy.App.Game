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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: state.reviewing
              ? Center(child: SingleChildScrollView(child: _results(state)))
              : Column(
                  children: [
                    Text(
                      '${state.round.room.label} · ${state.stars} 星\n小任务：把${categoryLabels[state.round.task]}都收好',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xff30243c)),
                    ),
                    Expanded(child: _room(state)),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: state.active ? _newRound : null,
                          child: const Text('开始新局'),
                        ),
                        for (final room in Room.values)
                          if (room != state.round.room)
                            _switchRoom(state, room),
                        _switchDifficulty(state),
                        FilledButton(
                          onPressed: state.active ? state.finish : null,
                          child: const Text('整理好了'),
                        ),
                      ],
                    ),
                  ],
                ),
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
      return Center(
        child: FittedBox(
          key: const ValueKey('tidy-room'),
          child: SizedBox.fromSize(
            key: _scene,
            size: roomSize,
            child: Stack(
              children: [
                Positioned.fill(
                  child: switch (state.round.room) {
                    Room.bedroom => const RoomArt(),
                    Room.kitchen => const KitchenArt(),
                    Room.study => const StudyArt(),
                  },
                ),
                for (final entry in state.round.positions.entries)
                  _item(state, entry.key, entry.value),
                if (drag != null)
                  Positioned(
                    left: drag.center.dx - itemSize.width / 2,
                    top: drag.center.dy - itemSize.height / 2,
                    child: IgnorePointer(child: _sprite(drag.id)),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _item(TidyState state, String id, Offset center) => Positioned(
    key: ValueKey(id),
    left: center.dx - itemSize.width / 2,
    top: center.dy - itemSize.height / 2,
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
          if (drag == null || drag.id != id || !state.canMove(drag.generation))
            return;
          final position = clampPosition(
            _roomPoint(details.globalPosition) - drag.grab,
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
        child: Opacity(opacity: _drag?.id == id ? 0 : 1, child: _sprite(id)),
      ),
    ),
  );

  Widget _sprite(String id) => SizedBox.fromSize(
    size: itemSize,
    child: ItemArt(id: id),
  );
}

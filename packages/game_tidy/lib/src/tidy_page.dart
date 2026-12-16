import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import 'room_art.dart';
import 'rules.dart';
import 'tidy_state.dart';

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

  Future<void> _newRound() async {
    final state = widget.state;
    if (!state.active) return;
    if (!state.reviewing || state.round.score != 100) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('开始新局？'),
          content: const Text('当前房间的摆放会被替换。'),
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
    state.newRound();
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
          child: state.askToContinue || state.reviewing
              ? Center(child: SingleChildScrollView(child: _menu(state)))
              : Column(
                  children: [
                    const Text('儿童房 · 按自己的想法摆放物品', textAlign: TextAlign.center),
                    Expanded(child: _room(state)),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: state.active ? _newRound : null,
                          child: const Text('开始新局'),
                        ),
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

  Widget _menu(TidyState state) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        state.reviewing ? '整理得分：${state.round.score} 分' : '继续整理儿童房？',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      if (state.reviewing) ...[
        Text(
          '${state.round.correctCount} / ${state.round.positions.length} 件物品放在合适的位置',
        ),
        const SizedBox(height: 8),
        for (final id in state.round.positions.keys)
          Text(
            '${items[id]!.name}：${state.round.isCorrect(id) ? '放得合适' : '还可以调整'}',
          ),
      ],
      const SizedBox(height: 12),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          FilledButton(
            onPressed: state.active ? state.continueRound : null,
            child: const Text('继续整理'),
          ),
          TextButton(
            onPressed: state.active ? _newRound : null,
            child: Text(state.reviewing ? '再玩一局' : '开始新局'),
          ),
          if (state.reviewing)
            TextButton(
              onPressed: state.active ? widget.onExit : null,
              child: const Text('返回大厅'),
            ),
        ],
      ),
    ],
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
                const Positioned.fill(child: RoomArt()),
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

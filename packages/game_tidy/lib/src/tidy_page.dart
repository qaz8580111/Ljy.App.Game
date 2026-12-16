import 'package:flutter/material.dart';

import 'rules.dart';
import 'tidy_state.dart';

typedef _Drag = ({String item, int generation, int layout});

class TidyPage extends StatefulWidget {
  const TidyPage({super.key, required this.state, required this.onExit});

  final TidyState state;
  final VoidCallback onExit;

  @override
  State<TidyPage> createState() => _TidyPageState();
}

class _TidyPageState extends State<TidyPage> {
  Size? _size;
  int _layout = 0;

  Future<void> _newRound() async {
    final state = widget.state;
    if (!state.active) return;
    if (!state.round.complete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('开始新局？'),
          content: const Text('这一局的整理进度会被替换。'),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size != _size) {
          _size = size;
          _layout++;
        }
        final state = widget.state;
        final round = state.round;
        return ColoredBox(
          color: round.room.color,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Center(
              child: state.askToContinue
                  ? SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(round.room.icon, size: 48),
                          Text(
                            '上次整理到：${round.room.name} ${round.placed.length}/${round.total}',
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: state.active
                                ? state.continueRound
                                : null,
                            child: const Text('继续整理'),
                          ),
                          TextButton(
                            onPressed: state.active ? _newRound : null,
                            child: const Text('开始新局'),
                          ),
                        ],
                      ),
                    )
                  : FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox(
                        width: 390,
                        height: 390,
                        child: _board(state, round),
                      ),
                    ),
            ),
          ),
        );
      },
    ),
  );

  Widget _board(TidyState state, Round round) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(round.room.icon),
          const SizedBox(width: 8),
          Text(
            '${round.room.name}  ·  ${round.placed.length}/${round.total}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ],
      ),
      SizedBox(
        height: 30,
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: Text(
              round.complete
                  ? '整理完成！每件物品都回家了。'
                  : state.feedback ?? '把物品拖进合适的收纳区',
            ),
          ),
        ),
      ),
      SizedBox(
        height: 87,
        child: Row(
          children: [
            for (var index = 0; index < round.room.bins.length; index++)
              Expanded(child: _target(state, round, index)),
          ],
        ),
      ),
      const SizedBox(height: 8),
      for (var row = 0; row < slotCount ~/ 3; row++)
        SizedBox(
          height: 55,
          child: Row(
            children: [
              for (var col = 0; col < 3; col++)
                Expanded(child: _slot(state, round, row * 3 + col)),
            ],
          ),
        ),
      const Spacer(),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(
            onPressed: state.active ? _newRound : null,
            child: Text(round.complete ? '再玩一局' : '开始新局'),
          ),
          if (round.complete)
            FilledButton(
              onPressed: state.active ? widget.onExit : null,
              child: const Text('返回大厅'),
            ),
        ],
      ),
    ],
  );

  Widget _slot(TidyState state, Round round, int slot) {
    final item = round.slots[slot];
    if (item == null || round.placed.containsKey(item))
      return const SizedBox.shrink();
    final tile = _tile(round, item);
    return Center(
      child: Draggable<_Drag>(
        key: ValueKey((round, slot, state.dragGeneration, _layout)),
        data: (item: item, generation: state.dragGeneration, layout: _layout),
        maxSimultaneousDrags: state.active ? 1 : 0,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: Transform.translate(
          offset: const Offset(-44, -52),
          child: Material(
            type: MaterialType.transparency,
            child: _tile(round, item),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.25, child: tile),
        child: tile,
      ),
    );
  }

  Widget _tile(Round round, String item) => Container(
    width: 88,
    height: 50,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          round.room.iconFor(item),
          color: const Color(0xff554496),
          size: 23,
        ),
        Text(
          item,
          style: const TextStyle(fontSize: 12, color: Color(0xff211933)),
        ),
      ],
    ),
  );

  Widget _target(TidyState state, Round round, int index) {
    final bin = round.room.bins[index];
    return DragTarget<_Drag>(
      onWillAcceptWithDetails: (details) =>
          details.data.layout == _layout &&
          state.canDrop(details.data.item, details.data.generation),
      onAcceptWithDetails: (details) {
        final drag = details.data;
        if (drag.layout == _layout)
          state.drop(drag.item, drag.generation, index);
      },
      builder: (context, candidates, _) {
        final items = round.placed.entries.where(
          (entry) => entry.value == index,
        );
        final correct = candidates.any(
          (drag) =>
              drag != null &&
              drag.layout == _layout &&
              state.canDrop(drag.item, drag.generation) &&
              round.room.accepts(drag.item, index),
        );
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: bin.color,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: correct ? const Color(0xff19734c) : Colors.black26,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(bin.icon, size: 22),
              Text(
                bin.label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              Wrap(
                spacing: 3,
                children: [
                  for (final entry in items)
                    Icon(
                      round.room.iconFor(entry.key),
                      size: 17,
                      semanticLabel: entry.key,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

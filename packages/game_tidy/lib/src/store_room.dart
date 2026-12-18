import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'room_art.dart';
import 'shop_catalog.dart';
import 'tidy_state.dart';

class StoreRoom extends StatefulWidget {
  const StoreRoom({super.key, required this.state, required this.onClose});

  final TidyState state;
  final VoidCallback onClose;

  @override
  State<StoreRoom> createState() => _StoreRoomState();
}

class _StoreRoomState extends State<StoreRoom> {
  String? _dragging;
  Offset? _preview;
  bool _wardrobeOpen = false;
  TaskCharacter? _wardrobeCharacter;

  void _clearDrag() => setState(() {
    _dragging = null;
    _preview = null;
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: '返回菜单',
              onPressed: widget.onClose,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const Expanded(child: Text('我的储藏室')),
            TextButton(
              key: const ValueKey('tidy-wardrobe-open'),
              onPressed: () => setState(() => _wardrobeOpen = !_wardrobeOpen),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('角色换装'),
                  Icon(_wardrobeOpen ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
            Text('${widget.state.stars} 星'),
            const SizedBox(width: 16),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final decorations = widget.state.ownedDecorations.toList();
              final positions = widget.state.decorPositions;
              return Stack(
                key: const ValueKey('tidy-storage-room'),
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xffffe8b3), Color(0xffb5dfc0)],
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      width: double.infinity,
                      height: size.height * .2,
                      child: const ColoredBox(color: Color(0xffc99564)),
                    ),
                  ),
                  if (decorations.isEmpty)
                    const Center(child: Text('去星星商店兑换装饰，再拖到喜欢的位置吧。')),
                  for (final id in [
                    ...decorations.where((id) => id != _dragging),
                    if (_dragging case final id?) id,
                  ])
                    _decoration(
                      id,
                      size,
                      positions[id] ?? const Offset(.5, .62),
                    ),
                ],
              );
            },
          ),
        ),
        if (_wardrobeOpen) Expanded(child: _wardrobe()),
      ],
    ),
  );

  Widget _wardrobe() {
    final state = widget.state;
    final character = _wardrobeCharacter ?? state.character;
    final outfit = state.outfitFor(character);
    final wearables = shopGoods.entries.where(
      (entry) =>
          entry.value.wearable != null && state.ownedGoods.contains(entry.key),
    );
    return Material(
      color: const Color(0xfffffcf4),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 92,
                  child: CompanionArt(character: character, outfit: outfit),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final companion in state.availableCharacters)
                            ChoiceChip(
                              label: Text(companion.label),
                              selected: companion == character,
                              onSelected: (_) => setState(
                                () => _wardrobeCharacter = companion,
                              ),
                            ),
                        ],
                      ),
                      if (wearables.isEmpty)
                        const Text('还没有饰品或服饰，去星星商店兑换吧。')
                      else
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final entry in wearables)
                              _wearableAction(character, outfit, entry),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _wearableAction(
    TaskCharacter character,
    Map<WearableSlot, String> outfit,
    MapEntry<String, ShopGood> entry,
  ) {
    final slot = entry.value.wearable!.slot;
    final worn = outfit[slot] == entry.key;
    return OutlinedButton.icon(
      key: ValueKey('tidy-wardrobe-${entry.key}'),
      onPressed: widget.state.active
          ? () => widget.state.setWearable(
              character,
              slot,
              worn ? null : entry.key,
            )
          : null,
      icon: Icon(worn ? Icons.check_rounded : Icons.add_rounded),
      label: Text('${entry.value.name} · ${worn ? '脱下' : '穿戴'}'),
    );
  }

  Widget _decoration(String id, Size size, Offset saved) {
    const width = 52.0;
    const height = 48.0;
    final span = Offset(
      (size.width - width).clamp(1.0, double.infinity),
      (size.height - height).clamp(1.0, double.infinity),
    );
    final position = _dragging == id ? _preview! : saved;
    final good = shopGoods[id]!;
    return Positioned(
      key: ValueKey(id),
      left: position.dx * span.dx,
      top: position.dy * span.dy,
      child: Semantics(
        label: good.name,
        child: GestureDetector(
          key: ValueKey('tidy-decoration-$id'),
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (_) => setState(() {
            _dragging = id;
            _preview = saved;
          }),
          onPanUpdate: (details) => setState(() {
            final current = _preview!;
            _preview = Offset(
              (current.dx + details.delta.dx / span.dx).clamp(0, 1),
              (current.dy + details.delta.dy / span.dy).clamp(0, 1),
            );
          }),
          onPanEnd: (_) {
            widget.state.moveDecoration(id, _preview!);
            _clearDrag();
          },
          onPanCancel: _clearDrag,
          child: ItemArt(id: good.decorationArt!),
        ),
      ),
    );
  }
}

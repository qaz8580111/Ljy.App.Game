import 'dart:math' as math;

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

  void _clearDrag() => setState(() {
    _dragging = null;
    _preview = null;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final character = state.character;
      final outfit = state.avatarOutfit;
      final decorations = state.ownedDecorations;
      return SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '返回菜单',
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                Expanded(
                  child: Text(
                    '我的空间',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  key: const ValueKey('tidy-wardrobe-open'),
                  onPressed: () => setState(() {
                    _wardrobeOpen = !_wardrobeOpen;
                  }),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('卧室换装 / 关卡伙伴'),
                      Icon(
                        _wardrobeOpen ? Icons.expand_less : Icons.expand_more,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (decorations.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Text(
                  '去星星商店兑换装饰，再拖到喜欢的位置吧。',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final sideBySide =
                      constraints.maxWidth >= 520 &&
                      constraints.maxWidth > constraints.maxHeight;
                  return Flex(
                    direction: sideBySide ? Axis.horizontal : Axis.vertical,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: _room(outfit, decorations)),
                      if (_wardrobeOpen)
                        if (sideBySide)
                          SizedBox(
                            width: (constraints.maxWidth * .32).clamp(
                              196.0,
                              280.0,
                            ),
                            child: _wardrobe(character, outfit),
                          )
                        else
                          Expanded(child: _wardrobe(character, outfit)),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _room(Map<WearableSlot, String> outfit, Set<String> decorations) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final positions = widget.state.decorPositions;
          final avatarHeight = math.min(size.width * .48, size.height * .54);
          final avatarWidth = avatarHeight * 100 / 172;
          final dragging = _dragging;
          return Stack(
            key: const ValueKey('tidy-storage-room'),
            fit: StackFit.expand,
            children: [
              const PersonalRoomArt(),
              for (final id in [
                ...decorations.where((id) => id != dragging),
                if (dragging != null && decorations.contains(dragging))
                  dragging,
              ])
                _decoration(id, size, positions[id] ?? const Offset(.5, .62)),
              Positioned(
                left: size.width * .73 - avatarWidth / 2,
                bottom: size.height * .12,
                width: avatarWidth,
                height: avatarHeight,
                child: IgnorePointer(
                  child: Semantics(
                    label: '卧室角色',
                    child: PersonalAvatarArt(outfit: outfit),
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _wardrobe(TaskCharacter character, Map<WearableSlot, String> outfit) {
    final state = widget.state;
    final ownedGoods = state.ownedGoods;
    final wearables = shopGoods.entries.where(
      (entry) => entry.value.wearable != null && ownedGoods.contains(entry.key),
    );
    return Material(
      color: const Color(0xfffffcf4),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('关卡伙伴'),
            const Text('只在关卡中登场，不会替换卧室角色。'),
            Wrap(
              key: const ValueKey('tidy-select-character'),
              spacing: 8,
              children: [
                for (final companion in state.availableCharacters)
                  ChoiceChip(
                    label: Text(companion.label),
                    selected: companion == character,
                    onSelected: state.active
                        ? (_) => state.selectCharacter(companion)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Text('卧室角色换装'),
            if (wearables.isEmpty)
              const Text('还没有饰品或服饰，去星星商店兑换吧。')
            else
              Wrap(
                spacing: 8,
                children: [
                  for (final entry in wearables) _wearableAction(outfit, entry),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _wearableAction(
    Map<WearableSlot, String> outfit,
    MapEntry<String, ShopGood> entry,
  ) {
    final slot = entry.value.wearable!.slot;
    final worn = outfit[slot] == entry.key;
    return OutlinedButton.icon(
      key: ValueKey('tidy-wardrobe-${entry.key}'),
      onPressed: widget.state.active
          ? () => widget.state.setAvatarWearable(slot, worn ? null : entry.key)
          : null,
      icon: Icon(worn ? Icons.check_rounded : Icons.add_rounded),
      label: Text('${entry.value.name} · ${worn ? '脱下' : '穿戴'}'),
    );
  }

  Widget _decoration(String id, Size size, Offset saved) {
    final scale = math.min(1.0, math.min(size.width / 52, size.height / 96));
    final width = 52 * scale;
    final height = 48 * scale;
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
      width: width,
      height: height,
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
          onPanUpdate: (details) {
            if (_dragging != id) return;
            setState(() {
              final current = _preview!;
              _preview = Offset(
                (current.dx + details.delta.dx / span.dx).clamp(0, 1),
                (current.dy + details.delta.dy / span.dy).clamp(0, 1),
              );
            });
          },
          onPanEnd: (_) {
            if (_dragging != id) return;
            widget.state.moveDecoration(id, _preview!);
            _clearDrag();
          },
          onPanCancel: () {
            if (_dragging == id) _clearDrag();
          },
          child: ItemArt(id: good.decorationArt!),
        ),
      ),
    );
  }
}

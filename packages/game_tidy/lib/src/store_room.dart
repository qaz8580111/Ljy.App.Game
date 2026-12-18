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

  void _clearDrag() => setState(() {
    _dragging = null;
    _preview = null;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final outfit = state.avatarOutfit;
      final decorations = state.ownedDecorations;
      return SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  TidyBackButton(tooltip: '返回菜单', onPressed: widget.onClose),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '我的空间',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
            _belongings(state, outfit),
            if (decorations.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Text(
                  '去星星商店兑换装饰，再拖到喜欢的位置吧。',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            Expanded(child: _room(outfit, decorations)),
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

  Widget _belongings(TidyState state, Map<WearableSlot, String> outfit) {
    final visible = shopGoods.entries
        .where(
          (entry) =>
              state.ownedGoods.contains(entry.key) &&
              (entry.value.wearable != null || entry.key == 'cat_sticker'),
        )
        .toList();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        spacing: 8,
        children: [
          const Text('我的物品'),
          if (visible.isEmpty) const Text('还没有贴纸或衣饰'),
          for (final entry in visible)
            if (entry.value.wearable != null)
              _wearableAction(outfit, entry)
            else
              Chip(
                key: ValueKey('tidy-space-${entry.key}'),
                avatar: const FittedBox(child: CatArt()),
                label: Text(entry.value.name),
              ),
        ],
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

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'companion_roam.dart';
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
  final Map<(String, String, String), Future<Uint8List?>> _images = {};

  @override
  void initState() {
    super.initState();
    if (widget.state.isRemote) {
      // 首帧布局完成后再刷新，避免在构建期间通知监听者导致重建冲突。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.state.refreshRemoteRoom();
      });
    }
  }

  void _clearDrag() => setState(() {
    _dragging = null;
    _preview = null;
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final positions = state.decorPositions;
      final choices = state.roomCompanions;
      final selected = state.selectedRoomCompanion;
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
                  _companionPickerButton(state, choices, selected),
                ],
              ),
            ),
            if (state.loadingMyRoom) const LinearProgressIndicator(),
            if (state.myRoomError case final error?)
              Row(
                children: [
                  Expanded(child: Text(error)),
                  TextButton(
                    onPressed: state.active ? state.refreshRemoteRoom : null,
                    child: const Text('重试'),
                  ),
                ],
              ),
            if (positions.isEmpty && choices.isEmpty && !state.loadingMyRoom)
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: Text('去星星商店兑换物品，再拖到喜欢的位置吧。'),
              ),
            Expanded(
              child: _room(
                state,
                positions,
                _companionSpecs(state, [selected]),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _companionPickerButton(
    TidyState state,
    List<RoomCompanion> choices,
    RoomCompanion selected,
  ) {
    final selectable = choices.length >= 2 && state.active;
    return Semantics(
      label: '当前伙伴：${selected.label}${selectable ? '，点击切换' : ''}',
      button: selectable,
      child: GestureDetector(
        key: const ValueKey('tidy-companion-picker'),
        behavior: HitTestBehavior.opaque,
        onTap: selectable ? () => _showCompanionPicker(state) : null,
        child: Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xfffffcf4),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xffc27b32), width: 2),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _companionArt(state, selected),
              if (selectable)
                const Align(
                  alignment: Alignment.bottomRight,
                  child: CircleAvatar(
                    radius: 8,
                    backgroundColor: Color(0xff176044),
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCompanionPicker(TidyState state) async {
    final choices = state.roomCompanions;
    if (choices.length < 2) return;
    final current = state.character;
    final picked = await showDialog<TaskCharacter>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xfffffcf4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xffe2cbb3), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (final companion in choices)
                _companionOption(
                  dialogContext,
                  state,
                  companion,
                  selected: companion.character == current,
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || picked == null) return;
    state.selectCharacter(picked);
  }

  Widget _companionOption(
    BuildContext dialogContext,
    TidyState state,
    RoomCompanion companion, {
    required bool selected,
  }) {
    final character = companion.character;
    return Semantics(
      label: companion.label,
      selected: selected,
      button: character != null,
      child: GestureDetector(
        key: ValueKey('tidy-companion-option-${companion.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: character == null
            ? null
            : () => Navigator.pop(dialogContext, character),
        child: Container(
          width: 80,
          height: 80,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: selected ? const Color(0xffffecbb) : const Color(0xfffff4df),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? const Color(0xff176044)
                  : const Color(0xffe2cbb3),
              width: selected ? 3 : 2,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _companionArt(state, companion),
              if (selected)
                const Align(
                  alignment: Alignment.topRight,
                  child: CircleAvatar(
                    radius: 9,
                    backgroundColor: Color(0xff176044),
                    child: Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _room(
    TidyState state,
    Map<String, Offset> positions,
    List<CompanionRoamSpec> companions,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final avatarHeight = math.min(size.width * .48, size.height * .54);
      final avatarWidth = avatarHeight * 100 / 172;
      final dragging = _dragging;
      return Stack(
        key: const ValueKey('tidy-storage-room'),
        fit: StackFit.expand,
        children: [
          const PersonalRoomArt(),
          Positioned(
            left: size.width * .73 - avatarWidth / 2,
            bottom: size.height * .12,
            width: avatarWidth,
            height: avatarHeight,
            child: IgnorePointer(
              child: Semantics(label: '卧室角色', child: const PersonalAvatarArt()),
            ),
          ),
          if (companions.isNotEmpty)
            Positioned.fill(
              child: CompanionRoamLayer(
                companions: companions,
                reducedMotion: MediaQuery.disableAnimationsOf(context),
              ),
            ),
          for (final entry in positions.entries)
            if (entry.key != dragging)
              _decoration(entry.key, size, entry.value),
          if (dragging != null && positions.containsKey(dragging))
            _decoration(dragging, size, positions[dragging]!),
        ],
      );
    },
  );

  List<CompanionRoamSpec> _companionSpecs(
    TidyState state,
    List<RoomCompanion> companions,
  ) => [for (final companion in companions) _companionSpec(state, companion)];

  CompanionRoamSpec _companionSpec(TidyState state, RoomCompanion companion) {
    final character = companion.character;
    final remoteGood = state.isRemote
        ? state.remoteGoodFor(companion.id)
        : null;
    final hasRemoteArt = remoteGood != null && remoteGood.imageUrl.isNotEmpty;
    return CompanionRoamSpec(
      id: companion.id,
      label: companion.label,
      bubble: switch (character) {
        TaskCharacter.cat => '喵～我在这儿！',
        TaskCharacter.bear => '一起玩吧！',
        TaskCharacter.rabbit => '蹦蹦跳跳～',
        null => '你好呀！',
      },
      aspectRatio: hasRemoteArt ? 1.0 : _characterAspect(character),
      baseFacing: !hasRemoteArt && character == TaskCharacter.cat ? -1 : 1,
      seed: companion.id.hashCode,
      artBuilder: (context) => _companionArt(state, companion),
    );
  }

  Widget _companionArt(TidyState state, RoomCompanion companion) {
    final character = companion.character;
    final remoteGood = state.isRemote
        ? state.remoteGoodFor(companion.id)
        : null;
    final outfit = character == null
        ? const <WearableSlot, String>{}
        : state.outfitFor(character);
    if (remoteGood != null && remoteGood.imageUrl.isNotEmpty) {
      return _remoteCompanionArt(companion, remoteGood, outfit);
    }
    if (character != null) {
      return CompanionArt(character: character, outfit: outfit);
    }
    return const Center(child: FittedBox(child: Icon(Icons.pets_rounded)));
  }

  static double _characterAspect(TaskCharacter? character) =>
      switch (character) {
        TaskCharacter.bear => 98 / 76,
        _ => 80 / 64,
      };

  Future<Uint8List?> _imageFuture(TidyRemoteGood good) => _images.putIfAbsent(
    (good.sku, good.imageUrl, good.updatedAt),
    () => Future<Uint8List?>.sync(
      () => widget.state.remote!.image(good.imageUrl),
    ),
  );

  Widget _remoteCompanionArt(
    RoomCompanion companion,
    TidyRemoteGood good,
    Map<WearableSlot, String> outfit,
  ) {
    final character = companion.character;
    final fallback = character != null
        ? CompanionArt(character: character, outfit: outfit)
        : const Center(child: FittedBox(child: Icon(Icons.pets_rounded)));
    return FutureBuilder<Uint8List?>(
      future: _imageFuture(good),
      builder: (context, snapshot) {
        if (snapshot.hasError) return fallback;
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (context, error, stack) => fallback,
          );
        }
        if (snapshot.connectionState == ConnectionState.done) return fallback;
        return const Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }

  Widget _decoration(String id, Size size, Offset saved) {
    // Keep the default grid separated even in a narrow or short room.
    final scale = math.min(1.0, math.min(size.width / 300, size.height / 220));
    final width = 66 * scale;
    final height = 60 * scale;
    final span = Offset(
      (size.width - width).clamp(1.0, double.infinity),
      (size.height - height).clamp(1.0, double.infinity),
    );
    final position = _dragging == id ? _preview! : saved;
    final state = widget.state;
    final remoteGood = state.isRemote ? state.remoteGoodFor(id) : null;
    final label = remoteGood?.displayName ?? shopGoods[id]?.name ?? id;
    return Positioned(
      key: ValueKey(id),
      left: position.dx * span.dx,
      top: position.dy * span.dy,
      width: width,
      height: height,
      child: Semantics(
        label: label,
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
          child: state.isRemote ? _remoteArt(id, remoteGood) : _localArt(id),
        ),
      ),
    );
  }

  Widget _localArt(String id) {
    final good = shopGoods[id];
    if (good == null) return const FittedBox(child: CatArt());
    return switch (good) {
      ShopGood(decorationArt: final art?) => ItemArt(id: art),
      ShopGood(wearable: (:final art, slot: _)) => WearableItemArt(art: art),
      _ => const FittedBox(child: CatArt()),
    };
  }

  Widget _remoteArt(String id, TidyRemoteGood? good) {
    const placeholder = Center(
      child: FittedBox(child: Icon(Icons.inventory_2_outlined)),
    );
    if (good == null) return placeholder;
    return FutureBuilder<Uint8List?>(
      future: _imageFuture(good),
      builder: (context, snapshot) {
        if (snapshot.hasError) return placeholder;
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stack) => placeholder,
          );
        }
        if (snapshot.connectionState == ConnectionState.done) {
          return placeholder;
        }
        return const Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }
}

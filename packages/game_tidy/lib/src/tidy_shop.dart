import 'package:flutter/material.dart';

import 'room_art.dart';
import 'shop_catalog.dart';
import 'tidy_state.dart';

class TidyShop extends StatefulWidget {
  const TidyShop({super.key, required this.state, required this.onClose});

  final TidyState state;
  final VoidCallback onClose;

  @override
  State<TidyShop> createState() => _TidyShopState();
}

class _TidyShopState extends State<TidyShop> {
  String? _confirming;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final owned = state.ownedGoods;
      final theme = Theme.of(context).textTheme;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: '返回菜单',
                        onPressed: widget.onClose,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      Expanded(child: Text('星星商店', style: theme.headlineSmall)),
                      const Icon(Icons.star_rounded, color: Color(0xffae6200)),
                      Text(
                        '${state.stars} 星',
                        key: const ValueKey('tidy-shop-balance'),
                      ),
                    ],
                  ),
                  for (final entry in shopGoods.entries)
                    _goodCard(entry.key, entry.value),
                  const SizedBox(height: 12),
                  Text('我的收藏', style: theme.titleLarge),
                  if (!shopGoods.keys.any(owned.contains))
                    const Text('还没有收藏，兑换后会显示在这里。'),
                  for (final entry in shopGoods.entries)
                    if (owned.contains(entry.key))
                      Card(
                        child: ListTile(
                          leading: _picture(entry.key, entry.value),
                          title: Text(entry.value.name),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _goodCard(String id, ShopGood good) {
    final state = widget.state;
    final owned = state.ownedGoods.contains(id);
    final canAfford = state.stars >= good.price;
    final confirming = _confirming == id && !owned;
    final room = good.room;
    final hint = good.decorationArt != null
        ? (owned ? '可在储藏室自由摆放' : '兑换后可在储藏室自由摆放')
        : good.wearable != null
        ? (owned ? '在储藏室的角色换装中穿戴' : '兑换后可在储藏室为伙伴换装')
        : good.character != null
        ? (owned ? '可在主菜单选择此伙伴' : '兑换后可在主菜单选择此伙伴')
        : room != null && good.itemId != null
        ? (owned ? '从下一局${room.label}开始加入整理' : '兑换后从下一局${room.label}开始加入整理')
        : null;
    return Card(
      key: ValueKey('tidy-shop-$id'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: _picture(id, good),
              title: Text(good.name),
              isThreeLine: hint != null,
              subtitle: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hint == null ? '${good.price} 星' : '兑换价：${good.price} 星',
                  ),
                  if (hint != null) Text(hint),
                ],
              ),
            ),
            if (confirming) ...[
              Text('花费 ${good.price} 星兑换${good.name}？'),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: canAfford
                        ? () {
                            state.buyGood(id);
                            setState(() => _confirming = null);
                          }
                        : null,
                    child: Text(canAfford ? '确认兑换' : '余额不足'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _confirming = null),
                    child: const Text('取消'),
                  ),
                ],
              ),
            ] else
              FilledButton(
                onPressed: owned || !canAfford
                    ? null
                    : () => setState(() => _confirming = id),
                child: Text(owned ? '已拥有' : (canAfford ? '兑换' : '余额不足')),
              ),
          ],
        ),
      ),
    );
  }

  Widget _picture(String id, ShopGood good) {
    if (good.decorationArt case final art?) return ItemArt(id: art);
    if (good.wearable case (:final art, slot: _)) {
      return switch (art) {
        WearableArt.starClip => const Icon(
          Icons.star_rounded,
          color: Color(0xffae6200),
        ),
        WearableArt.blueScarf => const Icon(
          Icons.checkroom_rounded,
          color: Color(0xff2264ae),
        ),
      };
    }
    return switch (good.character) {
      TaskCharacter.bear => const Icon(
        Icons.pets_rounded,
        color: Color(0xff914e2b),
      ),
      TaskCharacter.rabbit => const Icon(
        Icons.pets_rounded,
        color: Color(0xffaa4973),
      ),
      _ when id == 'cat_sticker' => const SizedBox(
        width: 56,
        height: 44,
        child: FittedBox(child: CatArt()),
      ),
      _ => const Icon(Icons.collections_bookmark_rounded),
    };
  }
}

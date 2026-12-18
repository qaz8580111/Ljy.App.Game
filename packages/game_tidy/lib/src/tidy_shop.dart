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

enum _ShopCategory {
  all('全部', 'all'),
  companions('任务伙伴', 'companions'),
  roomItems('整理道具', 'room-items'),
  decorations('空间装饰', 'decorations'),
  wearables('角色换装', 'wearables'),
  stickers('收藏贴纸', 'other'),
  collection('我的收藏', 'collection');

  const _ShopCategory(this.label, this.keySuffix);

  final String label;
  final String keySuffix;

  static _ShopCategory of(ShopGood good) {
    if (good.character != null) return companions;
    if (good.room != null && good.itemId != null) return roomItems;
    if (good.decorationArt != null) return decorations;
    if (good.wearable != null) return wearables;
    return stickers;
  }
}

class _TidyShopState extends State<TidyShop> {
  _ShopCategory _category = _ShopCategory.all;
  String? _confirming;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      final theme = Theme.of(context).textTheme;
      final goods = shopGoods.entries.where((entry) {
        return switch (_category) {
          _ShopCategory.all => true,
          _ShopCategory.collection => state.ownedGoods.contains(entry.key),
          _ => _ShopCategory.of(entry.value) == _category,
        };
      }).toList();
      return SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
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
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            width: constraints.maxWidth < 400 ? 84 : 116,
                            child: Material(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              child: SingleChildScrollView(
                                primary: false,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        '商品分类',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                    for (final category in _ShopCategory.values)
                                      _categoryButton(category),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ListView.builder(
                              key: ValueKey(_category),
                              primary: false,
                              itemCount: goods.isEmpty ? 1 : goods.length,
                              itemBuilder: (context, index) {
                                if (goods.isEmpty) {
                                  return Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Text(
                                      _category == _ShopCategory.collection
                                          ? '还没有收藏，兑换后会显示在这里。'
                                          : '这个分类暂无商品。',
                                    ),
                                  );
                                }
                                final entry = goods[index];
                                return _goodCard(entry.key, entry.value);
                              },
                            ),
                          ),
                        ],
                      ),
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

  Widget _categoryButton(_ShopCategory category) {
    final selected = _category == category;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: TextButton(
        key: ValueKey('tidy-shop-category-${category.keySuffix}'),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          backgroundColor: selected ? colors.secondaryContainer : null,
          foregroundColor: selected ? colors.onSecondaryContainer : null,
        ),
        onPressed: () {
          if (selected) return;
          setState(() {
            _category = category;
            _confirming = null;
          });
        },
        child: Text(category.label, textAlign: TextAlign.center),
      ),
    );
  }

  Widget _goodCard(String id, ShopGood good) {
    final state = widget.state;
    final owned = state.ownedGoods.contains(id);
    final canAfford = state.stars >= good.price;
    final confirming = _confirming == id && !owned;
    final room = good.room;
    final hint = good.decorationArt != null
        ? (owned ? '可在我的空间自由摆放' : '兑换后可在我的空间自由摆放')
        : good.wearable != null
        ? (owned ? '可在我的空间为卧室角色穿戴' : '兑换后可在我的空间为卧室角色换装')
        : good.character != null
        ? (owned ? '可在我的空间选择此伙伴' : '兑换后可在我的空间选择此伙伴')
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 40,
                  height: 44,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _picture(id, good),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        good.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        hint == null
                            ? '${good.price} 星'
                            : '兑换价：${good.price} 星',
                      ),
                      if (hint != null) Text(hint),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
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

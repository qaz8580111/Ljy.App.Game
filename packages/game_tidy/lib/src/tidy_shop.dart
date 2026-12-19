import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'room_art.dart';
import 'shop_catalog.dart';
import 'tidy_state.dart';
import 'tidy_transactions.dart';

class TidyRemoteShop extends StatefulWidget {
  const TidyRemoteShop({super.key, required this.state, required this.onClose});

  final TidyState state;
  final VoidCallback onClose;

  @override
  State<TidyRemoteShop> createState() => _TidyRemoteShopState();
}

class _TidyRemoteShopState extends State<TidyRemoteShop> {
  bool _collection = false;
  bool _loading = true;
  bool _refreshing = false;
  bool _hasLoaded = false;
  bool _redeeming = false;
  bool _catalogUnavailable = false;
  String? _error;
  List<TidyRemoteGood> _goods = const [];
  final Map<(String, String, String), Future<Uint8List?>> _images = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_refreshing || _redeeming) return;
    final remote = widget.state.remote!;
    setState(() {
      _loading = !_hasLoaded;
      _refreshing = true;
      _error = null;
    });
    final progress = widget.state.refreshRemoteProgress();
    try {
      final goods = await remote.shop();
      if (!mounted) return;
      setState(() {
        _goods = List.unmodifiable(goods);
        _hasLoaded = true;
        _catalogUnavailable = false;
        _images.clear();
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _catalogUnavailable = true;
          _error = TidyState.remoteError(error, '商店加载失败，请重试。');
        });
      }
    } finally {
      await progress;
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  void _showTransactions() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .82,
        child: TidyTransactionSheet(state: widget.state),
      ),
    );
  }

  static String _insufficientMessage(TidyRemoteGood good, int balance) =>
      '星星余额不足，当前 $balance 星，兑换${good.displayName}需要 ${good.starPrice} 星。';

  /// 兑换前先用前端已获取的余额校验，余额不足时只做页面提示，不请求接口。
  bool _ensureAffordable(TidyRemoteGood good) {
    final state = widget.state;
    if (!state.hasRemoteProgress) {
      setState(() => _error = '星星余额尚未加载，请稍后重试。');
      return false;
    }
    if (state.stars < good.starPrice) {
      setState(() => _error = _insufficientMessage(good, state.stars));
      return false;
    }
    return true;
  }

  Future<void> _redeem(TidyRemoteGood good) async {
    if (!_ensureAffordable(good)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认兑换'),
        content: Text(
          '现有 ${widget.state.stars} 星，将花费 ${good.starPrice} 星兑换${good.displayName}。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: widget.state.stars >= good.starPrice
                ? () => Navigator.pop(context, true)
                : null,
            child: Text(
              widget.state.stars >= good.starPrice ? '确认兑换' : '星星余额不足',
            ),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    if (!_ensureAffordable(good)) return;
    setState(() {
      _redeeming = true;
      _error = null;
    });
    var refreshCatalog = false;
    try {
      await widget.state.redeemRemoteGood(good.sku);
    } catch (error) {
      refreshCatalog = error is TidyRemoteException && error.status == 404;
      if (mounted) {
        // 服务端仍可能返回余额不足（如 Code=2），统一提取消息在页面展示。
        setState(() {
          _error = TidyState.remoteError(error, '兑换失败，请重试。');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _redeeming = false);
        if (refreshCatalog) await _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final theme = Theme.of(context).textTheme;
      final goods =
          _goods
              .where((good) => !_collection || widget.state.ownsSku(good.sku))
              .toList()
            ..sort((a, b) {
              final sort = a.sortOrder.compareTo(b.sortOrder);
              return sort != 0 ? sort : a.sku.compareTo(b.sku);
            });
      bool matchesGood(String owned, TidyRemoteGood good) =>
          good.sku == owned ||
          (owned.startsWith('remote_') &&
              owned.substring('remote_'.length) == good.sku);
      final retired = _collection
          ? (widget.state.ownedSkus
                .where((sku) => !_goods.any((good) => matchesGood(sku, good)))
                .toList()
              ..sort())
          : const <String>[];
      return SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      TidyBackButton(
                        tooltip: '返回菜单',
                        onPressed: widget.onClose,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text('星星商店', style: theme.headlineSmall)),
                      IconButton(
                        tooltip: '星星记录',
                        onPressed: _showTransactions,
                        icon: const Icon(Icons.receipt_long_rounded),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xffffe29b),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xffd08a23)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: Text(
                            widget.state.hasRemoteProgress
                                ? '${widget.state.stars} 星'
                                : '余额 —',
                            key: const ValueKey('tidy-shop-balance'),
                            style: theme.titleLarge?.copyWith(
                              color: const Color(0xff633300),
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_loading ||
                      _refreshing ||
                      widget.state.loadingRemoteProgress)
                    const LinearProgressIndicator(),
                  if (_error != null ||
                      widget.state.remoteProgressError != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _error ?? widget.state.remoteProgressError!,
                          ),
                        ),
                        TextButton(
                          onPressed: _refresh,
                          child: const Text('重试'),
                        ),
                      ],
                    ),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('全部商品'),
                        selected: !_collection,
                        onSelected: (_) => setState(() => _collection = false),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('我的收藏'),
                        selected: _collection,
                        onSelected: (_) => setState(() => _collection = true),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: '刷新商店',
                        onPressed: _refreshing ? null : _refresh,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _catalogUnavailable && !_hasLoaded && !_collection
                        ? const Center(child: Text('无法加载商品，请重试。'))
                        : _goodsGrid(goods, retired),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _goodsGrid(List<TidyRemoteGood> goods, List<String> retired) {
    if (goods.isEmpty && retired.isEmpty) {
      return Center(child: Text(_collection ? '还没有已兑换的商品。' : '暂无商品。'));
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        const gap = 10.0;
        final columns = ((bounds.maxWidth + gap) / 190).floor().clamp(1, 5);
        final cardWidth = (bounds.maxWidth - gap * (columns - 1)) / columns;
        final children = <Widget>[
          for (final sku in retired)
            _retiredCard(sku, cardWidth, bounds.maxHeight),
          for (final good in goods)
            _goodCard(good, cardWidth, bounds.maxHeight),
        ];
        return ListView(
          children: [Wrap(spacing: gap, runSpacing: gap, children: children)],
        );
      },
    );
  }

  Widget _retiredCard(String sku, double width, double height) => SizedBox(
    width: width,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            SizedBox(
              height: (height * .3).clamp(80.0, 140.0),
              child: const Icon(Icons.inventory_2_outlined, size: 48),
            ),
            Text(
              _hasLoaded && !_catalogUnavailable
                  ? '已收藏 · 暂未上架'
                  : '已收藏 · 商品信息暂不可用',
            ),
            Text(sku, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    ),
  );

  Widget _goodCard(TidyRemoteGood good, double width, double height) {
    final owned = widget.state.ownsSku(good.sku);
    final future = _images.putIfAbsent(
      (good.sku, good.imageUrl, good.updatedAt),
      () => Future<Uint8List?>.sync(
        () => widget.state.remote!.image(good.imageUrl),
      ),
    );
    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              SizedBox(
                height: (height * .3).clamp(80.0, 140.0),
                child: FutureBuilder<Uint8List?>(
                  future: future,
                  builder: (context, snapshot) {
                    const placeholder = Center(
                      child: Icon(Icons.broken_image_outlined, size: 44),
                    );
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
                    return const Center(child: CircularProgressIndicator());
                  },
                ),
              ),
              Text(
                good.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text('${good.starPrice} 星'),
              FilledButton(
                onPressed: owned || _redeeming ? null : () => _redeem(good),
                child: Text(owned ? '已收藏' : '兑换'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
            constraints: const BoxConstraints(maxWidth: 1400),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      TidyBackButton(
                        tooltip: '返回菜单',
                        onPressed: widget.onClose,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text('星星商店', style: theme.headlineSmall)),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xffffe29b),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: const Color(0xffd08a23)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xff985300),
                                size: 26,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${state.stars} 星',
                                key: const ValueKey('tidy-shop-balance'),
                                style: theme.titleLarge?.copyWith(
                                  color: const Color(0xff633300),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
                          Expanded(child: _goodsGrid(goods)),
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

  Widget _goodsGrid(List<MapEntry<String, ShopGood>> goods) {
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
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final columns = ((constraints.maxWidth + gap) / (172 + gap))
            .floor()
            .clamp(1, 5)
            .toInt();
        final cardWidth =
            (constraints.maxWidth - (columns - 1) * gap) / columns;
        final artHeight = (constraints.maxHeight * 0.34)
            .clamp(80.0, 158.0)
            .toDouble();
        return ListView(
          key: ValueKey(_category),
          primary: false,
          children: [
            for (var start = 0; start < goods.length; start += columns)
              Padding(
                padding: const EdgeInsets.only(bottom: gap),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (
                        var index = start;
                        index < start + columns && index < goods.length;
                        index++
                      ) ...[
                        if (index > start) const SizedBox(width: gap),
                        SizedBox(
                          width: cardWidth,
                          child: _goodCard(
                            goods[index].key,
                            goods[index].value,
                            artHeight,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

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

  Widget _goodCard(String id, ShopGood good, double artHeight) {
    final state = widget.state;
    final owned = state.ownedGoods.contains(id);
    final canAfford = state.stars >= good.price;
    final confirming = _confirming == id && !owned;
    final room = good.room;
    final hint = TidyState.isPlaceableGood(id)
        ? (owned ? '可在我的空间自由摆放' : '兑换后可在我的空间自由摆放')
        : good.character != null
        ? (owned ? '可在选关页选择此伙伴' : '兑换后可在选关页选择此伙伴')
        : room != null && good.itemId != null
        ? (owned ? '「${room.label}」下一局必定出现' : '兑换后，「${room.label}」下一局必定出现')
        : null;
    return Card(
      key: ValueKey('tidy-shop-$id'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: artHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: ExcludeSemantics(child: _picture(id, good)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(good.name, style: Theme.of(context).textTheme.titleMedium),
            Text(hint == null ? '${good.price} 星' : '兑换价：${good.price} 星'),
            if (hint != null) Text(hint),
            const Spacer(),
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
    if (good.character case final character?) {
      return CompanionArt(character: character, outfit: const {});
    }
    if (good.wearable case (:final slot, art: _)) {
      return PersonalAvatarArt(outfit: {slot: id});
    }
    final itemArt = good.decorationArt ?? good.itemId;
    return FittedBox(
      child: itemArt != null
          ? ItemArt(id: itemArt)
          : id == 'cat_sticker'
          ? const CatArt()
          : const Icon(Icons.collections_bookmark_rounded),
    );
  }
}

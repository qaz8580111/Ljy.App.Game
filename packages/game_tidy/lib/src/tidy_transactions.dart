import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'rules.dart';
import 'shop_catalog.dart';
import 'tidy_state.dart';

class TidyTransactionSheet extends StatefulWidget {
  const TidyTransactionSheet({super.key, required this.state});

  final TidyState state;

  @override
  State<TidyTransactionSheet> createState() => _TidyTransactionSheetState();
}

class _TidyTransactionSheetState extends State<TidyTransactionSheet> {
  final List<TidyRemoteTransaction> _items = [];
  String? _cursor;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    final remote = widget.state.remote;
    if (remote == null || (!reset && _loadingMore)) return;
    if (!reset && _cursor == null) return;
    setState(() {
      if (reset) {
        _loading = true;
      } else {
        _loadingMore = true;
      }
      _error = null;
    });
    try {
      final page = await remote.starTransactions(
        limit: 20,
        cursor: reset ? null : _cursor,
      );
      if (!mounted) return;
      setState(() {
        if (reset) {
          _items
            ..clear()
            ..addAll(page.items);
        } else {
          _items.addAll(page.items);
        }
        _cursor = page.nextCursor;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = TidyState.remoteError(error, '星星记录加载失败，请重试。');
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  String _typeLabel(String type) => switch (type) {
    'opening_balance' => '初始余额',
    'round_reward' => '整理奖励',
    'redeem' => '兑换商品',
    'unlock_room' => '解锁场景',
    _ => '星星变动',
  };

  IconData _typeIcon(String type) => switch (type) {
    'opening_balance' => Icons.account_balance_wallet_rounded,
    'round_reward' => Icons.emoji_events_rounded,
    'redeem' => Icons.shopping_bag_rounded,
    'unlock_room' => Icons.meeting_room_rounded,
    _ => Icons.star_rounded,
  };

  String _referenceLabel(String? ref) {
    if (ref == null || ref.isEmpty) return '';
    if (shopGoods[ref] case final good?) return good.name;
    for (final room in Room.values) {
      if (room.name == ref) return room.label;
    }
    return ref;
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  static String _timeLabel(DateTime utc) {
    final local = utc.toLocal();
    return '${local.year}-${_twoDigits(local.month)}-${_twoDigits(local.day)} '
        '${_twoDigits(local.hour)}:${_twoDigits(local.minute)}';
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '星星记录',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: '刷新记录',
                    onPressed: _loading ? null : () => _load(reset: true),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(error)),
                    TextButton(
                      onPressed: () => _load(reset: true),
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _loading && _items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _items.isEmpty
                  ? const Center(child: Text('暂无星星记录。'))
                  : ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final ref = _referenceLabel(item.itemRef);
                        final positive = item.delta > 0;
                        return ListTile(
                          leading: Icon(_typeIcon(item.type)),
                          title: Text(
                            ref.isEmpty
                                ? _typeLabel(item.type)
                                : '${_typeLabel(item.type)} · $ref',
                          ),
                          subtitle: Text(_timeLabel(item.createdAt)),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                positive
                                    ? '+${item.delta} 星'
                                    : '${item.delta} 星',
                                style: TextStyle(
                                  color: positive
                                      ? const Color(0xff176044)
                                      : const Color(0xff8c342b),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '余额 ${item.balanceAfter} 星',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            if (_cursor != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.tonal(
                  onPressed: _loadingMore ? null : () => _load(reset: false),
                  child: Text(_loadingMore ? '加载中…' : '加载更多'),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

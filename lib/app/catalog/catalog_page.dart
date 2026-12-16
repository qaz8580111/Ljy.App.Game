import 'dart:async';

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

import 'catalog_view_model.dart';
import 'game_card.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, required this.model, required this.onPlay});

  final CatalogViewModel model;
  final void Function(String) onPlay;

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void didUpdateWidget(CatalogPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.model != widget.model) _loadHistory();
  }

  void _loadHistory() => unawaited(_bestEffort(widget.model.loadRecent()));

  void _play(String id) => widget.onPlay(id);

  Future<void> _bestEffort(Future<void> operation) async {
    try {
      await operation;
    } catch (_) {
      // Local history is optional; storage failures must not prevent play.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('catalog-page'),
      backgroundColor: catalogBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final band = width < 600
                ? 'compact'
                : (width < 900 ? 'medium' : 'wide');
            final gutter = switch (band) {
              'compact' => width < 360 ? 14.0 : 20.0,
              'medium' => 32.0,
              _ => 44.0,
            };
            return SizedBox.expand(
              key: ValueKey('catalog-layout-$band'),
              child: SingleChildScrollView(
                key: const PageStorageKey('catalog-scroll'),
                padding: EdgeInsets.fromLTRB(gutter, 24, gutter, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: ListenableBuilder(
                      listenable: widget.model,
                      builder: (context, child) => _buildContent(band),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(String band) {
    final games = widget.model.games;
    final recent = widget.model.recentGames;
    final compact = band == 'compact';
    final featured = games.isEmpty ? null : games.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _BrandHeader(),
        SizedBox(height: compact ? 26 : 36),
        if (featured == null)
          const _EmptyCatalog()
        else ...[
          const _SectionTitle('精选推荐', subtitle: '从一局好游戏开始'),
          const SizedBox(height: 12),
          GameCard(
            key: const ValueKey('catalog-featured'),
            game: featured,
            featured: true,
            playKey: ValueKey('catalog-featured-play-${featured.id}'),
            onPlay: () => _play(featured.id),
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 28),
            const _SectionTitle('最近玩过', subtitle: '快速回到熟悉的游戏'),
            const SizedBox(height: 12),
            _CardGrid(
              key: const ValueKey('catalog-recent'),
              maxColumns: compact ? 1 : (band == 'medium' ? 2 : 3),
              minTileWidth: 250,
              children: [
                for (final game in recent)
                  _RecentGame(
                    key: ValueKey('catalog-recent-play-${game.id}'),
                    game: game,
                    onPlay: () => _play(game.id),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 28),
          _SectionTitle('全部游戏', subtitle: '共 ${games.length} 款 · 无需联网'),
          const SizedBox(height: 12),
          _CardGrid(
            key: const ValueKey('catalog-all'),
            maxColumns: compact ? 1 : (band == 'medium' ? 2 : 3),
            minTileWidth: 260,
            children: [
              for (final game in games)
                GameCard(
                  key: ValueKey('catalog-card-${game.id}'),
                  game: game,
                  playKey: ValueKey('catalog-play-${game.id}'),
                  onPlay: () => _play(game.id),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: catalogAccent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const SizedBox.square(
                dimension: 50,
                child: Icon(
                  Icons.sports_esports_rounded,
                  size: 29,
                  color: catalogBackground,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '佳游',
                    style: TextStyle(
                      color: catalogInk,
                      fontSize: 31,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '离线游戏大厅',
                    style: TextStyle(
                      color: catalogMuted,
                      fontSize: 13,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: catalogSurface,
            borderRadius: BorderRadius.circular(100),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              '随时开玩',
              style: TextStyle(
                color: catalogAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              color: catalogInk,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(color: catalogMuted, fontSize: 13),
        ),
      ],
    );
  }
}

class _CardGrid extends StatelessWidget {
  const _CardGrid({
    super.key,
    required this.maxColumns,
    required this.minTileWidth,
    required this.children,
  });

  final int maxColumns;
  final double minTileWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const gap = 14.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = ((width + gap) / (minTileWidth + gap)).floor().clamp(
          1,
          maxColumns,
        );
        final tileWidth = (width - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    );
  }
}

class _RecentGame extends StatelessWidget {
  const _RecentGame({super.key, required this.game, required this.onPlay});

  final GameManifest game;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: catalogSurface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onPlay,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                GameIcon(game: game),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    game.title,
                    style: const TextStyle(
                      color: catalogInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(
                  Icons.play_circle_fill_rounded,
                  color: catalogAccent,
                  size: 27,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('catalog-empty'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 42),
      decoration: BoxDecoration(
        color: catalogSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: const Column(
        children: [
          Icon(Icons.sports_esports_outlined, size: 44, color: catalogAccent),
          SizedBox(height: 12),
          Text(
            '暂无游戏',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: catalogInk,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 6),
          Text(
            '新游戏上线后会在这里展示。',
            textAlign: TextAlign.center,
            style: TextStyle(color: catalogMuted),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:game_core/game_core.dart';

const catalogBackground = Color(0xFF11131D);
const catalogSurface = Color(0xFF1D2130);
const catalogInk = Color(0xFFF6F7FC);
const catalogMuted = Color(0xFFB9C2D7);
const catalogAccent = Color(0xFFB9F8D2);
const _border = Color(0xFF363D51);

class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.game,
    required this.onPlay,
    required this.playKey,
    this.featured = false,
  });

  final GameManifest game;
  final VoidCallback onPlay;
  final Key playKey;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(featured ? 26 : 22),
      side: const BorderSide(color: _border),
    );
    return Material(
      color: catalogSurface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide = featured && constraints.maxWidth >= 550;
              final info = _GameInfo(game: game, featured: featured);
              final art = _Artwork(game: game, featured: featured);
              if (sideBySide) {
                return Row(
                  children: [
                    Expanded(flex: 5, child: info),
                    Expanded(
                      flex: 6,
                      child: AspectRatio(aspectRatio: 1.65, child: art),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AspectRatio(aspectRatio: featured ? 2.15 : 2.35, child: art),
                  info,
                ],
              );
            },
          ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                label: '开玩：${game.title}',
                button: true,
                child: InkWell(key: playKey, onTap: onPlay),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GameInfo extends StatelessWidget {
  const _GameInfo({required this.game, required this.featured});

  final GameManifest game;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(featured ? 20 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              GameIcon(game: game),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      game.category,
                      style: const TextStyle(
                        color: catalogAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      game.title,
                      style: TextStyle(
                        color: catalogInk,
                        fontSize: featured ? 25 : 19,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            game.description,
            style: const TextStyle(
              color: catalogMuted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: const ShapeDecoration(
                color: catalogAccent,
                shape: StadiumBorder(),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.play_arrow_rounded,
                    color: catalogBackground,
                    size: 20,
                  ),
                  SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      '立即开玩',
                      style: TextStyle(
                        color: catalogBackground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class GameIcon extends StatelessWidget {
  const GameIcon({super.key, required this.game});

  final GameManifest game;

  @override
  Widget build(BuildContext context) {
    final asset = game.icon;
    final colors = _artColors(game.id);
    final fallback = ColoredBox(
      color: colors.first,
      child: const Icon(
        Icons.sports_esports_rounded,
        color: Colors.white,
        size: 24,
      ),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: SizedBox.square(
          dimension: 44,
          child: asset == null
              ? fallback
              : Image.asset(
                  asset.path,
                  package: asset.package,
                  fit: BoxFit.cover,
                  cacheWidth: (44 * MediaQuery.devicePixelRatioOf(context))
                      .ceil(),
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stackTrace) => fallback,
                ),
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.game, required this.featured});

  final GameManifest game;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final asset = game.cover;
    return LayoutBuilder(
      builder: (context, constraints) {
        final colors = _artColors(game.id);
        final width = constraints.maxWidth;
        final fallback = DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                right: -width * .09,
                top: -width * .28,
                child: _Orbit(size: width * .64),
              ),
              Positioned(
                left: -width * .09,
                bottom: -width * .22,
                child: _Orbit(size: width * .42),
              ),
              Center(
                child: Transform.rotate(
                  angle: -.16,
                  child: Icon(
                    featured
                        ? Icons.videogame_asset_rounded
                        : Icons.sports_esports_rounded,
                    size: constraints.maxHeight * .57,
                    color: const Color(0xFFE4F0FF),
                  ),
                ),
              ),
            ],
          ),
        );
        if (asset == null) return fallback;
        return Image.asset(
          asset.path,
          package: asset.package,
          fit: BoxFit.cover,
          cacheWidth: (width * MediaQuery.devicePixelRatioOf(context))
              .ceil()
              .clamp(1, 1600),
          excludeFromSemantics: true,
          errorBuilder: (context, error, stackTrace) => fallback,
        );
      },
    );
  }
}

class _Orbit extends StatelessWidget {
  const _Orbit({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0x55FFFFFF), width: 2),
        color: const Color(0x18FFFFFF),
      ),
    );
  }
}

List<Color> _artColors(String id) {
  const palettes = [
    [Color(0xFF403486), Color(0xFF7759CB)],
    [Color(0xFF125B64), Color(0xFF2D9D95)],
    [Color(0xFF793C53), Color(0xFFC46E60)],
  ];
  final index = id.codeUnits.fold(0, (sum, unit) => sum + unit);
  return palettes[index % palettes.length];
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_demo_counter/game_demo_counter.dart';
import 'package:ljy_app_game/app/app.dart';
import 'package:ljy_app_game/app/catalog/catalog_page.dart';
import 'package:ljy_app_game/app/games/game_registry.dart';
import 'package:ljy_app_game/app/games/game_session_coordinator.dart';
import 'package:ljy_app_game/app/catalog/catalog_view_model.dart';

void main() {
  testWidgets('连点只打开一局，退出后重新进入可读回计数', (tester) async {
    final registry = GameRegistry([const CounterModule()]);
    final store = _MemoryStore();
    var opened = 0;
    final catalog = CatalogViewModel(
      games: registry.manifests,
      readRecent: () async => [],
      writeRecent: (_) async {},
    );
    addTearDown(catalog.dispose);
    await tester.pumpWidget(
      GameLobbyApp(
        registry: registry,
        coordinator: GameSessionCoordinator(
          storeFor: (_) {
            opened++;
            return store;
          },
          log: (_) {},
        ),
        catalog: catalog,
      ),
    );
    await tester.pumpAndSettle();
    final play = find.byKey(const ValueKey('catalog-featured-play-counter'));
    await tester.tap(play);
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(opened, 1);
    await tester.tap(find.text('加一'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButtonIcon));
    await tester.pumpAndSettle();
    expect(play, findsOneWidget);
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(opened, 2);
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byType(BackButtonIcon));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('未知游戏直达路径显示错误并可返回大厅', (tester) async {
    final catalog = CatalogViewModel(
      games: const [],
      readRecent: () async => [],
      writeRecent: (_) async {},
    );
    addTearDown(catalog.dispose);
    await tester.pumpWidget(
      GameLobbyApp(
        registry: GameRegistry([]),
        coordinator: GameSessionCoordinator(
          storeFor: (_) => throw StateError('未知游戏不得创建存档'),
          log: (_) {},
        ),
        catalog: catalog,
        initialLocation: '/play/missing',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('找不到这个游戏。'), findsOneWidget);
    await tester.tap(find.text('返回大厅'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('catalog-page')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('大厅随窗口宽度切换，推荐可直接打开游戏', (tester) async {
    final model = CatalogViewModel(
      games: const [
        GameManifest(
          id: 'demo',
          title: '示例',
          description: '验证模块',
          category: '测试',
          order: 1,
        ),
      ],
      readRecent: () async => [],
      writeRecent: (_) async {},
    );
    final opened = <String>[];
    addTearDown(model.dispose);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      MaterialApp(
        home: CatalogPage(model: model, onPlay: opened.add),
      ),
    );
    expect(
      find.byKey(const ValueKey('catalog-layout-compact')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('catalog-featured-play-demo')));
    expect(opened, ['demo']);
    await tester.binding.setSurfaceSize(const Size(1100, 800));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('catalog-layout-wide')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

final class _MemoryStore implements GameStore {
  final _values = <String, String>{};

  @override
  Future<String?> read(String slot) async => _values[slot];

  @override
  Future<void> write(String slot, String json) async {
    _values[slot] = json;
  }
}

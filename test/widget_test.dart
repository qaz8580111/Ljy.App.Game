import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_tidy/game_tidy.dart';
import 'package:ljy_app_game/app/app.dart';
import 'package:ljy_app_game/app/catalog/catalog_page.dart';
import 'package:ljy_app_game/app/games/game_registry.dart';
import 'package:ljy_app_game/app/games/game_session_coordinator.dart';
import 'package:ljy_app_game/app/catalog/catalog_view_model.dart';

void main() {
  testWidgets('我会整理：拖拽判定、续玩、完成与随机新局', (tester) async {
    final store = _MemoryStore();
    const items = ['积木', '玩具车', '袜子', '上衣', '绘本', '故事书'];
    const bins = ['玩具箱', '玩具箱', '衣篮', '衣篮', '书架', '书架'];
    await store.write(
      'round',
      jsonEncode({
        'schemaVersion': 1,
        'room': 'bedroom',
        'slots': [...items, null, null, null],
        'placed': <String, int>{},
      }),
    );
    final registry = GameRegistry(const [TidyModule()]);
    final catalog = CatalogViewModel(
      games: registry.manifests,
      readRecent: () async => [],
      writeRecent: (_) async {},
    );
    addTearDown(catalog.dispose);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(390, 800));
    await tester.pumpWidget(
      GameLobbyApp(
        registry: registry,
        coordinator: GameSessionCoordinator(
          storeFor: (_) => store,
          log: (_) {},
        ),
        catalog: catalog,
      ),
    );
    await tester.pumpAndSettle();
    final play = find.byKey(const ValueKey('catalog-featured-play-tidy'));
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> drag(String item, String bin) async {
      final start = tester.getCenter(find.text(item));
      final end = tester.getCenter(find.text(bin));
      final gesture = await tester.startGesture(start);
      await gesture.moveTo(Offset.lerp(start, end, 0.35)!);
      await tester.pump();
      await gesture.moveTo(end);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await tap(play);
    await tap(find.text('继续整理'));
    await drag('积木', '衣篮');
    expect(find.text('积木不放这里，再试试看。'), findsOneWidget);
    expect(find.text('积木'), findsOneWidget);
    await drag('积木', '玩具箱');
    expect(find.text('积木'), findsNothing);
    expect(find.text('儿童房  ·  1/6'), findsOneWidget);
    await tap(find.byType(BackButtonIcon));
    await tap(play);
    expect(find.text('上次整理到：儿童房 1/6'), findsOneWidget);
    await tap(find.text('继续整理'));
    expect(find.text('积木'), findsNothing);
    for (var i = 1; i < items.length; i++) {
      await drag(items[i], bins[i]);
    }
    expect(find.text('整理完成！每件物品都回家了。'), findsOneWidget);
    await tap(find.text('再玩一局'));
    final saved =
        jsonDecode((await store.read('round'))!) as Map<String, dynamic>;
    expect(saved['room'], isNot('bedroom'));
    expect(saved['placed'], isEmpty);
    expect(
      (saved['slots'] as List).whereType<String>().length,
      inInclusiveRange(6, 8),
    );
    await tap(find.byType(BackButtonIcon));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('连点只打开一局，退出后重新进入可读回存档', (tester) async {
    final registry = GameRegistry([_StorageProbeModule()]);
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
    final play = find.byKey(
      const ValueKey('catalog-featured-play-storage-probe'),
    );
    await tester.tap(play);
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('未读到存档'), findsOneWidget);
    await tester.tap(find.byType(BackButtonIcon));
    await tester.pumpAndSettle();
    expect(play, findsOneWidget);
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(opened, 2);
    expect(find.text('已读到存档'), findsOneWidget);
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

final class _StorageProbeModule implements GameModule {
  @override
  GameManifest get manifest => const GameManifest(
    id: 'storage-probe',
    title: '存档测试替身',
    description: '用于验证会话退出后能读回存档',
    category: '测试',
    order: 1,
  );

  @override
  GameSession createSession(GameContext context) =>
      _StorageProbeSession(context.store);
}

final class _StorageProbeSession extends GameSession {
  _StorageProbeSession(this.store);

  final GameStore store;
  bool _hasSave = false;

  @override
  Future<void> load(GameCancellation cancellation) async {
    _hasSave = await store.read('probe') == '{"schemaVersion":1}';
  }

  @override
  Widget buildView(BuildContext context) => Text(_hasSave ? '已读到存档' : '未读到存档');

  @override
  void pause() {}

  @override
  void resume() {}

  @override
  Future<void> save() => store.write('probe', '{"schemaVersion":1}');

  @override
  Future<void> dispose() async {}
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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_tidy/game_tidy.dart';
import 'package:ljy_app_game/app/app.dart';
import 'package:ljy_app_game/app/catalog/catalog_page.dart';
import 'package:ljy_app_game/app/games/game_registry.dart';
import 'package:ljy_app_game/app/games/game_session_coordinator.dart';
import 'package:ljy_app_game/app/catalog/catalog_view_model.dart';

void main() {
  for (final isPhone in [true, false]) {
    testWidgets('游戏显示模式：${isPhone ? 'iPhone' : 'iPad'}', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final messenger = tester.binding.defaultBinaryMessenger;
      const device = MethodChannel('ljy.app.game/device');
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(device, (_) async => isPhone);
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(device, null);
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });
      final registry = GameRegistry(const [TidyModule()]);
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
            storeFor: (_) => _MemoryStore(),
            log: (_) {},
          ),
          catalog: catalog,
        ),
      );
      await tester.pumpAndSettle();
      calls.clear();
      await tester.tap(
        find.byKey(const ValueKey('catalog-featured-play-tidy')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButtonIcon));
      await tester.pumpAndSettle();
      final orientations = calls
          .where(
            (call) => call.method == 'SystemChrome.setPreferredOrientations',
          )
          .map((call) => call.arguments);
      final overlays = calls
          .where(
            (call) => call.method.startsWith('SystemChrome.setEnabledSystemUI'),
          )
          .toList();
      if (isPhone) {
        expect(orientations, [
          [
            'DeviceOrientation.landscapeLeft',
            'DeviceOrientation.landscapeRight',
          ],
          ['DeviceOrientation.portraitUp'],
        ]);
        expect(overlays, hasLength(2));
        expect(overlays.first.arguments, isEmpty);
        expect(overlays.last.arguments, isNotEmpty);
      } else {
        expect(orientations, isEmpty);
        expect(overlays, isEmpty);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('我会整理：自由拖拽、分类结算和退出重开', (tester) async {
    final semantics = tester.ensureSemantics();
    final store = _MemoryStore();
    await store.write('round', '旧存档保留但不使用');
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

    Finder item(String id) => find.byKey(ValueKey('tidy-item-$id'));
    Future<void> drag(String id, Offset point) async {
      final room = tester.getRect(find.byKey(const ValueKey('tidy-room')));
      final end =
          room.topLeft + Offset(room.width * point.dx, room.height * point.dy);
      final start = tester.getCenter(item(id));
      final gesture = await tester.startGesture(start);
      await gesture.moveTo(Offset.lerp(start, end, 0.35)!);
      await tester.pump();
      await gesture.moveTo(end);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await tap(play);
    final start = find.byKey(const ValueKey('tidy-start'));
    final lockedDifficulty = find.byKey(const ValueKey('tidy-select-advanced'));
    expect(tester.widget<InkWell>(lockedDifficulty).onTap, isNull);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));
    expect(find.byKey(const ValueKey('tidy-room')), findsNothing);
    await tap(start);
    final sprites = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> && key.value.startsWith('tidy-item-');
    });
    final total = sprites.evaluate().length;
    void expectAdvancedLayout() {
      final bounds = tester.getRect(find.byKey(const ValueKey('tidy-room')));
      final boxes = [
        for (final element in sprites.evaluate())
          tester.getRect(find.byWidget(element.widget)),
      ];
      expect(boxes.length, inInclusiveRange(9, 11));
      for (var i = 0; i < boxes.length; i++) {
        expect(boxes[i].intersect(bounds), boxes[i]);
        for (var j = i + 1; j < boxes.length; j++) {
          expect(boxes[i].overlaps(boxes[j]), isFalse);
        }
      }
    }

    final firstTask = tester.widget<Text>(find.textContaining('小任务：')).data!;
    expect(total, inInclusiveRange(6, 8));
    final toy = [
      'blocks',
      'car',
      'ball',
      'puzzle',
    ].firstWhere((id) => item(id).evaluate().isNotEmpty);
    await drag(toy, const Offset(0.50, 0.30));
    final misplaced = tester.getCenter(item(toy));
    expect(find.textContaining('整理得分'), findsNothing);
    await tap(find.text('整理好了'));
    expect(find.text('整理得分：0 分'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
    expect(find.byIcon(Icons.cancel), findsNWidgets(3));
    expect(find.textContaining('共 1 星'), findsOneWidget);
    await tap(find.text('继续调整'));
    expect((tester.getCenter(item(toy)) - misplaced).distance, lessThan(0.1));
    final toyCount = [
      'blocks',
      'car',
      'ball',
      'puzzle',
    ].where((id) => item(id).evaluate().isNotEmpty).length;
    await drag(toy, const Offset(0.82, 0.32));
    await tap(find.text('整理好了'));
    expect(find.text('整理得分：${(100 / total).round()} 分'), findsOneWidget);
    final toyResult = find.byKey(const ValueKey('tidy-result-玩具'));
    expect(
      find.descendant(of: toyResult, matching: find.bySemanticsLabel('放对 1 件')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: toyResult,
        matching: find.bySemanticsLabel('待调整 ${toyCount - 1} 件'),
      ),
      findsOneWidget,
    );
    final firstReward = firstTask.contains('玩具') && toyCount == 1 ? 2 : 1;
    await tap(find.text('继续调整'));
    await tap(find.text('整理好了'));
    expect(find.textContaining('共 $firstReward 星'), findsOneWidget);
    await tap(find.text('再玩一局'));
    expect(sprites, findsWidgets);
    final task = tester.widget<Text>(find.textContaining('小任务：')).data!;
    final targets = [
      (
        '书本',
        ['picturebook', 'storybook', 'comic', 'songbook'],
        const Offset(0.18, 0.15),
      ),
      ('衣物', ['socks', 'shirt', 'hat', 'shoes'], const Offset(0.49, 0.15)),
      ('玩具', ['blocks', 'car', 'ball', 'puzzle'], const Offset(0.82, 0.32)),
    ];
    final (_, ids, target) = targets.singleWhere(
      (entry) => task.contains(entry.$1),
    );
    for (final id in ids.where((id) => item(id).evaluate().isNotEmpty)) {
      await drag(id, target);
    }
    await tap(find.text('整理好了'));
    expect(find.text('小任务完成 · 共 ${firstReward + 2} 星'), findsOneWidget);
    await tap(find.text('解锁厨房（3 星）'));
    await tap(find.text('开始新局'));
    expect(find.textContaining('厨房 · ${firstReward - 1} 星'), findsOneWidget);
    await tap(find.text('整理好了'));
    expect(find.byKey(const ValueKey('tidy-result-餐具')), findsOneWidget);
    await tap(find.text('返回大厅'));
    await tap(play);
    expect(tester.widget<InkWell>(lockedDifficulty).onTap, isNull);
    await tap(start);
    expect(find.textContaining('儿童房 · $firstReward 星'), findsOneWidget);
    final placements = [
      for (final (_, ids, destination) in targets)
        for (final id in ids)
          if (item(id).evaluate().isNotEmpty) (id, destination),
    ];
    final requiredCorrect = (placements.length * 3 + 3) ~/ 4;
    for (final (id, destination) in placements.take(requiredCorrect - 1)) {
      await drag(id, destination);
    }
    await tap(find.text('整理好了'));
    expect(find.text('进阶档已解锁'), findsNothing);
    await tap(find.text('继续调整'));
    final (lastId, lastDestination) = placements[requiredCorrect - 1];
    await drag(lastId, lastDestination);
    await tap(find.text('整理好了'));
    expect(find.text('进阶档已解锁'), findsOneWidget);
    await tap(find.text('返回大厅'));
    await tap(play);
    await tap(lockedDifficulty);
    await tap(start);
    expectAdvancedLayout();
    await tap(find.text('整理好了'));
    await tap(find.text('再玩一局'));
    expectAdvancedLayout();
    await tap(find.byTooltip('选择房间和难度'));
    await tap(find.byKey(const ValueKey('tidy-select-standard')));
    await tap(start);
    expect(sprites.evaluate().length, inInclusiveRange(6, 8));
    expect(find.text('整理好了'), findsOneWidget);
    await tap(find.text('整理好了'));
    expect(find.text('整理得分：0 分'), findsOneWidget);
    await tap(find.text('返回大厅'));
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pumpAndSettle();
    await tap(play);
    await tap(find.byKey(const ValueKey('tidy-select-kitchen')));
    await tap(lockedDifficulty);
    await tap(start);
    expectAdvancedLayout();
    final dish = [
      'spoon',
      'bowl',
      'plate',
      'cup',
    ].firstWhere((id) => item(id).evaluate().isNotEmpty);
    final dishHitBox = tester.getRect(item(dish));
    expect(dishHitBox.width, greaterThanOrEqualTo(44));
    expect(dishHitBox.height, greaterThanOrEqualTo(43.99));
    final kitchenTotal = sprites.evaluate().length;
    await drag(dish, const Offset(0.18, 0.15));
    await tap(find.text('整理好了'));
    expect(find.text('整理得分：${(100 / kitchenTotal).round()} 分'), findsOneWidget);
    await tap(find.text('返回大厅'));
    expect(await store.read('round'), '旧存档保留但不使用');
    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
  });
  testWidgets('书房独立解锁、分类得分，并且只保存成长记录', (tester) async {
    final store = _MemoryStore();
    const oldProgress =
        '{"schemaVersion":1,"stars":4,"kitchenUnlocked":false,"advancedUnlocked":true}';
    await store.write('progress', oldProgress);
    final registry = GameRegistry(const [TidyModule()]);
    final catalog = CatalogViewModel(
      games: registry.manifests,
      readRecent: () async => [],
      writeRecent: (_) async {},
    );
    addTearDown(catalog.dispose);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(844, 390));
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
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final play = find.byKey(const ValueKey('catalog-featured-play-tidy'));
    final buyStudy = find.widgetWithText(TextButton, '解锁书房（5 星）');
    final finish = find.text('整理好了');
    final startGame = find.byKey(const ValueKey('tidy-start'));
    final study = find.byKey(const ValueKey('tidy-select-study'));
    await tap(play);
    expect(tester.widget<InkWell>(study).onTap, isNull);
    await tap(startGame);
    await tap(finish);
    final beforePurchase = await store.read('progress');
    await tap(buyStudy);
    expect(find.text('解锁书房？'), findsOneWidget);
    await tap(find.text('取消'));
    expect(await store.read('progress'), beforePurchase);
    expect(find.textContaining('共 5 星'), findsOneWidget);
    await tap(buyStudy);
    await tap(find.widgetWithText(FilledButton, '开始新局'));
    expect(find.textContaining('书房 · 0 星'), findsOneWidget);
    final canvas = tester.getSize(find.byKey(const ValueKey('tidy-room')));
    expect(canvas.width, 844);
    expect(canvas.height, greaterThan(280));

    final items = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> && key.value.startsWith('tidy-item-');
    });
    final total = items.evaluate().length;
    expect(total, inInclusiveRange(6, 8));
    final stationery = [
      for (final id in ['pencil', 'marker', 'brush', 'ruler'])
        find.byKey(ValueKey('tidy-item-$id')),
    ].firstWhere((finder) => finder.evaluate().isNotEmpty);
    final room = tester.getRect(find.byKey(const ValueKey('tidy-room')));
    final target = tester.getRect(stationery);
    expect(target.width, greaterThanOrEqualTo(44));
    expect(target.height, greaterThanOrEqualTo(43.99));
    // 从图案右侧的触控区抓起，拖入新扩大出来的上层格子。
    const grab = Offset(30, 0);
    final start = target.center + grab;
    final destination =
        room.topLeft + Offset(room.width * .18, room.height * .15) + grab;
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(Offset.lerp(start, destination, .35)!);
    await tester.pump();
    await gesture.moveTo(destination);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    await tap(finish);
    expect(find.text('整理得分：${(100 / total).round()} 分'), findsOneWidget);
    for (final label in ['文具', '图书', '文件']) {
      expect(find.byKey(ValueKey('tidy-result-$label')), findsOneWidget);
    }
    await tap(find.text('返回大厅'));
    final saved = await store.read('progress');
    expect(saved, contains('"studyUnlocked":true'));
    expect(saved, contains('"kitchenUnlocked":false'));
    expect(saved, contains('"advancedUnlocked":true'));
    expect(await store.read('round'), isNull);

    await tap(play);
    expect(tester.widget<InkWell>(study).onTap, isNotNull);
    await tap(study);
    await tap(find.byKey(const ValueKey('tidy-select-advanced')));
    await tap(startGame);
    expect(find.textContaining('书房 ·'), findsOneWidget);
    final hitBoxes = [
      for (final item in items.evaluate())
        tester.getRect(find.byWidget(item.widget)),
    ];
    expect(hitBoxes.length, inInclusiveRange(9, 11));
    final board = tester.getRect(find.byKey(const ValueKey('tidy-room')));
    for (var i = 0; i < hitBoxes.length; i++) {
      expect(hitBoxes[i].intersect(board), hitBoxes[i]);
      for (var j = i + 1; j < hitBoxes.length; j++) {
        expect(hitBoxes[i].overlaps(hitBoxes[j]), isFalse);
      }
    }
    expect(await store.read('progress'), saved);
    await tap(finish);
    expect(find.text('整理得分：0 分'), findsOneWidget);
    await tap(find.text('返回大厅'));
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

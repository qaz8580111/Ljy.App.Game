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
  for (final kitchen in [true, false]) {
    final activity = kitchen ? '小熊野餐' : '书签记忆';
    testWidgets('$activity：触发、互动、结算与重开', (tester) async {
      final store = _MemoryStore();
      const progress =
          '{"schemaVersion":1,"stars":0,"kitchenUnlocked":true,"studyUnlocked":true,"advancedUnlocked":false}';
      await store.write('progress', progress);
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

      Future<void> tapText(String text) => tap(find.text(text));
      await tap(find.byKey(const ValueKey('catalog-featured-play-tidy')));
      await tap(
        find.byKey(
          ValueKey(kitchen ? 'tidy-select-kitchen' : 'tidy-select-study'),
        ),
      );
      await tap(find.byKey(const ValueKey('tidy-start')));
      await tapText('知道了');
      final entry = find.widgetWithText(FilledButton, activity);
      expect(entry, findsNothing);
      final groups = kitchen
          ? [
              ['spoon', 'bowl', 'plate', 'cup'],
              ['apple', 'banana', 'orange', 'pear'],
              ['pan', 'pot', 'lid', 'kettle'],
            ]
          : [
              ['pencil', 'marker', 'brush', 'ruler'],
              ['workbook', 'atlas', 'magazine', 'notebook'],
              ['envelope', 'folder', 'document', 'clipboard'],
            ];
      final board = tester.getRect(find.byKey(const ValueKey('tidy-room')));
      const zones = [
        Offset(.175, 81 / 440),
        Offset(.49, 84.5 / 440),
        Offset(.825, .446),
      ];
      final placements = [
        for (var i = 0; i < groups.length; i++)
          for (final id in groups[i])
            if (find.byKey(ValueKey('tidy-item-$id')).evaluate().isNotEmpty)
              (id, zones[i]),
      ];
      var placed = 0;
      for (final (id, point) in placements.take(3)) {
        final start = tester.getCenter(find.byKey(ValueKey('tidy-item-$id')));
        final end =
            board.topLeft +
            Offset(board.width * point.dx, board.height * point.dy);
        final gesture = await tester.startGesture(start);
        await gesture.moveTo(Offset.lerp(start, end, .35)!);
        await tester.pump();
        await gesture.moveTo(end);
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        placed++;
        if (entry.evaluate().isNotEmpty) break;
      }
      expect(entry, findsOneWidget);
      await tap(entry);
      await tapText('返回整理');
      expect(entry, findsOneWidget);
      await tap(entry);
      if (kitchen) {
        await tapText('拿杯子');
        await tapText('香蕉');
        expect(find.text('喂？香蕉电话接通啦！'), findsOneWidget);
      } else {
        const patterns = ['星星书签', '爱心书签', '月亮书签'];
        final answer = patterns.singleWhere(
          (label) => find.text(label).evaluate().isNotEmpty,
        );
        await tapText('合上信封');
        await tapText(patterns.firstWhere((label) => label != answer));
        expect(find.text('再试一次，也可以再看一眼。'), findsOneWidget);
        await tapText('再看一眼');
        expect(find.text(answer), findsOneWidget);
        await tapText('合上信封');
        await tapText(answer);
        expect(find.text('找到了！就是这枚书签。'), findsOneWidget);
      }
      await tapText('返回整理');
      expect(entry, findsNothing);
      expect(await store.read('progress'), progress);
      await tap(find.byTooltip('整理好了'));
      final score = (100 * placed / placements.length).round();
      expect(find.text('$score 分'), findsOneWidget);
      await tapText('再来一局');
      await tapText('知道了');
      expect(entry, findsNothing);
    });
  }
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
      expect(find.byType(BackButtonIcon), findsNothing);
      await tester.tap(find.text('返回大厅'));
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
      await tester.ensureVisible(finder);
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

    final start = find.byKey(const ValueKey('tidy-start'));
    final room = find.byKey(const ValueKey('tidy-room'));
    final kitchen = find.byKey(const ValueKey('tidy-select-kitchen'));
    final advanced = find.byKey(const ValueKey('tidy-select-advanced'));
    final lobby = find.text('返回大厅');
    final settings = find.byTooltip('游戏设置');
    final finish = find.byTooltip('整理好了');
    final replay = find.text('再来一局');
    final menu = find.text('主菜单');
    final sprites = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> && key.value.startsWith('tidy-item-');
    });
    final targets = [
      (
        '书本',
        ['picturebook', 'storybook', 'comic', 'songbook'],
        const Offset(0.175, 81 / 440),
      ),
      (
        '衣物',
        ['socks', 'shirt', 'hat', 'shoes'],
        const Offset(0.49, 84.5 / 440),
      ),
      ('玩具', ['blocks', 'car', 'ball', 'puzzle'], const Offset(0.825, 0.446)),
    ];
    final taskText = find.textContaining('小任务：把');
    final dismissTask = find.text('知道了');
    Future<String> readTaskAndDismiss() async {
      expect(taskText, findsOneWidget);
      final category = taskText.evaluate().single.widget as Text;
      final label = category.data!
          .replaceFirst('小任务：把', '')
          .replaceFirst('都收好', '');
      await tap(dismissTask);
      expect(taskText, findsNothing);
      return label;
    }

    Future<String> openRound(Finder action) async {
      await tap(action);
      return readTaskAndDismiss();
    }

    void expectButtonStack(List<Finder> labels) {
      final resolved = labels
          .map(
            (label) => find.ancestor(
              of: label,
              matching: find.byWidgetPredicate(
                (widget) => widget is FilledButton,
              ),
              matchRoot: true,
            ),
          )
          .toList();
      for (var i = 1; i < resolved.length; i++) {
        final previous = tester.getRect(resolved[i - 1]);
        final current = tester.getRect(resolved[i]);
        expect(current.top, greaterThan(previous.bottom));
        expect(current.left, previous.left);
        expect(current.size, previous.size);
        expect(
          tester.widget<FilledButton>(resolved[i]).style,
          tester.widget<FilledButton>(resolved[i - 1]).style,
        );
      }
    }

    Iterable<String> present(List<String> ids) =>
        ids.where((id) => item(id).evaluate().isNotEmpty);
    Future<void> placeAtThreshold(int delta) async {
      final placements = [
        for (final (_, ids, destination) in targets)
          for (final id in present(ids)) (id, destination),
      ];
      final requiredCorrect = (placements.length * 3 + 3) ~/ 4;
      for (final (id, destination) in placements.take(
        requiredCorrect + delta,
      )) {
        await drag(id, destination);
      }
    }

    void expectAdvancedLayout() {
      final bounds = tester.getRect(room);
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

    await tap(play);
    expectButtonStack([start, lobby]);
    final title = find.text('我会整理');
    expect(tester.widget<Text>(title).style?.color, const Color(0xff30243c));
    expect(
      tester.getCenter(find.text('0 星')).dx,
      greaterThan(tester.getCenter(title).dx),
    );
    expect(tester.widget<InkWell>(advanced).onTap, isNull);
    expect(tester.widget<InkWell>(kitchen).onTap, isNull);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(3));
    expect(room, findsNothing);
    final initialTask = await openRound(start);
    expect(tester.getSize(room), const Size(390, 800));
    expect(
      tester.getCenter(settings).dx,
      greaterThan(tester.getCenter(room).dx),
    );
    expect(tester.getCenter(finish).dy, lessThan(80));
    expect(find.text('整理好了'), findsNothing);
    expect(find.text('标准 · 儿童房'), findsOneWidget);
    expect(lobby, findsNothing);
    expect(find.byType(BackButtonIcon), findsNothing);
    expect(sprites.evaluate().length, inInclusiveRange(6, 8));
    final toy = present(targets.last.$2).first;
    await drag(toy, const Offset(0.50, 0.30));
    final misplaced = tester.getCenter(item(toy));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(finish, findsOneWidget);
    expect(play, findsNothing);
    expect(find.text('退出游戏？'), findsNothing);
    await tap(settings);
    expect(find.text('游戏设置'), findsOneWidget);
    expectButtonStack([
      find.text('继续游戏'),
      find.text('任务提示'),
      find.text('重新开始'),
      menu,
    ]);
    await tap(find.text('继续游戏'));
    expect(tester.getCenter(item(toy)), misplaced);
    await tap(settings);
    await tap(find.text('任务提示'));
    expect(await readTaskAndDismiss(), initialTask);
    expect(tester.getCenter(item(toy)), misplaced);
    await tap(settings);
    await openRound(find.text('重新开始'));
    expect(find.text('标准 · 儿童房'), findsOneWidget);
    expect(await store.read('progress'), isNull);
    // A fresh round starts with every object on the floor.
    final board = tester.getRect(room);
    for (final element in sprites.evaluate()) {
      expect(
        tester.getCenter(find.byWidget(element.widget)).dy,
        greaterThan(board.top + board.height * .70),
      );
    }
    await tester.ensureVisible(finish);
    await tester.tap(finish);
    await tester.pump();
    final stamp = find.byKey(const ValueKey('tidy-score-stamp'));
    final stampOpacity = find.descendant(
      of: stamp,
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(stampOpacity).opacity, 0);
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(stampOpacity).opacity, 1);
    expect(tester.getCenter(stamp).dx, greaterThan(195));
    expectButtonStack([replay, menu]);
    expect(find.text('0 分'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
    expect(find.byIcon(Icons.cancel), findsNWidgets(3));
    expect(find.text('小任务待完成 · 共 1 星'), findsOneWidget);
    expect(room, findsNothing);
    expect(lobby, findsNothing);
    expect(settings, findsNothing);
    expect(find.text('继续调整'), findsNothing);
    expect(replay, findsOneWidget);
    expect(menu, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(replay, findsOneWidget);

    final task = await openRound(replay);
    final total = sprites.evaluate().length;
    final toys = present(targets.last.$2).toList();
    await drag(toys.first, targets.last.$3);
    await tap(finish);
    expect(find.text('${(100 / total).round()} 分'), findsOneWidget);
    final toyResult = find.byKey(const ValueKey('tidy-result-玩具'));
    expect(
      find.descendant(of: toyResult, matching: find.bySemanticsLabel('放对 1 件')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: toyResult,
        matching: find.bySemanticsLabel('待调整 ${toys.length - 1} 件'),
      ),
      findsOneWidget,
    );
    final starsAfterSingle = task == '玩具' && toys.length == 1 ? 3 : 2;
    expect(find.textContaining('共 $starsAfterSingle 星'), findsOneWidget);
    final nextTask = await openRound(replay);
    final (_, ids, target) = targets.singleWhere(
      (entry) => nextTask == entry.$1,
    );
    for (final id in present(ids)) {
      await drag(id, target);
    }
    expect(find.byTooltip('整理好了'), findsOneWidget);
    await tap(finish);
    expect(find.text('小任务完成 · 共 ${starsAfterSingle + 2} 星'), findsOneWidget);
    await tap(menu);
    final beforePurchase = await store.read('progress');
    expect(tester.widget<InkWell>(kitchen).onTap, isNotNull);
    await tap(kitchen);
    expect(find.text('解锁厨房？'), findsOneWidget);
    await tap(find.text('取消'));
    expect(await store.read('progress'), beforePurchase);
    await tap(kitchen);
    await tap(find.text('确认解锁'));
    expect(start, findsOneWidget);
    expect(room, findsNothing);
    expect(find.text('${starsAfterSingle - 1} 星'), findsOneWidget);
    await openRound(start);
    expect(find.text('标准 · 厨房'), findsOneWidget);
    await tap(finish);
    expect(find.byKey(const ValueKey('tidy-result-餐具')), findsOneWidget);
    await tap(menu);
    await tap(lobby);
    await tap(play);
    expect(tester.widget<InkWell>(advanced).onTap, isNull);
    expect(find.text('$starsAfterSingle 星'), findsOneWidget);
    await openRound(start);
    expect(find.text('标准 · 儿童房'), findsOneWidget);
    await placeAtThreshold(-1);
    await tap(finish);
    expect(find.text('进阶档已解锁'), findsNothing);
    await tap(menu);
    expect(tester.widget<InkWell>(advanced).onTap, isNull);
    await openRound(start);
    await placeAtThreshold(0);
    await tap(finish);
    expect(find.text('进阶档已解锁'), findsOneWidget);
    await tap(menu);
    await tap(lobby);
    await tap(play);
    await tap(advanced);
    await openRound(start);
    expectAdvancedLayout();
    await tap(finish);
    await openRound(replay);
    expectAdvancedLayout();
    final cat = find.byKey(const ValueKey('tidy-cat'));
    final catBall = item('cat-ball');
    final catHint = find.text('点小猫，或拖皮球给它');
    for (final giveBall in [false, true]) {
      expect(cat, findsNothing);
      final placements = [
        for (final (_, ids, destination) in targets)
          for (final id in present(ids)) (id, destination),
      ];
      var placed = 0;
      for (final (id, destination) in placements.take(3)) {
        await drag(id, destination);
        placed++;
        if (catHint.evaluate().isNotEmpty) break;
      }
      expect(catHint, findsOneWidget);
      if (giveBall) {
        await drag('cat-ball', const Offset(.70, .80));
        expect(catBall, findsOneWidget);
        await drag('cat-ball', const Offset(198 / 600, 247 / 440));
      } else {
        await tap(cat);
      }
      expect(catHint, findsNothing);
      expect(catBall, findsNothing);
      await tap(finish);
      final expectedScore = (100 * placed / placements.length).round();
      expect(find.text('$expectedScore 分'), findsOneWidget);
      await openRound(replay);
    }
    await tap(settings);
    await tap(menu);
    await tap(find.byKey(const ValueKey('tidy-select-standard')));
    await openRound(start);
    expect(sprites.evaluate().length, inInclusiveRange(6, 8));
    await tap(finish);
    expect(find.text('0 分'), findsOneWidget);
    await tap(menu);
    await tap(lobby);
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pumpAndSettle();
    await tap(play);
    await tap(kitchen);
    await tap(advanced);
    await openRound(start);
    expect(find.text('进阶 · 厨房'), findsOneWidget);
    expectAdvancedLayout();
    final dish = present(['spoon', 'bowl', 'plate', 'cup']).first;
    final dishHitBox = tester.getRect(item(dish));
    expect(dishHitBox.width, greaterThanOrEqualTo(44));
    expect(dishHitBox.height, greaterThanOrEqualTo(43.99));
    final kitchenTotal = sprites.evaluate().length;
    // 餐具放在上层格子正中央，旧判定会把它计为待调整。
    final dishSlot = const Offset(0.175, 81 / 440);
    await drag(dish, dishSlot);
    final fruit = present(['apple', 'banana', 'orange', 'pear']).first;
    await drag(fruit, dishSlot);
    await tap(finish);
    expect(find.text('${(100 / kitchenTotal).round()} 分'), findsOneWidget);
    await tap(menu);
    await tap(lobby);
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
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(
      left: 44,
      right: 44,
      bottom: 21,
    );
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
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
    final menu = find.text('主菜单');
    final lobby = find.text('返回大厅');
    final finish = find.byTooltip('整理好了');
    final startGame = find.byKey(const ValueKey('tidy-start'));
    final study = find.byKey(const ValueKey('tidy-select-study'));
    final background = find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox && widget.color == const Color(0xfffff4df),
    );
    const screen = Rect.fromLTWH(0, 0, 844, 390);
    double buttonBottom(Finder label) => tester
        .getRect(find.ancestor(of: label, matching: find.byType(FilledButton)))
        .bottom;

    await tap(play);
    expect(tester.getRect(background), screen);
    expect(buttonBottom(lobby), closeTo(screen.bottom - 21 - 8, .01));
    expect(tester.getRect(find.text('4 星')).right, lessThanOrEqualTo(800));
    expect(tester.widget<InkWell>(study).onTap, isNull);
    await tap(startGame);
    expect(find.text('任务提示'), findsOneWidget);
    await tap(find.text('知道了'));
    await tap(finish);
    expect(tester.getRect(background), screen);
    expect(
      tester.getRect(find.byKey(const ValueKey('tidy-score-stamp'))).right,
      lessThanOrEqualTo(800),
    );
    expect(buttonBottom(menu), closeTo(screen.bottom - 21 - 16, .01));
    expect(find.textContaining('共 5 星'), findsOneWidget);
    await tap(menu);
    final beforePurchase = await store.read('progress');
    expect(tester.widget<InkWell>(study).onTap, isNotNull);
    await tap(study);
    expect(find.text('解锁书房？'), findsOneWidget);
    await tap(find.text('取消'));
    expect(await store.read('progress'), beforePurchase);
    expect(find.text('5 星'), findsOneWidget);
    await tap(study);
    await tap(find.text('确认解锁'));
    expect(startGame, findsOneWidget);
    expect(find.byKey(const ValueKey('tidy-room')), findsNothing);
    expect(find.text('0 星'), findsOneWidget);
    await tap(startGame);
    expect(find.text('任务提示'), findsOneWidget);
    await tap(find.text('知道了'));
    expect(find.text('标准 · 书房'), findsOneWidget);
    final canvas = tester.getSize(find.byKey(const ValueKey('tidy-room')));
    expect(canvas, screen.size);
    expect(
      tester.getRect(find.byTooltip('游戏设置')).right,
      lessThanOrEqualTo(800),
    );
    expect(tester.getRect(finish).left, greaterThanOrEqualTo(44));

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
    expect(find.text('${(100 / total).round()} 分'), findsOneWidget);
    for (final label in ['文具', '图书', '文件']) {
      expect(find.byKey(ValueKey('tidy-result-$label')), findsOneWidget);
    }
    await tap(menu);
    await tap(lobby);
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
    expect(find.text('任务提示'), findsOneWidget);
    await tap(find.text('知道了'));
    expect(find.text('进阶 · 书房'), findsOneWidget);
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
    expect(find.text('0 分'), findsOneWidget);
    await tap(menu);
    await tap(lobby);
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
    expect(find.byType(BackButtonIcon), findsNothing);
    await tester.tap(find.text('结束测试会话'));
    await tester.pumpAndSettle();
    expect(play, findsOneWidget);
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(opened, 2);
    expect(find.text('已读到存档'), findsOneWidget);
    await tester.tap(find.text('结束测试会话'));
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
      _StorageProbeSession(context.store, context.requestExit);
}

final class _StorageProbeSession extends GameSession {
  _StorageProbeSession(this.store, this.onExit);

  final GameStore store;
  final VoidCallback onExit;
  bool _hasSave = false;

  @override
  Future<void> load(GameCancellation cancellation) async {
    _hasSave = await store.read('probe') == '{"schemaVersion":1}';
  }

  @override
  Widget buildView(BuildContext context) => Column(
    children: [
      Text(_hasSave ? '已读到存档' : '未读到存档'),
      TextButton(onPressed: onExit, child: const Text('结束测试会话')),
    ],
  );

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

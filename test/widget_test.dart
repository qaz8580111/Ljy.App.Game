import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_tidy/game_tidy.dart';
import 'package:game_tidy/src/rules.dart';
import 'package:game_tidy/src/tidy_page.dart';
import 'package:game_tidy/src/tidy_state.dart';
import 'package:ljy_app_game/app/app.dart';
import 'package:ljy_app_game/app/catalog/catalog_page.dart';
import 'package:ljy_app_game/app/games/game_registry.dart';
import 'package:ljy_app_game/app/games/game_session_coordinator.dart';
import 'package:ljy_app_game/app/catalog/catalog_view_model.dart';

class _TaskRandom implements Random {
  int next = 0;
  int? lastMax;

  @override
  int nextInt(int max) {
    lastMax = max;
    final result = next;
    next = 0;
    return result;
  }

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}

void main() {
  test('小猫任务候选覆盖本局所有物品，交付按原分类计分且只奖励一次', () {
    final initial = Round.generate(Random(31), unlockedItems: ['rainbow_ball']);
    final ids = initial.positions.keys.toList();
    final placedId = ids.last;
    expect(ids, contains('rainbow_ball'));
    expect(ids, isNot(contains('star_plate')));
    for (var index = 0; index < ids.length; index++) {
      final random = _TaskRandom();
      var saves = 0;
      final state = TidyState(
        round: Round.generate(Random(31), unlockedItems: ['rainbow_ball']),
        random: random,
        stars: 0,
        kitchenUnlocked: true,
        studyUnlocked: false,
        ownedGoods: {'bedroom_bonus', 'kitchen_bonus'},
        onProgressChanged: () => saves++,
      );
      state.setActive(true);
      final generation = state.dragGeneration;
      final round = state.round;
      final id = ids[index];
      final storage = round.itemDetails(id).storage;
      Offset home(String id) =>
          zones[round.itemDetails(id).storage]!.first.center;

      random.next = index;
      state.move(placedId, home(placedId), generation);
      expect(random.lastMax, ids.length);
      expect(state.roomTask, RoomTask.waiting);
      expect(ids.where(state.isCatTaskItem), [id]);
      expect(state.taskRequest, contains(round.itemDetails(id).name));
      expect(
        round.positions[id],
        id == placedId ? home(placedId) : initial.positions[id],
      );
      final wrong = ids.firstWhere((candidate) => candidate != id);
      const catSpot = Offset(365, 275);
      const itemSpot = Offset(415, 290);
      state.deliverRoomTask(wrong, generation, catSpot, itemSpot);
      state.deliverRoomTask(id, generation - 1, catSpot, itemSpot);
      expect(state.stars, 0);
      expect(saves, 0);
      state.deliverRoomTask(id, generation, catSpot, itemSpot);
      expect(state.catDeliverySpot, catSpot);
      expect(round.positions[id], itemSpot);
      expect(round.isCorrect(id), isFalse);
      final raw = round.countsFor(storage);
      expect(state.countsFor(storage), (
        correct: raw.correct + 1,
        incorrect: raw.incorrect - 1,
      ));
      state.deliverRoomTask(id, generation, catSpot, itemSpot);
      state.move(id, home(id), generation);
      expect(round.positions[id], itemSpot);
      expect(state.stars, 1);
      expect(saves, 1);

      for (final remaining in ids.where((candidate) => candidate != id)) {
        state.move(remaining, home(remaining), generation);
      }
      expect(state.score, 100);
      expect(state.roundStars, 3);
      state.finish();
      state.finish();
      expect(state.stars, 3);
      expect(saves, 2);
      state.newRound();
      expect(state.roomTask, RoomTask.hidden);
      expect(state.catDeliverySpot, isNull);
      expect(state.round.positions, contains('rainbow_ball'));
      expect(state.round.positions, isNot(contains('star_plate')));
      state.dispose();
    }
  });
  for (final (roomId, roomName, groups) in [
    (
      'bedroom',
      '儿童房',
      [
        ['picturebook', 'storybook', 'comic', 'songbook'],
        ['socks', 'shirt', 'hat', 'shoes'],
        ['blocks', 'car', 'ball', 'puzzle'],
      ],
    ),
    (
      'kitchen',
      '厨房',
      [
        ['spoon', 'bowl', 'plate', 'cup'],
        ['apple', 'banana', 'orange', 'pear'],
        ['pan', 'pot', 'lid', 'kettle'],
      ],
    ),
    (
      'study',
      '书房',
      [
        ['pencil', 'marker', 'brush', 'ruler'],
        ['workbook', 'atlas', 'magazine', 'notebook'],
        ['envelope', 'folder', 'document', 'clipboard'],
      ],
    ),
  ]) {
    testWidgets('$roomName：角色任务触发、交付即时存档、结算与重开', (tester) async {
      final store = _MemoryStore();
      const progress =
          '{"schemaVersion":1,"stars":0,"kitchenUnlocked":true,"studyUnlocked":true,"advancedUnlocked":false,"ownedGoods":["star_clip"],"outfits":{"cat":["star_clip"]}}';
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

      final character = find.byKey(const ValueKey('tidy-task-character'));
      final prop = find.byKey(const ValueKey('tidy-item-room-task-prop'));
      final waitingGlow = find.byKey(const ValueKey('tidy-task-glow'));
      Finder item(String id) => find.byKey(ValueKey('tidy-item-$id'));
      await tap(find.byKey(const ValueKey('catalog-featured-play-tidy')));
      await tap(find.byKey(const ValueKey('tidy-start')));
      await tap(find.byKey(ValueKey('tidy-select-$roomId')));
      expect(find.text('标准 · $roomName'), findsOneWidget);
      expect(find.text('知道了'), findsNothing);
      expect(character, findsNothing);
      expect(prop, findsNothing);
      final board = tester.getRect(find.byKey(const ValueKey('tidy-room')));
      const zones = [
        Offset(.175, 81 / 440),
        Offset(.49, 84.5 / 440),
        Offset(.825, .446),
      ];
      List<(String, Offset)> visiblePlacements() => [
        for (var i = 0; i < groups.length; i++)
          for (final id in groups[i])
            if (find.byKey(ValueKey('tidy-item-$id')).evaluate().isNotEmpty)
              (id, zones[i]),
      ];
      Future<void> drag(Finder item, Offset end) async {
        final start = tester.getCenter(item);
        final gesture = await tester.startGesture(start);
        await gesture.moveTo(Offset.lerp(start, end, .35)!);
        await tester.pump();
        await gesture.moveTo(end);
        await tester.pump();
        await gesture.up();
      }

      Future<int> triggerTask() async {
        var placed = 0;
        for (final (id, point) in visiblePlacements().take(3)) {
          await drag(
            find.byKey(ValueKey('tidy-item-$id')),
            board.topLeft +
                Offset(board.width * point.dx, board.height * point.dy),
          );
          await tester.pump();
          placed++;
          if (character.evaluate().isNotEmpty) break;
        }
        return placed;
      }

      Set<String> visibleIds() => {
        for (final id in groups.expand((group) => group))
          if (item(id).evaluate().isNotEmpty) id,
      };
      String requestedId() {
        final prompt = tester.widget<Text>(find.textContaining('小猫：')).data!;
        return visibleIds().singleWhere((id) {
          return prompt == '小猫：可以把${items[id]!.name}给我吗？';
        });
      }

      final placements = visiblePlacements();
      final placed = await triggerTask();
      expect(character, findsOneWidget);
      expect(
        find.descendant(
          of: character,
          matching: find.byKey(const ValueKey('tidy-worn-starClip')),
        ),
        findsOneWidget,
      );
      expect(prop, findsNothing);
      expect(await store.read('progress'), progress);
      final id = requestedId();
      final requested = item(id);
      expect(
        visibleIds(),
        unorderedEquals(placements.map((entry) => entry.$1)),
      );
      expect(
        find.descendant(of: requested, matching: waitingGlow),
        findsOneWidget,
      );
      final original = placements.singleWhere((entry) => entry.$1 == id);
      if (placements.take(placed).contains(original)) {
        final expected =
            board.topLeft +
            Offset(board.width * original.$2.dx, board.height * original.$2.dy);
        expect((tester.getCenter(requested) - expected).distance, lessThan(1));
      }
      final entrance = tester.getCenter(character);
      await tester.pump(const Duration(milliseconds: 900));
      final walking = tester.getCenter(character);
      expect(walking, isNot(entrance));
      await tap(find.byTooltip('游戏设置'));
      expect(tester.getCenter(character), walking);
      await tester.tap(find.text('继续游戏'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final other = placements
          .skip(placed)
          .firstWhere((entry) => entry.$1 != id);
      await drag(item(other.$1), tester.getCenter(character));
      await tester.pump();
      final miss = board.topLeft + Offset(board.width * .4, board.height * .56);
      await drag(requested, miss);
      await tester.pump();
      expect((tester.getCenter(requested) - miss).distance, lessThan(1));
      expect(
        find.descendant(of: requested, matching: waitingGlow),
        findsOneWidget,
      );
      expect(await store.read('progress'), progress);

      final start = tester.getCenter(requested);
      final target = tester.getCenter(character);
      final hand = await tester.startGesture(start);
      await hand.moveTo(start + const Offset(0, 36));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect((tester.getCenter(character) - target).distance, lessThan(.01));
      await hand.moveTo(target);
      await tester.pump();
      await hand.up();
      await tester.pump();
      expect(find.textContaining('任务完成'), findsOneWidget);
      expect(find.textContaining('+1 星'), findsOneWidget);
      expect(prop, findsNothing);
      expect(waitingGlow, findsNothing);
      expect(requested, findsOneWidget);
      expect((tester.getCenter(character) - target).distance, lessThan(.01));
      final delivered = tester.getCenter(requested);
      expect((delivered - target).distance, lessThan(100));
      expect(delivered.dx, greaterThan(target.dx));
      expect(jsonDecode((await store.read('progress'))!)['stars'], 1);
      await drag(requested, target);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      expect((tester.getCenter(character) - target).distance, lessThan(.01));
      expect((tester.getCenter(requested) - delivered).distance, lessThan(.01));
      expect(jsonDecode((await store.read('progress'))!)['stars'], 1);

      final perfect = roomId == 'bedroom';
      if (perfect) {
        for (final (otherId, point) in placements.skip(placed)) {
          if (otherId == id) continue;
          await drag(
            item(otherId),
            board.topLeft +
                Offset(board.width * point.dx, board.height * point.dy),
          );
          await tester.pumpAndSettle();
        }
      }
      await tap(find.byTooltip('整理好了'));
      final correct =
          placed + (placements.take(placed).contains(original) ? 0 : 1);
      final score = perfect ? 100 : (100 * correct / placements.length).round();
      final stars = perfect ? 3 : 1;
      expect(find.text('$score 分'), findsOneWidget);
      expect(find.text('本局获得 $stars 星 · 共 $stars 星'), findsOneWidget);
      expect(jsonDecode((await store.read('progress'))!)['stars'], stars);
      await tap(find.text('再来一局'));
      expect(find.text('标准 · $roomName'), findsOneWidget);
      expect(find.text('知道了'), findsNothing);
      expect(character, findsNothing);
      expect(prop, findsNothing);
      expect(waitingGlow, findsNothing);
      expect(find.textContaining('任务完成'), findsNothing);
      await triggerTask();
      expect(item(requestedId()), findsOneWidget);
      expect(waitingGlow, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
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
      await tester.tap(find.byTooltip('返回大厅'));
      await tester.pumpAndSettle();
      // pumpAndSettle 只等待帧，不会推进无动画的会话关闭超时。
      await tester.pump(const Duration(seconds: 2));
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
    final bedroom = find.byKey(const ValueKey('tidy-select-bedroom'));
    final kitchen = find.byKey(const ValueKey('tidy-select-kitchen'));
    final lobby = find.byTooltip('返回大厅');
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
    Future<void> openRound(Finder action) async {
      await tap(action);
      expect(room, findsOneWidget);
      expect(find.text('知道了'), findsNothing);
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
        expect(current.center.dx, closeTo(previous.center.dx, .01));
        expect(current.height, greaterThanOrEqualTo(previous.height));
      }
    }

    Iterable<String> present(List<String> ids) =>
        ids.where((id) => item(id).evaluate().isNotEmpty);
    void expectStandardLayout() {
      final bounds = tester.getRect(room);
      final boxes = [
        for (final element in sprites.evaluate())
          tester.getRect(find.byWidget(element.widget)),
      ];
      expect(boxes.length, inInclusiveRange(10, 12));
      for (var i = 0; i < boxes.length; i++) {
        expect(boxes[i].intersect(bounds), boxes[i]);
        for (var j = i + 1; j < boxes.length; j++) {
          expect(boxes[i].overlaps(boxes[j]), isFalse);
        }
      }
    }

    Future<void> openLevels() async {
      await tap(start);
      expect(find.text('选择场景'), findsOneWidget);
      expect(room, findsNothing);
    }

    await tap(play);
    expect(start, findsOneWidget);
    expect(lobby, findsOneWidget);
    expect(find.text('我会整理'), findsNothing);
    expect(find.text('0 星'), findsNothing);
    expect(find.byKey(const ValueKey('tidy-select-character')), findsNothing);
    expect(bedroom, findsNothing);
    await openLevels();
    expect(find.text('0 星'), findsNothing);
    expect(find.byKey(const ValueKey('tidy-shop-balance')), findsNothing);
    expect(find.byKey(const ValueKey('tidy-select-standard')), findsNothing);
    expect(find.byKey(const ValueKey('tidy-select-advanced')), findsNothing);
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(2));
    await tap(kitchen);
    expect(find.text('解锁厨房？'), findsOneWidget);
    expect(find.text('现有 0 星，将花费 10 星。'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '星星不足'))
          .onPressed,
      isNull,
    );
    expect(find.text('确认解锁'), findsNothing);
    expect(room, findsNothing);
    await tap(find.text('取消'));
    expect(find.text('解锁厨房？'), findsNothing);
    expect(await store.read('progress'), isNull);
    await openRound(bedroom);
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
    expect(sprites.evaluate().length, inInclusiveRange(10, 12));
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
    expect(find.text('任务提示'), findsNothing);
    expectButtonStack([find.text('继续游戏'), find.text('重新开始'), menu]);
    await tap(find.text('继续游戏'));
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
    expect(find.text('本局获得 0 星 · 共 0 星'), findsOneWidget);
    expect(await store.read('progress'), isNull);
    expect(room, findsNothing);
    expect(lobby, findsNothing);
    expect(settings, findsNothing);
    expect(find.text('继续调整'), findsNothing);
    expect(replay, findsOneWidget);
    expect(menu, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(replay, findsOneWidget);

    await openRound(replay);
    final total = sprites.evaluate().length;
    final toys = present(targets.last.$2).toList();
    const bookNames = {
      'picturebook': '绘本',
      'storybook': '故事书',
      'comic': '漫画',
      'songbook': '童谣书',
    };
    final misplacedBooks = present(bookNames.keys.toList()).toList();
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
    expect(find.text('本局获得 0 星 · 共 0 星'), findsOneWidget);
    expect(await store.read('progress'), isNull);
    final bookResult = find.byKey(const ValueKey('tidy-result-书本'));
    Finder inBookResult(String text) =>
        find.descendant(of: bookResult, matching: find.text(text));
    for (final name in bookNames.values) {
      expect(inBookResult(name), findsNothing);
    }
    await tap(inBookResult('查看待调整'));
    for (final MapEntry(:key, :value) in bookNames.entries) {
      expect(
        inBookResult(value),
        misplacedBooks.contains(key) ? findsOneWidget : findsNothing,
      );
    }
    await tap(inBookResult('查看待调整'));
    for (final name in bookNames.values) {
      expect(inBookResult(name), findsNothing);
    }
    await tap(menu);
    await tap(lobby);
    await tap(play);
    await openLevels();
    expect(find.text('0 星'), findsNothing);
    await openRound(bedroom);
    expectStandardLayout();
    await tap(finish);
    expect(find.text('本局获得 0 星 · 共 0 星'), findsOneWidget);
    await openRound(replay);
    expectStandardLayout();
    await tap(settings);
    await openRound(find.text('重新开始'));
    expectStandardLayout();
    await tap(finish);
    expect(find.text('0 分'), findsOneWidget);
    await openRound(replay);
    _placeForScore(tester, total: 12, correct: 7);
    await tap(finish);
    expect(find.text('58 分'), findsOneWidget);
    expect(find.text('本局获得 0 星 · 共 0 星'), findsOneWidget);
    expect(await store.read('progress'), isNull);
    await openRound(replay);
    _placeForScore(tester, total: 10, correct: 10);
    await tap(finish);
    expect(find.text('100 分'), findsOneWidget);
    expect(find.text('本局获得 2 星 · 共 2 星'), findsOneWidget);
    expect(jsonDecode((await store.read('progress'))!)['stars'], 2);
    await tap(menu);
    await tap(lobby);
    await tester.binding.setSurfaceSize(const Size(844, 390));
    await tester.pumpAndSettle();
    const beforePurchase = '{"schemaVersion":1,"stars":11}';
    await store.write('progress', beforePurchase);
    await tap(play);
    await openLevels();
    expect(find.text('11 星'), findsNothing);
    await tap(kitchen);
    expect(find.text('解锁厨房？'), findsOneWidget);
    expect(find.text('现有 11 星，将花费 10 星。'), findsOneWidget);
    expect(room, findsNothing);
    await tap(find.text('取消'));
    expect(await store.read('progress'), beforePurchase);
    await tap(kitchen);
    await openRound(find.text('确认解锁'));
    expect(jsonDecode((await store.read('progress'))!)['stars'], 1);
    expect(find.text('标准 · 厨房'), findsOneWidget);
    await tap(finish);
    expect(find.byKey(const ValueKey('tidy-result-餐具')), findsOneWidget);
    await tap(menu);
    await openLevels();
    await openRound(kitchen);
    expect(find.text('标准 · 厨房'), findsOneWidget);
    expectStandardLayout();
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
        '{"schemaVersion":1,"stars":9,"kitchenUnlocked":false,"advancedUnlocked":true}';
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
    final lobby = find.byTooltip('返回大厅');
    final finish = find.byTooltip('整理好了');
    final startGame = find.byKey(const ValueKey('tidy-start'));
    final bedroom = find.byKey(const ValueKey('tidy-select-bedroom'));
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
    expect(tester.getRect(lobby).right, lessThanOrEqualTo(800));
    await tap(startGame);
    expect(find.text('9 星'), findsNothing);
    await tap(study);
    expect(find.text('现有 9 星，将花费 10 星。'), findsOneWidget);
    expect(find.text('星星不足'), findsOneWidget);
    await tap(find.text('取消'));
    expect(await store.read('progress'), oldProgress);
    await tap(bedroom);
    expect(find.text('知道了'), findsNothing);
    _placeForScore(tester, total: 10, correct: 6);
    await tap(finish);
    expect(tester.getRect(background), screen);
    expect(
      tester.getRect(find.byKey(const ValueKey('tidy-score-stamp'))).right,
      lessThanOrEqualTo(800),
    );
    expect(buttonBottom(menu), lessThanOrEqualTo(screen.bottom - 21));
    expect(buttonBottom(menu), greaterThanOrEqualTo(screen.bottom - 21 - 20));
    expect(find.text('60 分'), findsOneWidget);
    expect(find.text('本局获得 1 星 · 共 10 星'), findsOneWidget);
    final beforePurchase = await store.read('progress');
    expect(jsonDecode(beforePurchase!)['stars'], 10);
    await tap(menu);
    await tap(startGame);
    await tap(study);
    expect(find.text('解锁书房？'), findsOneWidget);
    expect(find.text('现有 10 星，将花费 10 星。'), findsOneWidget);
    await tap(find.text('取消'));
    expect(await store.read('progress'), beforePurchase);
    expect(find.text('选择场景'), findsOneWidget);
    expect(find.text('10 星'), findsNothing);
    await tap(study);
    await tap(find.text('确认解锁'));
    expect(find.byKey(const ValueKey('tidy-room')), findsOneWidget);
    expect(jsonDecode((await store.read('progress'))!)['stars'], 0);
    expect(find.text('知道了'), findsNothing);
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
    expect(total, inInclusiveRange(10, 12));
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
    expect(jsonDecode(saved!), {
      'schemaVersion': 1,
      'stars': 0,
      'studyUnlocked': true,
      'kitchenUnlocked': false,
    });
    expect(await store.read('round'), isNull);

    await tap(play);
    await tap(startGame);
    await tap(study);
    expect(find.text('解锁书房？'), findsNothing);
    expect(find.text('知道了'), findsNothing);
    expect(find.text('标准 · 书房'), findsOneWidget);
    final hitBoxes = [
      for (final item in items.evaluate())
        tester.getRect(find.byWidget(item.widget)),
    ];
    expect(hitBoxes.length, inInclusiveRange(10, 12));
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
  testWidgets('星星商店：保留旧档余额，取消不扣星，兑换后持久化收藏', (tester) async {
    final store = _MemoryStore();
    const oldProgress =
        '{"schemaVersion":1,"stars":26,"kitchenUnlocked":false,"studyUnlocked":false,"advancedUnlocked":false}';
    await store.write('progress', oldProgress);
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
          storeFor: (_) => store,
          log: (_) {},
        ),
        catalog: catalog,
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder.hitTestable());
      await tester.pumpAndSettle();
    }

    final play = find.byKey(const ValueKey('catalog-featured-play-tidy'));
    final shop = find.byKey(const ValueKey('tidy-shop-open'));
    final back = find.byTooltip('返回菜单');
    final storage = find.byKey(const ValueKey('tidy-storage-room-open'));
    final startGame = find.byKey(const ValueKey('tidy-start'));
    Finder category(String name) =>
        find.byKey(ValueKey('tidy-shop-category-$name'));
    Finder good(String id) => find.byKey(ValueKey('tidy-shop-$id'));
    final catCard = good('cat_sticker');
    final bearCard = good('bear_companion');
    Finder catAction(String text) =>
        find.descendant(of: catCard, matching: find.text(text));
    Future<void> openBedroom() async {
      await tap(find.byKey(const ValueKey('tidy-start')));
      await tap(find.byKey(const ValueKey('tidy-select-bedroom')));
    }

    final balance = find.byKey(const ValueKey('tidy-shop-balance'));
    Future<void> expectBalance(int stars) async {
      expect(tester.widget<Text>(balance).data, '$stars 星');
      expect(jsonDecode((await store.read('progress'))!)['stars'], stars);
    }

    await tap(play);
    await tap(shop);
    await expectBalance(26);
    expect(catCard, findsOneWidget);
    expect(bearCard, findsOneWidget);
    await tap(category('collection'));
    expect(find.text('还没有收藏，兑换后会显示在这里。'), findsOneWidget);
    expect(catCard, findsNothing);
    for (final (name, included, excluded) in [
      ('companions', 'bear_companion', 'cat_sticker'),
      ('room-items', 'bedroom_bonus', 'cat_sticker'),
      ('decorations', 'storage_ball', 'cat_sticker'),
      ('wearables', 'star_clip', 'cat_sticker'),
      ('other', 'cat_sticker', 'bear_companion'),
    ]) {
      await tap(category(name));
      expect(good(included), findsOneWidget);
      expect(good(excluded), findsNothing);
    }
    await tap(category('all'));
    expect(catAction('小猫贴纸'), findsOneWidget);
    expect(bearCard, findsOneWidget);
    await tap(category('other'));
    expect(catAction('兑换后可在我的空间自由摆放'), findsOneWidget);
    await tap(catAction('兑换'));
    await tap(catAction('取消'));
    expect(catAction('确认兑换'), findsNothing);
    await expectBalance(26);
    expect(await store.read('progress'), oldProgress);

    await tap(catAction('兑换'));
    await tap(catAction('确认兑换'));
    await expectBalance(21);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '已拥有'))
          .onPressed,
      isNull,
    );
    final saved = jsonDecode((await store.read('progress'))!);
    expect(saved['ownedGoods'], ['cat_sticker']);

    await tap(back);
    expect(find.byKey(const ValueKey('tidy-start')), findsOneWidget);
    await tap(find.byTooltip('返回大厅'));
    await tap(play);
    await tap(shop);
    await expectBalance(21);
    await tap(category('collection'));
    expect(catAction('已拥有'), findsOneWidget);
    expect(bearCard, findsNothing);
    await tap(category('companions'));
    await tap(find.descendant(of: bearCard, matching: find.text('兑换')));
    await tap(find.descendant(of: bearCard, matching: find.text('确认兑换')));
    await expectBalance(11);
    await tap(back);
    final select = find.byKey(const ValueKey('tidy-select-character'));
    final roomCat = find.byKey(const ValueKey('tidy-companion-cat'));
    final roomBear = find.byKey(
      const ValueKey('tidy-companion-bear_companion'),
    );
    final roomPicker = find.byKey(const ValueKey('tidy-companion-picker'));
    await tap(storage);
    expect(
      find.byKey(const ValueKey('tidy-decoration-cat_sticker')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('tidy-decoration-bear_companion')),
      findsNothing,
    );
    expect(select, findsNothing);
    expect(find.byKey(const ValueKey('tidy-storage-room')), findsOneWidget);
    expect(find.text('去星星商店兑换物品，再拖到喜欢的位置吧。'), findsNothing);
    expect(roomCat, findsOneWidget);
    expect(roomBear, findsNothing);
    expect(roomPicker, findsOneWidget);
    await tap(roomPicker);
    expect(
      find.byKey(const ValueKey('tidy-companion-option-cat')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('tidy-companion-option-bear_companion')),
      findsOneWidget,
    );
    expect(find.text('小熊'), findsNothing);
    await tap(
      find.byKey(const ValueKey('tidy-companion-option-bear_companion')),
    );
    expect(
      jsonDecode((await store.read('progress'))!)['selectedCharacter'],
      'bear',
    );
    expect(roomCat, findsNothing);
    expect(roomBear, findsOneWidget);
    await tap(back);
    await tap(startGame);
    expect(select, findsNothing);
    expect(find.text('关卡伙伴'), findsNothing);
    expect(find.text('小熊'), findsNothing);
    await tap(back);
    await tap(find.byTooltip('返回大厅'));
    await tap(play);
    await tap(storage);
    expect(roomCat, findsNothing);
    expect(roomBear, findsOneWidget);
    await tap(back);
    await tap(shop);
    await tap(category('room-items'));
    final ballCard = good('bedroom_bonus');
    await tap(find.descendant(of: ballCard, matching: find.text('兑换')));
    await tap(find.descendant(of: ballCard, matching: find.text('确认兑换')));
    await expectBalance(6);
    await tap(back);
    await openBedroom();
    expect(
      find.byKey(const ValueKey('tidy-item-rainbow_ball')),
      findsOneWidget,
    );
    await tap(find.byTooltip('整理好了'));
    await tap(find.text('主菜单'));
    await tap(shop);
    await tap(category('decorations'));
    final decorCard = good('storage_ball');
    await tap(find.descendant(of: decorCard, matching: find.text('兑换')));
    await tap(find.descendant(of: decorCard, matching: find.text('确认兑换')));
    await expectBalance(0);
    await tap(category('companions'));
    final rabbitCard = good('rabbit_companion');
    final insufficient = find.descendant(
      of: rabbitCard,
      matching: find.widgetWithText(FilledButton, '余额不足'),
    );
    expect(tester.widget<FilledButton>(insufficient).onPressed, isNull);
    await expectBalance(0);
    await tap(back);
    await tap(find.byKey(const ValueKey('tidy-storage-room-open')));
    final decoration = find.byKey(
      const ValueKey('tidy-decoration-storage_ball'),
    );
    expect(decoration, findsOneWidget);
    final start = tester.getCenter(decoration);
    await tester.drag(decoration, const Offset(84, -35));
    await tester.pumpAndSettle();
    final moved = tester.getCenter(decoration);
    expect(moved.dx, closeTo(start.dx + 84, 3));
    expect(moved.dy, closeTo(start.dy - 35, 3));
    expect(
      jsonDecode((await store.read('progress'))!)['decorPositions'],
      isNotEmpty,
    );
    await tap(find.byTooltip('返回菜单'));
    await tap(find.byTooltip('返回大厅'));
    await tap(play);
    await tap(shop);
    await tap(back);
    await tap(find.byKey(const ValueKey('tidy-storage-room-open')));
    expect(
      tester
          .getCenter(find.byKey(const ValueKey('tidy-decoration-storage_ball')))
          .dx,
      closeTo(moved.dx, 3),
    );
    await tap(find.byTooltip('返回菜单'));
    await tap(find.byTooltip('返回大厅'));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('我的空间：已购插画默认分开摆放，拖拽后重进恢复', (tester) async {
    final store = _MemoryStore();
    await store.write(
      'progress',
      '{"schemaVersion":1,"stars":8,"ownedGoods":["bear_companion","cat_sticker","blue_scarf","storage_ball","storage_plate","storage_book"],"avatarOutfit":["blue_scarf"]}',
    );
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(844, 390));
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
          storeFor: (_) => store,
          log: (_) {},
        ),
        catalog: catalog,
      ),
    );
    await tester.pumpAndSettle();

    Finder byKey(String key) => find.byKey(ValueKey(key));
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final play = byKey('catalog-featured-play-tidy');
    final storage = byKey('tidy-storage-room-open');
    final back = find.byTooltip('返回菜单');
    Finder decor(String id) => byKey('tidy-decoration-$id');
    const ids = [
      'cat_sticker',
      'star_clip',
      'blue_scarf',
      'storage_ball',
      'storage_plate',
      'storage_book',
    ];

    void expectNoWardrobe() {
      expect(byKey('tidy-wardrobe-star_clip'), findsNothing);
      expect(byKey('tidy-wardrobe-blue_scarf'), findsNothing);
      expect(byKey('tidy-worn-starClip'), findsNothing);
      expect(byKey('tidy-worn-blueScarf'), findsNothing);
    }

    await tap(play);
    await tap(storage);
    expect(decor('star_clip'), findsNothing);
    expect(decor('blue_scarf'), findsOneWidget);
    expectNoWardrobe();
    await tap(back);
    await tap(find.byKey(const ValueKey('tidy-shop-open')));
    await tap(byKey('tidy-shop-category-wearables'));
    final card = byKey('tidy-shop-star_clip');
    Finder action(String text) =>
        find.descendant(of: card, matching: find.text(text));
    expect(action('兑换后可在我的空间自由摆放'), findsOneWidget);
    await tap(action('兑换'));
    await tap(action('确认兑换'));
    expect(action('可在我的空间自由摆放'), findsOneWidget);
    expect(tester.widget<Text>(byKey('tidy-shop-balance')).data, '0 星');

    await tap(back);
    await tap(storage);
    expectNoWardrobe();
    final bounds = <Rect>[];
    for (final id in ids) {
      final item = decor(id);
      expect(item, findsOneWidget);
      final rect = tester.getRect(item);
      expect(bounds.any(rect.overlaps), isFalse, reason: id);
      bounds.add(rect);
    }

    final moved = <String, Offset>{};
    for (final id in ids.take(3)) {
      final item = decor(id);
      final start = tester.getCenter(item);
      await tester.drag(item, const Offset(-28, -42));
      await tester.pumpAndSettle();
      final end = tester.getCenter(item);
      expect(end.dx, closeTo(start.dx - 28, 3));
      expect(end.dy, closeTo(start.dy - 42, 3));
      moved[id] = end;
    }
    final saved = jsonDecode((await store.read('progress'))!);
    expect(saved['ownedGoods'], containsAll(ids));
    expect(saved['stars'], 0);
    expect(saved['avatarOutfit'], ['blue_scarf']);
    for (final id in ids) {
      expect(saved['decorPositions'][id], hasLength(2));
      expect(saved['decorPositions'][id], everyElement(inInclusiveRange(0, 1)));
    }

    await tap(back);
    await tap(find.byTooltip('返回大厅'));
    await tap(play);
    await tap(storage);
    expectNoWardrobe();
    for (final entry in moved.entries) {
      expect(tester.getCenter(decor(entry.key)), entry.value);
    }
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

void _placeForScore(
  WidgetTester tester, {
  required int total,
  required int correct,
}) {
  // 固定物品数量以精确命中分数，不触发随机的房间任务。
  final round = tester.widget<TidyPage>(find.byType(TidyPage)).state.round;
  final positions = round.positions;
  final ids = items.keys
      .where((id) => round.room.categories.contains(items[id]!.storage))
      .take(total)
      .toList();
  positions
    ..clear()
    ..addEntries([
      for (var i = 0; i < ids.length; i++)
        MapEntry(
          ids[i],
          i < correct
              ? zones[round.itemDetails(ids[i]).storage]!.first.center
              : const Offset(.5, .9),
        ),
    ]);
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

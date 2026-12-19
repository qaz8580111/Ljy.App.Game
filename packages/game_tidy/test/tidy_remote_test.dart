import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_core/game_core.dart';
import 'package:game_tidy/src/rules.dart';
import 'package:game_tidy/src/shop_catalog.dart';
import 'package:game_tidy/src/store_room.dart';
import 'package:game_tidy/src/tidy_page.dart';
import 'package:game_tidy/src/tidy_shop.dart';
import 'package:game_tidy/src/tidy_state.dart';
import 'package:game_tidy/src/tidy_transactions.dart';

const _initial = TidyRemoteProgress(
  starBalance: 10,
  ownedSkus: {'storage_ball'},
  unlockedRoomIds: {'bedroom'},
);
const _updated = TidyRemoteProgress(
  starBalance: 3,
  ownedSkus: {'new'},
  unlockedRoomIds: {'kitchen'},
);

class _Remote implements TidyRemote {
  Future<TidyRemoteProgress>? pending;
  TidyRemoteProgress progressValue = _initial;
  bool failShop = false;
  int shopCalls = 0;
  List<TidyRemoteGood> goods = const [
    TidyRemoteGood(
      sku: 'buyable',
      displayName: '测试商品',
      imageUrl: 'test-image',
      starPrice: 5,
      sortOrder: 1,
      updatedAt: '',
    ),
  ];
  final calls = <String>[];
  int settleCalls = 0;
  String? settledRoomId, settledCharacterId;
  List<TidyRemoteItem>? settledItems;
  TidyRemoteTask? settledTask;
  List<TidyRemoteAction>? settledActions;
  TidyRemoteSettlement settleSettlement = _settlement;
  TidyRemoteProgress settleProgress = _initial;
  TidyRemoteException? settleError;
  TidyRemoteProgress? progressOnSettleError;
  TidyRemoteException redeemError = const TidyRemoteException(
    status: 409,
    message: '星星不足',
  );
  List<TidyRemoteRoom> roomList = const [
    TidyRemoteRoom(
      roomId: 'bedroom',
      displayName: '儿童房',
      unlockStarPrice: 0,
      unlocked: true,
    ),
    TidyRemoteRoom(
      roomId: 'kitchen',
      displayName: '厨房',
      unlockStarPrice: 10,
      unlocked: false,
    ),
    TidyRemoteRoom(
      roomId: 'study',
      displayName: '书房',
      unlockStarPrice: 10,
      unlocked: false,
    ),
  ];
  TidyRemoteTransactionPage transactionPage = const TidyRemoteTransactionPage(
    items: [],
    nextCursor: null,
  );

  @override
  Future<TidyRemoteProgress> progress() async => pending ?? progressValue;

  @override
  Future<TidyRemoteProgress> unlockRoom(String roomId) async {
    calls.add(roomId);
    return _updated;
  }

  @override
  Future<TidyRemoteProgress> redeem(String sku) async {
    calls.add(sku);
    throw redeemError;
  }

  @override
  Future<List<TidyRemoteGood>> shop() async {
    shopCalls++;
    if (failShop) throw StateError('offline');
    return goods;
  }

  @override
  Future<Uint8List?> image(String imageUrl) async {
    calls.add(imageUrl);
    return null;
  }

  @override
  Future<List<TidyRemoteRoom>> rooms() async => roomList;

  @override
  Future<TidyRemoteSettleResult> settle({
    required String roomId,
    String? characterId,
    required List<TidyRemoteItem> items,
    required TidyRemoteTask task,
    required List<TidyRemoteAction> actions,
  }) async {
    settleCalls++;
    settledRoomId = roomId;
    settledCharacterId = characterId;
    settledItems = List.unmodifiable(items);
    settledTask = task;
    settledActions = List.unmodifiable(actions);
    if (settleError case final error?) {
      if (progressOnSettleError case final progress?) {
        progressValue = progress;
      }
      throw error;
    }
    return TidyRemoteSettleResult(
      settlement: settleSettlement,
      progress: settleProgress,
    );
  }

  @override
  Future<TidyRemoteTransactionPage> starTransactions({
    int limit = 20,
    String? cursor,
  }) async => transactionPage;
}

final _settlement = TidyRemoteSettlement(
  correctCount: 10,
  itemCount: 10,
  score: 100,
  taskCompleted: true,
  scoreStars: 2,
  taskStars: 1,
  earnedStars: 3,
  settledAt: DateTime.utc(2026, 12, 19, 8, 1),
);

TidyState _state(_Remote remote) {
  final random = Random(1);
  return TidyState(
    round: Round.generate(random),
    random: random,
    stars: 0,
    kitchenUnlocked: false,
    studyUnlocked: false,
    onProgressChanged: () => fail('应当隔离本地档'),
    remote: remote,
  );
}

void main() {
  test('串行处理进度与房间授权，按完整快照替换权益', () async {
    final reading = Completer<TidyRemoteProgress>();
    final remote = _Remote()..pending = reading.future;
    final state = _state(remote);
    addTearDown(state.dispose);
    final read = state.refreshRemoteProgress();
    final room = state.requestRemoteRoom(Room.kitchen);
    expect(remote.calls, isEmpty);
    reading.complete(_initial);
    await read;
    expect(await room, isTrue);
    expect(remote.calls, ['kitchen']);
    expect(state.ownedSkus, {'new'});
    expect(state.isRoomUnlocked(Room.bedroom), isFalse);
    expect(state.stars, 3);
    expect(state.ownedGoods, isEmpty);
    expect(state.decorPositions.keys, ['new']);
  });

  test('刷新我的空间时请求已拥有物品与目录，全部物品放入房间且可拖动', () async {
    final remote = _Remote()
      ..progressValue = const TidyRemoteProgress(
        starBalance: 4,
        ownedSkus: {'cat', 'storage_ball', 'remote_retired'},
        unlockedRoomIds: {'bedroom'},
      )
      ..goods = const [
        TidyRemoteGood(
          sku: 'cat',
          displayName: '小猫',
          imageUrl: 'https://cdn.invalid/cat.png',
          starPrice: 0,
          sortOrder: 1,
          updatedAt: '',
        ),
        TidyRemoteGood(
          sku: 'storage_ball',
          displayName: '彩虹球装饰',
          imageUrl: 'https://cdn.invalid/storage_ball.png',
          starPrice: 6,
          sortOrder: 2,
          updatedAt: '',
        ),
      ];
    final state = _state(remote);
    addTearDown(state.dispose);
    final refresh = state.refreshRemoteRoom();
    expect(state.loadingMyRoom, isTrue);
    await refresh;
    expect(remote.shopCalls, 1);
    expect(state.loadingMyRoom, isFalse);
    expect(state.myRoomError, isNull);
    expect(state.remoteGoodFor('cat')?.displayName, '小猫');
    expect(state.remoteGoodFor('remote_retired'), isNull);
    expect(state.decorPositions.keys.toSet(), {
      'storage_ball',
      'remote_retired',
    });
    expect(state.roomCompanions.map((c) => c.id), ['cat']);
    expect(state.roomCompanions.single.label, '小猫');
    expect(state.roomCompanions.single.character, TaskCharacter.cat);
    final positions = state.decorPositions.values.toList();
    for (var i = 0; i < positions.length; i++) {
      for (var j = i + 1; j < positions.length; j++) {
        expect(positions[i], isNot(positions[j]));
      }
    }
    state.moveDecoration('cat', const Offset(.4, .5));
    expect(state.decorPositions.containsKey('cat'), isFalse);
    state.moveDecoration('storage_ball', const Offset(.4, .5));
    expect(state.decorPositions['storage_ball'], const Offset(.4, .5));
  });

  test('我的空间伙伴识别：已拥有伙伴进入伙伴层且不再作为装饰', () async {
    final remote = _Remote()
      ..progressValue = const TidyRemoteProgress(
        starBalance: 0,
        ownedSkus: {
          'cat',
          'bear_companion',
          'storage_ball',
          'companion_penguin',
        },
        unlockedRoomIds: {'bedroom'},
      )
      ..goods = const [
        TidyRemoteGood(
          sku: 'cat',
          displayName: '小猫',
          imageUrl: 'https://cdn.invalid/cat.png',
          starPrice: 0,
          sortOrder: 1,
          updatedAt: '',
        ),
        TidyRemoteGood(
          sku: 'companion_penguin',
          displayName: '企鹅伙伴',
          imageUrl: 'https://cdn.invalid/penguin.png',
          starPrice: 10,
          sortOrder: 2,
          updatedAt: '',
        ),
      ];
    final state = _state(remote);
    addTearDown(state.dispose);
    await state.refreshRemoteRoom();
    expect(TidyState.isCompanionSku('cat'), isTrue);
    expect(TidyState.isCompanionSku('remote_cat'), isTrue);
    expect(TidyState.isCompanionSku('bear_companion'), isTrue);
    expect(TidyState.isCompanionSku('remote_rabbit_companion'), isTrue);
    expect(TidyState.isCompanionSku('companion_penguin'), isTrue);
    expect(TidyState.isCompanionSku('cat_sticker'), isFalse);
    expect(TidyState.isCompanionSku('storage_ball'), isFalse);
    expect(state.roomCompanions.map((c) => c.id), ['cat', 'bear_companion']);
    expect(state.roomCompanions.map((c) => c.label), ['小猫', '小熊']);
    expect(state.roomCompanions.every((c) => c.character != null), isTrue);
    expect(state.selectedRoomCompanion.id, 'cat');
    state.selectCharacter(TaskCharacter.bear);
    expect(state.selectedRoomCompanion.id, 'bear_companion');
    expect(state.selectedRoomCompanion.character, TaskCharacter.bear);
    expect(state.decorPositions.keys, ['storage_ball']);
  });

  testWidgets('进入我的空间自动请求已拥有物品并放入场景', (tester) async {
    final remote = _Remote()
      ..progressValue = const TidyRemoteProgress(
        starBalance: 4,
        ownedSkus: {'cat', 'storage_ball'},
        unlockedRoomIds: {'bedroom'},
      )
      ..goods = const [
        TidyRemoteGood(
          sku: 'cat',
          displayName: '小猫',
          imageUrl: 'https://cdn.invalid/cat.png',
          starPrice: 0,
          sortOrder: 1,
          updatedAt: '',
        ),
        TidyRemoteGood(
          sku: 'storage_ball',
          displayName: '彩虹球装饰',
          imageUrl: 'https://cdn.invalid/storage_ball.png',
          starPrice: 6,
          sortOrder: 2,
          updatedAt: '',
        ),
      ];
    final state = _state(remote);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: state,
            builder: (context, _) => StoreRoom(state: state, onClose: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(remote.shopCalls, 1);
    expect(find.byKey(const ValueKey('tidy-companion-cat')), findsOneWidget);
    expect(find.byKey(const ValueKey('tidy-decoration-cat')), findsNothing);
    expect(
      find.byKey(const ValueKey('tidy-decoration-storage_ball')),
      findsOneWidget,
    );
    expect(find.text('去星星商店兑换物品，再拖到喜欢的位置吧。'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('我的空间：伙伴自由漫游并可点击停顿冒气泡', (tester) async {
    final state = TidyState(
      round: Round.generate(Random(1)),
      random: Random(1),
      stars: 0,
      kitchenUnlocked: false,
      studyUnlocked: false,
      onProgressChanged: () {},
      ownedGoods: const {'bear_companion'},
    );
    addTearDown(state.dispose);
    state.setActive(true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 600,
            height: 440,
            child: StoreRoom(state: state, onClose: () {}),
          ),
        ),
      ),
    );
    await tester.pump();
    final cat = find.byKey(const ValueKey('tidy-companion-cat'));
    final bear = find.byKey(const ValueKey('tidy-companion-bear_companion'));
    final picker = find.byKey(const ValueKey('tidy-companion-picker'));
    expect(cat, findsOneWidget);
    expect(bear, findsNothing);
    expect(picker, findsOneWidget);
    expect(find.byKey(const ValueKey('tidy-decoration-cat')), findsNothing);
    expect(
      find.byKey(const ValueKey('tidy-decoration-bear_companion')),
      findsNothing,
    );

    await tester.tap(picker);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('tidy-companion-option-cat')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('tidy-companion-option-bear_companion')),
      findsOneWidget,
    );
    expect(find.text('小猫'), findsNothing);
    expect(find.text('小熊'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('tidy-companion-option-bear_companion')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.character, TaskCharacter.bear);
    expect(find.byKey(const ValueKey('tidy-companion-cat')), findsNothing);
    expect(bear, findsOneWidget);

    await tester.tap(bear);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('tidy-companion-bubble-bear_companion')),
      findsOneWidget,
    );
    expect(find.text('一起玩吧！'), findsOneWidget);
    final frozen = tester.getCenter(bear);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getCenter(bear), frozen);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    expect(
      find.byKey(const ValueKey('tidy-companion-bubble-bear_companion')),
      findsNothing,
    );

    final bearCenters = <Offset>{tester.getCenter(bear)};
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      bearCenters.add(tester.getCenter(bear));
    }
    expect(bearCenters.length, greaterThan(1));
    expect(find.byKey(const ValueKey('tidy-companion-cat')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('我的空间：减弱动态效果时伙伴保持静止但可点击互动', (tester) async {
    final state = TidyState(
      round: Round.generate(Random(1)),
      random: Random(1),
      stars: 0,
      kitchenUnlocked: false,
      studyUnlocked: false,
      onProgressChanged: () {},
    );
    addTearDown(state.dispose);
    state.setActive(true);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: SizedBox(
              width: 600,
              height: 440,
              child: StoreRoom(state: state, onClose: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final cat = find.byKey(const ValueKey('tidy-companion-cat'));
    final picker = find.byKey(const ValueKey('tidy-companion-picker'));
    expect(cat, findsOneWidget);
    expect(picker, findsOneWidget);
    await tester.tap(picker);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('tidy-companion-option-cat')),
      findsNothing,
    );
    expect(state.character, TaskCharacter.cat);
    final start = tester.getCenter(cat);
    await tester.pump(const Duration(seconds: 6));
    expect(tester.getCenter(cat), start);
    await tester.tap(cat);
    await tester.pump();
    expect(find.text('喵～我在这儿！'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('喵～我在这儿！'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('iPad 结算页卡片放大并铺满可用宽度', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1024, 768));
    final random = Random(1);
    final state = TidyState(
      round: Round.generate(random),
      random: random,
      stars: 0,
      kitchenUnlocked: false,
      studyUnlocked: false,
      onProgressChanged: () {},
    );
    addTearDown(state.dispose);
    state.setActive(true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TidyPage(state: state, onExit: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tidy-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tidy-select-bedroom')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('整理好了'));
    await tester.pumpAndSettle();
    final cards = [
      for (final label in ['书本', '衣物', '玩具'])
        tester.getRect(find.byKey(ValueKey('tidy-result-$label'))),
    ];
    expect(cards.first.width, greaterThanOrEqualTo(280));
    expect(cards.last.right - cards.first.left, greaterThanOrEqualTo(900));
    for (final card in cards) {
      expect(card.height, greaterThanOrEqualTo(280));
    }
    expect(tester.takeException(), isNull);
  });

  test('dispose 后不应用请求结果', () async {
    final reading = Completer<TidyRemoteProgress>();
    final state = _state(_Remote()..pending = reading.future);
    final read = state.refreshRemoteProgress();
    await Future<void>.delayed(Duration.zero);
    state.dispose();
    reading.complete(_initial);
    await read;
    expect(state.hasRemoteProgress, isFalse);
  });

  test('场景目录与远程权益映射到本地展示', () async {
    final remote = _Remote()
      ..pending = Future.value(
        const TidyRemoteProgress(
          starBalance: 0,
          ownedSkus: {'bear_companion', 'remote_rabbit_companion'},
          unlockedRoomIds: {'bedroom'},
        ),
      );
    final state = _state(remote);
    addTearDown(state.dispose);
    await state.refreshRemoteProgress();
    expect(state.roomLabel(Room.kitchen), '厨房');
    expect(state.roomPrice(Room.kitchen), 10);
    expect(state.availableCharacters.map((c) => c.name), [
      'cat',
      'bear',
      'rabbit',
    ]);
    expect(state.ownedGoods, {'bear_companion', 'rabbit_companion'});
  });

  test('联网单局本地保存初始配置，结算上传初始坐标与完整动作并采用服务端结果', () async {
    final remote = _Remote()
      ..settleProgress = const TidyRemoteProgress(
        starBalance: 13,
        ownedSkus: {'storage_ball'},
        unlockedRoomIds: {'bedroom'},
      );
    final state = _state(remote);
    addTearDown(state.dispose);
    await state.refreshRemoteProgress();
    state.setActive(true);
    state.newRound(room: Room.bedroom);
    final initial = Map<String, Offset>.from(state.round.positions);
    final generation = state.dragGeneration;
    final moved = <String>[];
    String? taskTarget;
    for (final id in initial.keys) {
      final storage = state.round.itemDetails(id).storage;
      state.move(id, zones[storage]!.first.center, generation);
      moved.add(id);
      if (state.roomTask == RoomTask.waiting) {
        taskTarget = initial.keys.firstWhere(state.isCatTaskItem);
        break;
      }
    }
    expect(state.roomTask, RoomTask.waiting);
    final target = taskTarget!;
    state.deliverRoomTask(
      target,
      generation,
      const Offset(555, 100),
      const Offset(415, 290),
    );
    expect(state.roomTask, RoomTask.completed);
    state.finish();
    await pumpEventQueue();

    expect(remote.settleCalls, 1);
    expect(remote.settledRoomId, 'bedroom');
    expect(remote.settledCharacterId, 'cat');
    expect(remote.settledItems!.length, initial.length);
    for (final item in remote.settledItems!) {
      expect(item.x, initial[item.itemId]!.dx);
      expect(item.y, initial[item.itemId]!.dy);
    }
    expect(remote.settledTask!.triggerCount, inInclusiveRange(1, 3));
    expect(remote.settledTask!.targetId, target);
    final actions = remote.settledActions!;
    expect(actions.length, moved.length + 1);
    for (var i = 0; i < moved.length; i++) {
      expect(actions[i].type, 'move');
      expect(actions[i].itemId, moved[i]);
    }
    expect(actions.last.toJson(), {'type': 'deliver', 'itemId': target});
    expect(state.reviewing, isTrue);
    expect(state.remoteSettlement?.earnedStars, 3);
    expect(state.roundStars, 3);
    expect(state.displayScore, 100);
    expect(state.stars, 13);
  });

  test('结算超时不自动重试，余额已增加时提示核对且不重复提交', () async {
    final remote = _Remote()
      ..settleError = const TidyRemoteException(status: null, message: '请求超时')
      ..progressOnSettleError = const TidyRemoteProgress(
        starBalance: 13,
        ownedSkus: {'storage_ball'},
        unlockedRoomIds: {'bedroom'},
      );
    final state = _state(remote);
    addTearDown(state.dispose);
    await state.refreshRemoteProgress();
    state.setActive(true);
    state.newRound(room: Room.bedroom);
    state.finish();
    await pumpEventQueue();
    expect(remote.settleCalls, 1);
    expect(state.reviewing, isFalse);
    expect(state.settleUncertain, isTrue);
    expect(state.stars, 13);
    expect(state.roundError, contains('可能已入账'));
    expect(state.settleTerminal, isTrue);
    expect(state.canRetrySubmit, isFalse);
  });

  test('结算超时且余额未变时，由用户确认后手动重新结算', () async {
    final remote = _Remote()
      ..settleError = const TidyRemoteException(status: null, message: '请求超时');
    final state = _state(remote);
    addTearDown(state.dispose);
    await state.refreshRemoteProgress();
    state.setActive(true);
    state.newRound(room: Room.bedroom);
    state.finish();
    await pumpEventQueue();
    expect(remote.settleCalls, 1);
    expect(state.reviewing, isFalse);
    expect(state.settleUncertain, isTrue);
    expect(state.stars, 10);
    expect(state.roundError, contains('当前余额仍为 10 星'));
    expect(state.canRetrySubmit, isTrue);
    expect(state.settleTerminal, isFalse);

    remote
      ..settleError = null
      ..settleProgress = const TidyRemoteProgress(
        starBalance: 13,
        ownedSkus: {'storage_ball'},
        unlockedRoomIds: {'bedroom'},
      );
    await state.retrySubmit();
    await pumpEventQueue();
    expect(remote.settleCalls, 2);
    expect(state.reviewing, isTrue);
    expect(state.stars, 13);
  });

  test('未拥有伙伴返回 403 时回退小猫并结束本局重试', () async {
    final remote = _Remote()
      ..progressValue = const TidyRemoteProgress(
        starBalance: 10,
        ownedSkus: {'bear_companion'},
        unlockedRoomIds: {'bedroom'},
      )
      ..settleError = const TidyRemoteException(
        status: 403,
        message: '尚未拥有该伙伴',
        errorCode: 'CHARACTER_NOT_OWNED',
      );
    final random = Random(1);
    final state = TidyState(
      round: Round.generate(random),
      random: random,
      stars: 0,
      kitchenUnlocked: false,
      studyUnlocked: false,
      onProgressChanged: () {},
      remote: remote,
    );
    addTearDown(state.dispose);
    await state.refreshRemoteProgress();
    state.setActive(true);
    state.selectCharacter(TaskCharacter.bear);
    expect(state.character, TaskCharacter.bear);
    state.newRound(room: Room.bedroom);
    state.finish();
    await pumpEventQueue();
    expect(remote.settleCalls, 1);
    expect(remote.settledCharacterId, 'bear');
    expect(state.character, TaskCharacter.cat);
    expect(state.settleTerminal, isTrue);
    expect(state.canRetrySubmit, isFalse);
    expect(state.reviewing, isFalse);
    expect(state.roundError, contains('尚未拥有该伙伴'));
  });

  test('动作非法返回 400 时提示返回重开，不自动重复结算', () async {
    final remote = _Remote()
      ..settleError = const TidyRemoteException(
        status: 400,
        message: '动作无效',
        errorCode: 'INVALID_ROUND_ACTION',
      );
    final state = _state(remote);
    addTearDown(state.dispose);
    await state.refreshRemoteProgress();
    state.setActive(true);
    state.newRound(room: Room.bedroom);
    state.finish();
    await pumpEventQueue();
    expect(remote.settleCalls, 1);
    expect(state.settleTerminal, isTrue);
    expect(state.canRetrySubmit, isFalse);
    expect(state.reviewing, isFalse);
    expect(state.roundError, contains('动作校验失败'));
  });

  testWidgets('星星记录面板展示流水明细与加载更多', (tester) async {
    final remote = _Remote()
      ..transactionPage = TidyRemoteTransactionPage(
        items: [
          TidyRemoteTransaction(
            transactionId: '128',
            type: 'round_reward',
            delta: 1,
            balanceAfter: 12,
            itemRef: null,
            createdAt: DateTime.utc(2026, 12, 19, 8, 1),
          ),
        ],
        nextCursor: 'MTI3',
      );
    final state = _state(remote);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TidyTransactionSheet(state: state)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('星星记录'), findsOneWidget);
    expect(find.text('整理奖励'), findsOneWidget);
    expect(find.text('+1 星'), findsOneWidget);
    expect(find.text('余额 12 星'), findsOneWidget);
    expect(find.text('加载更多'), findsOneWidget);
  });

  testWidgets('兑换发送 SKU，图片失败占位，目录错误不误报下架', (tester) async {
    final remote = _Remote();
    final state = _state(remote);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TidyRemoteShop(state: state, onClose: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('10 星'), findsOneWidget);
    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(remote.calls, contains('test-image'));
    await tester.tap(find.text('兑换'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '确认兑换'));
    await tester.pumpAndSettle();
    expect(remote.calls, contains('buyable'));
    expect(find.text('星星不足'), findsOneWidget);
    await tester.tap(find.text('我的收藏'));
    await tester.pumpAndSettle();
    expect(find.text('已收藏 · 暂未上架'), findsOneWidget);
    remote.failShop = true;
    await tester.tap(find.byTooltip('刷新商店'));
    await tester.pumpAndSettle();
    expect(find.text('已收藏 · 暂未上架'), findsNothing);
    expect(find.text('已收藏 · 商品信息暂不可用'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('余额不足时兑换只做页面提示，不请求接口', (tester) async {
    final remote = _Remote()
      ..progressValue = const TidyRemoteProgress(
        starBalance: 4,
        ownedSkus: {},
        unlockedRoomIds: {'bedroom'},
      );
    final state = _state(remote);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TidyRemoteShop(state: state, onClose: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('4 星'), findsOneWidget);
    await tester.tap(find.text('兑换'));
    await tester.pumpAndSettle();
    expect(remote.calls, isNot(contains('buyable')));
    expect(find.textContaining('星星余额不足'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });

  testWidgets('服务端返回余额不足时在页面提示', (tester) async {
    final remote = _Remote()
      ..redeemError = const TidyRemoteException(status: 200, message: '星星余额不足');
    final state = _state(remote);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TidyRemoteShop(state: state, onClose: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('兑换'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '确认兑换'));
    await tester.pumpAndSettle();
    expect(remote.calls, contains('buyable'));
    expect(find.text('星星余额不足'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });
}

import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:game_core/game_core.dart';

import 'rules.dart';
import 'shop_catalog.dart';

enum RoomTask { hidden, waiting, completed }

/// 「我的空间」中自由活动的伙伴。
class RoomCompanion {
  const RoomCompanion({required this.id, required this.label, this.character});

  final String id;
  final String label;
  final TaskCharacter? character;
}

class TidyState extends ChangeNotifier {
  TidyState({
    required this.round,
    required this.random,
    required this.stars,
    required this.kitchenUnlocked,
    required this.studyUnlocked,
    required this.onProgressChanged,
    Set<String> ownedGoods = const {},
    String? selectedCharacter,
    Map<String, Offset> decorPositions = const {},
    Map<String, List<String>> outfits = const {},
    List<String> avatarItems = const [],
    this.remote,
  }) : _decorPositions = {...decorPositions},
       _ownedGoods = {...ownedGoods},
       _activityTrigger = 1 + random.nextInt(3) {
    for (final candidate in availableCharacters) {
      if (candidate.name == selectedCharacter) _character = candidate;
      final outfit = <WearableSlot, String>{};
      for (final id in outfits[candidate.name] ?? const <String>[]) {
        final wearable = shopGoods[id]?.wearable;
        if (wearable != null && _ownedGoods.contains(id)) {
          outfit[wearable.slot] = id;
        }
      }
      if (outfit.isNotEmpty) _outfits[candidate] = outfit;
    }
    for (final id in avatarItems) {
      final wearable = shopGoods[id]?.wearable;
      if (wearable != null && _ownedGoods.contains(id)) {
        _avatarOutfit[wearable.slot] = id;
      }
    }
    _roundInitialItems = _snapshotItems(round);
  }

  static List<TidyRemoteItem> _snapshotItems(Round round) => List.unmodifiable([
    for (final entry in round.positions.entries)
      TidyRemoteItem(itemId: entry.key, x: entry.value.dx, y: entry.value.dy),
  ]);

  Round round;
  final Random random;
  final VoidCallback onProgressChanged;
  final TidyRemote? remote;
  bool get isRemote => remote != null;
  bool _disposed = false;
  bool get isDisposed => _disposed;
  Future<void> _remoteTail = Future<void>.value();
  Future<void>? _refresh;
  bool get loadingRemoteProgress => _refresh != null;
  bool hasRemoteProgress = false;
  String? remoteProgressError;
  Set<String> _ownedSkus = const {};
  Set<String> get ownedSkus => _ownedSkus;
  Set<String> _unlockedRoomIds = const {};
  Map<String, TidyRemoteRoom> _remoteRooms = const {};
  Map<String, TidyRemoteRoom> get remoteRooms => _remoteRooms;
  String? remoteRoomsError;
  List<TidyRemoteGood> _remoteCatalog = const [];
  List<TidyRemoteGood> get remoteCatalog => _remoteCatalog;
  bool loadingMyRoom = false;
  String? myRoomError;
  Future<void>? _myRoomRefresh;
  TidyRemoteSettlement? _remoteSettlement;
  TidyRemoteSettlement? get remoteSettlement => _remoteSettlement;
  List<TidyRemoteAction> _remoteActions = [];
  List<TidyRemoteItem> _roundInitialItems = const [];
  bool submitting = false;
  String? roundError;
  Duration? submitRetryAfter;
  bool _settleTerminal = false;
  bool _settleUncertain = false;
  bool get settleTerminal => _settleTerminal;
  bool get settleUncertain => _settleUncertain;

  static String remoteError(Object error, String fallback) =>
      error is TidyRemoteException && error.message.trim().isNotEmpty
      ? error.message
      : fallback;

  bool get canSubmit =>
      active && !reviewing && !submitting && roundError == null;

  bool get canRetrySubmit =>
      isRemote && !submitting && !reviewing && !_settleTerminal;

  int get displayScore => _remoteSettlement?.score ?? score;

  TidyRemoteRoom? remoteRoomFor(Room room) => _remoteRooms[room.name];

  String roomLabel(Room room) => remoteRoomFor(room)?.displayName ?? room.label;

  int roomPrice(Room room) => remoteRoomFor(room)?.unlockStarPrice ?? room.cost;

  bool ownsSku(String sku) =>
      _ownedSkus.contains(sku) || _ownedSkus.contains('remote_$sku');

  static String? _catalogIdForSku(String sku) {
    if (shopGoods.containsKey(sku)) return sku;
    const prefix = 'remote_';
    if (sku.startsWith(prefix)) {
      final base = sku.substring(prefix.length);
      if (shopGoods.containsKey(base)) return base;
    }
    return null;
  }

  static String _baseSku(String sku) {
    const prefix = 'remote_';
    return sku.startsWith(prefix) ? sku.substring(prefix.length) : sku;
  }

  /// 服务端伙伴 SKU 暂未透出类型字段，按内置目录与命名约定识别。
  static bool isCompanionSku(String sku) {
    final base = _baseSku(sku);
    return base == 'cat' ||
        base == 'cat_companion' ||
        shopGoods[base]?.character != null ||
        base.startsWith('companion_') ||
        base.endsWith('_companion');
  }

  static TaskCharacter? companionCharacterForSku(String sku) {
    final base = _baseSku(sku);
    if (base == 'cat' || base == 'cat_companion') return TaskCharacter.cat;
    return shopGoods[base]?.character;
  }

  static String _companionSkuFor(TaskCharacter character) =>
      switch (character) {
        TaskCharacter.cat => 'cat',
        TaskCharacter.bear => 'bear_companion',
        TaskCharacter.rabbit => 'rabbit_companion',
      };

  String _roomCompanionIdFor(TaskCharacter character) {
    final base = _companionSkuFor(character);
    if (isRemote) {
      if (_ownedSkus.contains(base)) return base;
      if (_ownedSkus.contains('remote_$base')) return 'remote_$base';
    }
    return base;
  }

  RoomCompanion _roomCompanionFor(TaskCharacter character) {
    final id = _roomCompanionIdFor(character);
    return RoomCompanion(
      id: id,
      label: isRemote
          ? remoteGoodFor(id)?.displayName ?? character.label
          : character.label,
      character: character,
    );
  }

  /// 「我的空间」可切换的伙伴列表：只包含当前可用作关卡伙伴的已拥有伙伴。
  List<RoomCompanion> get roomCompanions => List.unmodifiable([
    for (final character in availableCharacters) _roomCompanionFor(character),
  ]);

  /// 当前选中的伙伴；「我的空间」只展示这一位。
  RoomCompanion get selectedRoomCompanion {
    final character = availableCharacters.contains(_character)
        ? _character
        : TaskCharacter.cat;
    return _roomCompanionFor(character);
  }

  void _applyRemoteProgress(TidyRemoteProgress snapshot) {
    stars = snapshot.starBalance;
    _ownedSkus = Set.unmodifiable(snapshot.ownedSkus);
    _unlockedRoomIds = Set.unmodifiable(snapshot.unlockedRoomIds);
    hasRemoteProgress = true;
    remoteProgressError = null;
  }

  Future<void> _updateRemote(Future<TidyRemoteProgress> Function() request) {
    // Serialize reads and writes so an earlier response cannot undo a mutation.
    final update = _remoteTail.then((_) async {
      if (_disposed) return;
      final snapshot = await request();
      if (_disposed) return;
      _applyRemoteProgress(snapshot);
      notifyListeners();
    });
    _remoteTail = update.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return update;
  }

  Future<void> refreshRemoteProgress() {
    final remote = this.remote;
    if (_disposed || remote == null) return Future<void>.value();
    final pending = _refresh ??= _refreshRemote(remote).whenComplete(() {
      _refresh = null;
      if (!_disposed) notifyListeners();
    });
    return pending;
  }

  Future<void> _refreshRemote(TidyRemote remote) async {
    try {
      await _updateRemote(remote.progress);
    } catch (error) {
      if (!_disposed) {
        remoteProgressError = remoteError(error, '进度读取失败，请重试。');
      }
    }
    if (_disposed) return;
    try {
      final rooms = await remote.rooms();
      if (_disposed) return;
      _remoteRooms = {for (final room in rooms) room.roomId: room};
      remoteRoomsError = null;
    } catch (error) {
      if (!_disposed) {
        remoteRoomsError = remoteError(error, '场景列表读取失败，请重试。');
      }
    }
  }

  /// 进入「我的空间」时刷新用户拥有的全部物品及对应目录信息。
  Future<void> refreshRemoteRoom() {
    final remote = this.remote;
    if (_disposed || remote == null) return Future<void>.value();
    return _myRoomRefresh ??= _loadRemoteRoom(remote).whenComplete(() {
      _myRoomRefresh = null;
      if (!_disposed) notifyListeners();
    });
  }

  Future<void> _loadRemoteRoom(TidyRemote remote) async {
    loadingMyRoom = true;
    myRoomError = null;
    notifyListeners();
    String? error;
    try {
      await _updateRemote(remote.progress);
    } catch (failure) {
      error = remoteError(failure, '物品读取失败，请重试。');
    }
    if (_disposed) return;
    try {
      final catalog = await remote.shop();
      if (_disposed) return;
      _remoteCatalog = List.unmodifiable(catalog);
    } catch (failure) {
      error ??= remoteError(failure, '物品信息读取失败，请重试。');
    }
    if (_disposed) return;
    loadingMyRoom = false;
    myRoomError = error;
    notifyListeners();
  }

  TidyRemoteGood? remoteGoodFor(String sku) {
    for (final good in _remoteCatalog) {
      if (good.sku == sku) return good;
    }
    const prefix = 'remote_';
    if (sku.startsWith(prefix)) {
      final base = sku.substring(prefix.length);
      for (final good in _remoteCatalog) {
        if (good.sku == base) return good;
      }
    }
    return null;
  }

  Future<bool> requestRemoteRoom(Room room) async {
    await _writeRemote(() => remote!.unlockRoom(room.name));
    return !_disposed && isRoomUnlocked(room);
  }

  Future<void> redeemRemoteGood(String sku) =>
      _writeRemote(() => remote!.redeem(sku));

  Future<void> _writeRemote(
    Future<TidyRemoteProgress> Function() request,
  ) async {
    try {
      await _updateRemote(request);
    } on TidyRemoteException catch (error) {
      if (error.status == 409 ||
          error.status == null ||
          error.status == 200 ||
          (error.status ?? 0) >= 500) {
        await refreshRemoteProgress();
      }
      rethrow;
    }
  }

  TidyRemoteTask _settleTask() {
    final target = catTask
        ? (_catTaskItem ?? _roundInitialItems.first.itemId)
        : 'room-task-prop';
    return TidyRemoteTask(triggerCount: _activityTrigger, targetId: target);
  }

  Future<void> _settleRemote() async {
    final remote = this.remote;
    if (_disposed || remote == null || submitting) return;
    submitting = true;
    roundError = null;
    submitRetryAfter = null;
    _settleTerminal = false;
    _settleUncertain = false;
    dragGeneration++;
    notifyListeners();
    final balanceBefore = stars;
    try {
      final result = await remote.settle(
        roomId: round.room.name,
        characterId: _character.name,
        items: _roundInitialItems,
        task: _settleTask(),
        actions: List<TidyRemoteAction>.unmodifiable(_remoteActions),
      );
      if (_disposed) return;
      _applySettleResult(result);
    } on TidyRemoteException catch (error) {
      if (_disposed) return;
      await _handleSettleError(error, balanceBefore, remote);
    } catch (error) {
      if (_disposed) return;
      await _handleSettleUnknown(
        balanceBefore,
        remote,
        remoteError(error, '结算失败，请重试。'),
      );
    }
  }

  void _applySettleResult(TidyRemoteSettleResult result) {
    _remoteSettlement = result.settlement;
    _applyRemoteProgress(result.progress);
    submitting = false;
    roundError = null;
    submitRetryAfter = null;
    _settleTerminal = false;
    _settleUncertain = false;
    reviewing = true;
    dragGeneration++;
    notifyListeners();
  }

  Future<void> _handleSettleError(
    TidyRemoteException error,
    int balanceBefore,
    TidyRemote remote,
  ) async {
    final code = error.errorCode;
    final status = error.status;
    if (code == 'CHARACTER_NOT_OWNED') {
      await refreshRemoteProgress();
      if (_disposed) return;
      _character = TaskCharacter.cat;
      _settleTerminal = true;
      submitting = false;
      roundError = '尚未拥有该伙伴，请返回房间列表重新选择伙伴。';
      notifyListeners();
      return;
    }
    if (code == 'ROOM_LOCKED') {
      await refreshRemoteProgress();
      if (_disposed) return;
      _settleTerminal = true;
      submitting = false;
      roundError = '${error.message}，请返回房间列表先解锁该场景。';
      notifyListeners();
      return;
    }
    if (code == 'RATE_LIMITED') {
      submitting = false;
      roundError = error.message;
      submitRetryAfter = error.retryAfter;
      notifyListeners();
      return;
    }
    if (code == 'SERVICE_UNAVAILABLE' || status == 503) {
      submitting = false;
      roundError = error.message.trim().isEmpty
          ? '游戏服务暂时不可用，请稍后重试。'
          : error.message;
      submitRetryAfter = error.retryAfter;
      notifyListeners();
      return;
    }
    if (code == 'INVALID_ROUND_ACTION' ||
        code == 'PAYLOAD_TOO_LARGE' ||
        status == 413) {
      submitting = false;
      _settleTerminal = true;
      roundError = switch (code) {
        'PAYLOAD_TOO_LARGE' => '本局动作过多，无法提交，请返回重新开始。',
        'INVALID_ROUND_ACTION' => '本局动作校验失败，请返回重新开始。',
        _ => error.message.trim().isEmpty ? '提交内容过大，请返回重新开始。' : error.message,
      };
      notifyListeners();
      return;
    }
    if (code == 'INVALID_REQUEST') {
      submitting = false;
      _settleTerminal = true;
      roundError = error.message.trim().isEmpty
          ? '结算参数无效，请返回重新开始。'
          : error.message;
      notifyListeners();
      return;
    }
    if (status == null || status >= 500) {
      await _handleSettleUnknown(
        balanceBefore,
        remote,
        error.message.trim().isEmpty ? '结算失败，请重试。' : error.message,
      );
      return;
    }
    submitting = false;
    roundError = error.message;
    submitRetryAfter = error.retryAfter;
    notifyListeners();
  }

  Future<void> _handleSettleUnknown(
    int balanceBefore,
    TidyRemote remote,
    String fallbackMessage,
  ) async {
    var queryFailed = false;
    try {
      await _updateRemote(remote.progress);
    } catch (_) {
      queryFailed = true;
    }
    if (_disposed) return;
    submitting = false;
    _settleUncertain = true;
    _settleTerminal = false;
    submitRetryAfter = null;
    if (queryFailed) {
      roundError = '$fallbackMessage；余额查询失败，请到「星星记录」核对，不要立即重复提交。';
    } else if (stars > balanceBefore) {
      _settleTerminal = true;
      roundError =
          '结算结果未确认，但余额已由 $balanceBefore 星变为 $stars 星，可能已入账。请返回主菜单核对「星星记录」，不要重复提交。';
    } else {
      roundError = '结算结果未确认，当前余额仍为 $balanceBefore 星。如确认未入账，可手动重试；重复提交可能再次发放星星。';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  int stars;
  bool kitchenUnlocked;
  bool studyUnlocked;
  bool active = false;
  bool reviewing = false;
  int dragGeneration = 0;
  int _activityTrigger;
  final _placedForActivity = <String>{};
  RoomTask _roomTask = RoomTask.hidden;
  RoomTask get roomTask => _roomTask;

  String? _catTaskItem;
  Offset? _catDeliverySpot;
  Offset? get catDeliverySpot => _catDeliverySpot;
  bool isCatTaskItem(String? id) => catTask && id != null && _catTaskItem == id;
  bool isDeliveredItem(String id) =>
      roomTask == RoomTask.completed && _catTaskItem == id;

  bool get catTask => _character == TaskCharacter.cat;
  String get taskRequest {
    final id = _catTaskItem;
    return catTask && id != null
        ? '${_character.label}：可以把${round.itemDetails(id).name}给我吗？'
        : _character.requestLine;
  }

  void setActive(bool value) {
    if (active == value) return;
    active = value;
    if (!value) dragGeneration++;
    notifyListeners();
  }

  bool isRoomUnlocked(Room room) => isRemote
      ? _unlockedRoomIds.contains(room.name)
      : switch (room) {
          Room.bedroom => true,
          Room.kitchen => kitchenUnlocked,
          Room.study => studyUnlocked,
        };

  bool unlockRoom(Room room) {
    if (isRemote) return false;
    if (isRoomUnlocked(room)) return true;
    if (stars < room.cost) return false;
    stars -= room.cost;
    switch (room) {
      case Room.bedroom:
        break;
      case Room.kitchen:
        kitchenUnlocked = true;
      case Room.study:
        studyUnlocked = true;
    }
    onProgressChanged();
    notifyListeners();
    return true;
  }

  final Set<String> _ownedGoods;
  Set<String> get ownedGoods => Set.unmodifiable(
    isRemote
        ? {
            for (final sku in _ownedSkus)
              if (_catalogIdForSku(sku) case final id?) id,
          }
        : _ownedGoods,
  );
  static const _defaultDecorPositions = {
    'storage_ball': Offset(.28, .62),
    'storage_plate': Offset(.5, .62),
    'storage_book': Offset(.72, .62),
    'cat_sticker': Offset(.28, .32),
    'star_clip': Offset(.5, .32),
    'blue_scarf': Offset(.72, .32),
  };

  static bool isPlaceableGood(String id) =>
      _defaultDecorPositions.containsKey(id);

  static const _remoteDefaultPositions = [
    Offset(.22, .28),
    Offset(.42, .28),
    Offset(.62, .28),
    Offset(.82, .28),
    Offset(.22, .52),
    Offset(.42, .52),
    Offset(.62, .52),
    Offset(.82, .52),
    Offset(.22, .76),
    Offset(.42, .76),
    Offset(.62, .76),
    Offset(.82, .76),
  ];

  final Map<String, Offset> _decorPositions;
  Map<String, Offset> get decorPositions {
    if (isRemote) {
      final ids = ownedDecorations.toList()..sort();
      return Map.unmodifiable({
        for (var i = 0; i < ids.length; i++)
          ids[i]:
              _decorPositions[ids[i]] ??
              _remoteDefaultPositions[i % _remoteDefaultPositions.length],
      });
    }
    return Map.unmodifiable({
      for (final id in ownedDecorations)
        id: _decorPositions[id] ?? _defaultDecorPositions[id]!,
    });
  }

  Set<String> get ownedDecorations => isRemote
      ? Set.unmodifiable(_ownedSkus.where((sku) => !isCompanionSku(sku)))
      : {
          for (final id in ownedGoods)
            if (isPlaceableGood(id)) id,
        };

  void moveDecoration(String id, Offset normalizedPosition) {
    if (!ownedDecorations.contains(id)) return;
    _decorPositions[id] = normalizedPosition;
    if (!isRemote) onProgressChanged();
    notifyListeners();
  }

  TaskCharacter _character = TaskCharacter.cat;
  TaskCharacter get character => _character;

  List<TaskCharacter> get availableCharacters => [
    TaskCharacter.cat,
    for (final id in ownedGoods)
      if (shopGoods[id]?.character case final character?) character,
  ];

  void selectCharacter(TaskCharacter character) {
    if (_character == character || !availableCharacters.contains(character))
      return;
    _character = character;
    if (!isRemote) onProgressChanged();
    notifyListeners();
  }

  final _avatarOutfit = <WearableSlot, String>{};
  Map<WearableSlot, String> get avatarOutfit => Map.unmodifiable(_avatarOutfit);

  void setAvatarWearable(WearableSlot slot, String? id) {
    if (!active || _avatarOutfit[slot] == id) return;
    if (id == null) {
      _avatarOutfit.remove(slot);
    } else {
      if (!ownedGoods.contains(id) || shopGoods[id]?.wearable?.slot != slot) {
        return;
      }
      _avatarOutfit[slot] = id;
    }
    onProgressChanged();
    notifyListeners();
  }

  final _outfits = <TaskCharacter, Map<WearableSlot, String>>{};

  Map<WearableSlot, String> outfitFor(TaskCharacter character) =>
      Map.unmodifiable(_outfits[character] ?? const {});

  void setWearable(TaskCharacter character, WearableSlot slot, String? id) {
    if (!availableCharacters.contains(character)) return;
    final current = _outfits[character];
    if (current?[slot] == id) return;
    if (id == null) {
      current!.remove(slot);
      if (current.isEmpty) _outfits.remove(character);
    } else {
      if (!ownedGoods.contains(id) || shopGoods[id]?.wearable?.slot != slot) {
        return;
      }
      (_outfits[character] ??= {})[slot] = id;
    }
    onProgressChanged();
    notifyListeners();
  }

  bool buyGood(String id) {
    if (isRemote) return false;
    final good = shopGoods[id];
    if (!active || good == null || stars < good.price || !_ownedGoods.add(id)) {
      return false;
    }
    stars -= good.price;
    onProgressChanged();
    notifyListeners();
    return true;
  }

  void newRound({Room? room}) {
    final target = room ?? round.room;
    if (!isRoomUnlocked(target)) return;
    round = Round.generate(
      random,
      room: target,
      unlockedItems: [
        for (final id in ownedGoods)
          if (shopGoods[id] case ShopGood(
            room: final room,
            itemId: final itemId?,
          ))
            if (room == target) itemId,
      ],
    );
    _roundInitialItems = _snapshotItems(round);
    _remoteActions = [];
    _remoteSettlement = null;
    reviewing = false;
    submitting = false;
    roundError = null;
    submitRetryAfter = null;
    _settleTerminal = false;
    _settleUncertain = false;
    _activityTrigger = 1 + random.nextInt(3);
    _catTaskItem = null;
    _catDeliverySpot = null;
    _placedForActivity.clear();
    _roomTask = RoomTask.hidden;
    dragGeneration++;
    notifyListeners();
  }

  // 交给小猫等同于正确归位：只替换该物品的判定，仍计入原分类和总件数。
  ({int correct, int incorrect}) countsFor(Storage storage) {
    final counts = round.countsFor(storage);
    final id = _catTaskItem;
    if (id != null &&
        isDeliveredItem(id) &&
        round.itemDetails(id).storage == storage &&
        !round.isCorrect(id)) {
      return (correct: counts.correct + 1, incorrect: counts.incorrect - 1);
    }
    return counts;
  }

  int get score {
    final correct = round.room.categories.fold<int>(
      0,
      (sum, storage) => sum + countsFor(storage).correct,
    );
    return (100 * correct / round.positions.length).round();
  }

  int get _scoreStars => switch (score) {
    100 => 2,
    >= 60 => 1,
    _ => 0,
  };

  int get roundStars =>
      _remoteSettlement?.earnedStars ??
      (isRemote ? 0 : _scoreStars + (roomTask == RoomTask.completed ? 1 : 0));

  void finish() {
    if (!active || reviewing || submitting || roundError != null) return;
    if (!isRemote) {
      final reward = _scoreStars;
      if (reward > 0) {
        stars += reward;
        onProgressChanged();
      }
      dragGeneration++;
      reviewing = true;
      notifyListeners();
      return;
    }
    _settleRemote();
  }

  Future<void> retrySubmit() async {
    if (!isRemote || submitting || reviewing || _settleTerminal) return;
    await _settleRemote();
  }

  bool canMove(int generation) =>
      active &&
      !reviewing &&
      !submitting &&
      roundError == null &&
      generation == dragGeneration;

  void move(String id, Offset position, int generation) {
    if (!canMove(generation) || isDeliveredItem(id)) return;
    round.move(id, position);
    if (isRemote) {
      final placed = round.positions[id]!;
      _remoteActions.add(
        TidyRemoteAction.move(itemId: id, x: placed.dx, y: placed.dy),
      );
    }
    // 每件物品只有第一次正确归位计入彩蛋进度，不影响结算。
    if (_placedForActivity.length < _activityTrigger &&
        round.isCorrect(id) &&
        _placedForActivity.add(id) &&
        _placedForActivity.length == _activityTrigger) {
      if (catTask) {
        final candidates = round.positions.keys;
        _catTaskItem = candidates.elementAt(random.nextInt(candidates.length));
      }
      _roomTask = RoomTask.waiting;
    }
    notifyListeners();
  }

  void deliverRoomTask(
    String id,
    int generation,
    Offset spot,
    Offset itemSpot,
  ) {
    if (!canMove(generation) || _roomTask != RoomTask.waiting) return;
    if (catTask) {
      if (!isCatTaskItem(id)) return;
      _catDeliverySpot = spot;
      round.move(id, itemSpot);
    } else if (id != 'room-task-prop') {
      return;
    }
    if (isRemote) {
      _remoteActions.add(
        TidyRemoteAction.deliver(itemId: catTask ? id : 'room-task-prop'),
      );
    }
    _roomTask = RoomTask.completed;
    if (!isRemote) {
      stars++;
      onProgressChanged();
    }
    notifyListeners();
  }
}

import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'rules.dart';
import 'shop_catalog.dart';

enum RoomTask { hidden, waiting, completed }

const _catTaskProps = [
  (artId: 'rainbow_ball', name: '彩虹球'),
  (artId: 'star_plate', name: '星星盘'),
  (artId: 'moon_notebook', name: '月亮笔记本'),
];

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
  }) : _decorPositions = {...decorPositions},
       _ownedGoods = {...ownedGoods},
       _activityTrigger = 1 + random.nextInt(3) {
    _catTaskPropIndex = random.nextInt(_catTaskProps.length);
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
  }

  Round round;
  final Random random;
  final VoidCallback onProgressChanged;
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

  late int _catTaskPropIndex;
  ({String artId, String name}) get taskProp => catTask
      ? _catTaskProps[_catTaskPropIndex]
      : (
          artId: round.itemArtId(_character.requestItem),
          name: round.itemDetails(_character.requestItem).name,
        );

  bool get catTask => _character == TaskCharacter.cat;
  String get taskRequest => catTask
      ? '${_character.label}：可以把${taskProp.name}给我吗？'
      : _character.requestLine;

  // 在剩余候选中抽取，让相邻两局的请求不同。
  void _chooseCatTaskProp() {
    final previous = _catTaskPropIndex;
    final index = random.nextInt(_catTaskProps.length - 1);
    _catTaskPropIndex = index >= previous ? index + 1 : index;
  }

  void setActive(bool value) {
    if (active == value) return;
    active = value;
    if (!value) dragGeneration++;
    notifyListeners();
  }

  bool isRoomUnlocked(Room room) => switch (room) {
    Room.bedroom => true,
    Room.kitchen => kitchenUnlocked,
    Room.study => studyUnlocked,
  };

  bool unlockRoom(Room room) {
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
  Set<String> get ownedGoods => Set.unmodifiable(_ownedGoods);
  final Map<String, Offset> _decorPositions;
  Map<String, Offset> get decorPositions => Map.unmodifiable(_decorPositions);
  Set<String> get ownedDecorations => {
    for (final id in _ownedGoods)
      if (shopGoods[id]?.decorationArt != null) id,
  };

  void moveDecoration(String id, Offset normalizedPosition) {
    if (!ownedDecorations.contains(id)) return;
    _decorPositions[id] = normalizedPosition;
    onProgressChanged();
    notifyListeners();
  }

  TaskCharacter _character = TaskCharacter.cat;
  TaskCharacter get character => _character;

  List<TaskCharacter> get availableCharacters => [
    TaskCharacter.cat,
    for (final id in _ownedGoods)
      if (shopGoods[id]?.character case final character?) character,
  ];

  void selectCharacter(TaskCharacter character) {
    if (_character == character || !availableCharacters.contains(character))
      return;
    _character = character;
    onProgressChanged();
    notifyListeners();
  }

  final _avatarOutfit = <WearableSlot, String>{};
  Map<WearableSlot, String> get avatarOutfit => Map.unmodifiable(_avatarOutfit);

  void setAvatarWearable(WearableSlot slot, String? id) {
    if (!active || _avatarOutfit[slot] == id) return;
    if (id == null) {
      _avatarOutfit.remove(slot);
    } else {
      if (!_ownedGoods.contains(id) || shopGoods[id]?.wearable?.slot != slot) {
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
      if (!_ownedGoods.contains(id) || shopGoods[id]?.wearable?.slot != slot) {
        return;
      }
      (_outfits[character] ??= {})[slot] = id;
    }
    onProgressChanged();
    notifyListeners();
  }

  bool buyGood(String id) {
    final good = shopGoods[id];
    if (!active || good == null || stars < good.price || !_ownedGoods.add(id)) {
      return false;
    }
    stars -= good.price;
    if (good.decorationArt != null) {
      _decorPositions[id] = Offset(.5, .62);
      if (id == 'storage_ball') _decorPositions[id] = Offset(.28, .62);
      if (id == 'storage_plate') _decorPositions[id] = Offset(.5, .62);
      if (id == 'storage_book') _decorPositions[id] = Offset(.72, .62);
    }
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
        for (final id in _ownedGoods)
          if (shopGoods[id] case ShopGood(
            room: final room,
            itemId: final itemId?,
          ))
            if (room == target) itemId,
      ],
    );
    reviewing = false;
    _activityTrigger = 1 + random.nextInt(3);
    if (catTask) _chooseCatTaskProp();
    _placedForActivity.clear();
    _roomTask = RoomTask.hidden;
    dragGeneration++;
    notifyListeners();
  }

  int get _scoreStars => switch (round.score) {
    100 => 2,
    >= 60 => 1,
    _ => 0,
  };

  int get roundStars => _scoreStars + (roomTask == RoomTask.completed ? 1 : 0);

  void finish() {
    if (!active || reviewing) return;
    final reward = _scoreStars;
    if (reward > 0) {
      stars += reward;
      onProgressChanged();
    }
    dragGeneration++;
    reviewing = true;
    notifyListeners();
  }

  bool canMove(int generation) =>
      active && !reviewing && generation == dragGeneration;

  void move(String id, Offset position, int generation) {
    if (!canMove(generation)) return;
    round.move(id, position);
    // 每件物品只有第一次正确归位计入彩蛋进度，不影响结算。
    if (_placedForActivity.length < _activityTrigger &&
        round.isCorrect(id) &&
        _placedForActivity.add(id) &&
        _placedForActivity.length == _activityTrigger) {
      _roomTask = RoomTask.waiting;
    }
    notifyListeners();
  }

  void deliverRoomTask(int generation) {
    if (!canMove(generation) || _roomTask != RoomTask.waiting) return;
    _roomTask = RoomTask.completed;
    stars++;
    onProgressChanged();
    notifyListeners();
  }
}

import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'rules.dart';
import 'shop_catalog.dart';

enum RoomTask { hidden, waiting, completed }

class TidyState extends ChangeNotifier {
  TidyState({
    required this.round,
    required this.random,
    required this.stars,
    required this.kitchenUnlocked,
    required this.studyUnlocked,
    required this.advancedUnlocked,
    required this.onProgressChanged,
    Set<String> ownedGoods = const {},
    String? selectedCharacter,
    Map<String, Offset> decorPositions = const {},
    Map<String, List<String>> outfits = const {},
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
  }

  Round round;
  final Random random;
  final VoidCallback onProgressChanged;
  int stars;
  bool kitchenUnlocked;
  bool studyUnlocked;
  bool advancedUnlocked;
  bool justUnlockedAdvanced = false;
  bool active = false;
  bool reviewing = false;
  int dragGeneration = 0;
  int _activityTrigger;
  final _placedForActivity = <String>{};
  RoomTask _roomTask = RoomTask.hidden;
  RoomTask get roomTask => _roomTask;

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

  void newRound({Room? room, Difficulty? difficulty}) {
    final target = room ?? round.room;
    if (!isRoomUnlocked(target) ||
        (difficulty == Difficulty.advanced && !advancedUnlocked)) {
      return;
    }
    justUnlockedAdvanced = false;
    round = Round.generate(
      random,
      room: target,
      difficulty: difficulty ?? round.difficulty,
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
    _placedForActivity.clear();
    _roomTask = RoomTask.hidden;
    dragGeneration++;
    notifyListeners();
  }

  void finish() {
    if (!active || reviewing) return;
    stars++;
    justUnlockedAdvanced = !advancedUnlocked && round.qualifiesForAdvanced;
    if (justUnlockedAdvanced) advancedUnlocked = true;
    onProgressChanged();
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

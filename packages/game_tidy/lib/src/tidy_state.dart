import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'rules.dart';

enum CatEvent { hidden, waiting, returnedSock, playedBall }

class TidyState extends ChangeNotifier {
  TidyState({
    required this.round,
    required this.random,
    required this.stars,
    required this.kitchenUnlocked,
    required this.studyUnlocked,
    required this.advancedUnlocked,
    required this.onProgressChanged,
  }) : _activityTrigger = 1 + random.nextInt(3);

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
  CatEvent _catEvent = CatEvent.hidden;
  CatEvent get catEvent => _catEvent;
  bool _roomActivityAvailable = false;
  bool _roomActivityCompleted = false;
  bool get roomActivityAvailable =>
      _roomActivityAvailable && !_roomActivityCompleted;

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
    );
    reviewing = false;
    _activityTrigger = 1 + random.nextInt(3);
    _placedForActivity.clear();
    _catEvent = CatEvent.hidden;
    _roomActivityAvailable = false;
    _roomActivityCompleted = false;
    dragGeneration++;
    notifyListeners();
  }

  void finish() {
    if (!active || reviewing) return;
    final reward = round.taskComplete ? 2 : 1;
    final earnedStars = reward > round.awardedStars;
    if (earnedStars) {
      stars += reward - round.awardedStars;
      round.awardedStars = reward;
    }
    justUnlockedAdvanced = !advancedUnlocked && round.qualifiesForAdvanced;
    if (justUnlockedAdvanced) advancedUnlocked = true;
    if (earnedStars || justUnlockedAdvanced) onProgressChanged();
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
      if (round.room == Room.bedroom) {
        _catEvent = CatEvent.waiting;
      } else {
        _roomActivityAvailable = true;
      }
    }
    notifyListeners();
  }

  void completeRoomActivity(Round playedRound) {
    // 弹窗会暂停房间拖拽，但仍可完成本局彩蛋。
    if (reviewing || round != playedRound || !roomActivityAvailable) {
      return;
    }
    _roomActivityCompleted = true;
    notifyListeners();
  }

  void interactWithCat({required bool giveBall, required int generation}) {
    if (!canMove(generation) || _catEvent != CatEvent.waiting) return;
    _catEvent = giveBall ? CatEvent.playedBall : CatEvent.returnedSock;
    notifyListeners();
  }
}

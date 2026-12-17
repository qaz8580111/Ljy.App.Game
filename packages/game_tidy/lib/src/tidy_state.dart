import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'rules.dart';

class TidyState extends ChangeNotifier {
  TidyState({
    required this.round,
    required this.random,
    required this.stars,
    required this.kitchenUnlocked,
    required this.studyUnlocked,
    required this.advancedUnlocked,
    required this.onProgressChanged,
  });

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

  void setActive(bool value) {
    if (active == value) return;
    active = value;
    if (!value) dragGeneration++;
    notifyListeners();
  }

  void continueRound() {
    reviewing = false;
    notifyListeners();
  }

  bool isRoomUnlocked(Room room) => switch (room) {
    Room.bedroom => true,
    Room.kitchen => kitchenUnlocked,
    Room.study => studyUnlocked,
  };

  void newRound({Room? room, Difficulty? difficulty}) {
    if (difficulty == Difficulty.advanced && !advancedUnlocked) return;
    final target = room ?? round.room;
    if (!isRoomUnlocked(target)) {
      if (stars < target.cost) return;
      stars -= target.cost;
      switch (target) {
        case Room.bedroom:
          break;
        case Room.kitchen:
          kitchenUnlocked = true;
        case Room.study:
          studyUnlocked = true;
      }
      onProgressChanged();
    }
    justUnlockedAdvanced = false;
    round = Round.generate(
      random,
      room: target,
      difficulty: difficulty ?? round.difficulty,
    );
    reviewing = false;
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
    notifyListeners();
  }
}

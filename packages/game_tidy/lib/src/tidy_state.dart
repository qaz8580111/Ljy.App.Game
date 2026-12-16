import 'dart:math';

import 'package:flutter/foundation.dart';

import 'rules.dart';

class TidyState extends ChangeNotifier {
  TidyState({
    required this.round,
    required this.askToContinue,
    required this.random,
    required this.onChanged,
  });

  Round round;
  bool askToContinue;
  final Random random;
  final VoidCallback onChanged;
  bool active = false;
  int dragGeneration = 0;
  String? feedback;

  void setActive(bool value) {
    if (active == value) return;
    active = value;
    if (!value) dragGeneration++;
    notifyListeners();
  }

  void continueRound() {
    if (!active) return;
    askToContinue = false;
    notifyListeners();
  }

  void newRound() {
    round = Round.generate(random, previous: round.room);
    askToContinue = false;
    dragGeneration++;
    feedback = null;
    onChanged();
    notifyListeners();
  }

  bool canDrop(String item, int generation) =>
      active &&
      !askToContinue &&
      generation == dragGeneration &&
      round.slots.contains(item) &&
      !round.placed.containsKey(item);

  void drop(String item, int generation, int bin) {
    if (!canDrop(item, generation)) return;
    if (round.room.accepts(item, bin)) {
      round.placed[item] = bin;
      feedback = '$item归位了！';
      onChanged();
    } else {
      feedback = '$item不放这里，再试试看。';
    }
    notifyListeners();
  }
}

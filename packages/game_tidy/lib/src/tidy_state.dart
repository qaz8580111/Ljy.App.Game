import 'dart:math';
import 'dart:ui';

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
  bool reviewing = false;
  int dragGeneration = 0;

  void setActive(bool value) {
    if (active == value) return;
    active = value;
    if (!value) dragGeneration++;
    notifyListeners();
  }

  void continueRound() {
    askToContinue = false;
    reviewing = false;
    notifyListeners();
  }

  void newRound() {
    round = Round.generate(random);
    askToContinue = false;
    reviewing = false;
    dragGeneration++;
    onChanged();
    notifyListeners();
  }

  void finish() {
    if (!active) return;
    dragGeneration++;
    reviewing = true;
    notifyListeners();
  }

  bool canMove(int generation) =>
      active && !askToContinue && !reviewing && generation == dragGeneration;

  void move(String id, Offset position, int generation) {
    if (!canMove(generation)) return;
    round.move(id, position);
    onChanged();
    notifyListeners();
  }
}

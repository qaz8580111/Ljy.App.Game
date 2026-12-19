import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:game_core/game_core.dart';

import 'src/rules.dart';
import 'src/tidy_page.dart';
import 'src/tidy_state.dart';

final class TidyModule implements GameModule {
  const TidyModule({this.remote, this.remoteForSession});

  final TidyRemote? remote;
  final TidyRemote? Function()? remoteForSession;

  @override
  GameManifest get manifest => const GameManifest(
    id: 'tidy',
    title: '我会整理',
    description: '在儿童房、厨房和书房自由摆放物品，整理完再看看得分。',
    category: '生活启蒙',
    order: 1,
    edgeToEdge: true,
    cover: GameAsset(package: 'game_tidy', path: 'assets/tidy_lobby_cover.png'),
  );

  @override
  GameSession createSession(GameContext context) => _TidySession(
    context,
    remoteForSession != null ? remoteForSession!() : remote,
  );
}

final class _TidySession extends GameSession {
  _TidySession(this.context, this.remote);

  final GameContext context;
  final TidyRemote? remote;
  final _random = Random();
  TidyState? _state;
  Future<void> _writes = Future<void>.value();

  @override
  Future<void> load(GameCancellation cancellation) async {
    final remote = this.remote;
    if (remote != null) {
      if (cancellation.isCancelled) return;
      final state = _state = TidyState(
        round: Round.generate(_random),
        random: _random,
        stars: 0,
        kitchenUnlocked: false,
        studyUnlocked: false,
        onProgressChanged: () {},
        remote: remote,
      );
      unawaited(state.refreshRemoteProgress());
      return;
    }
    int stars = 0;
    var kitchenUnlocked = false;
    var studyUnlocked = false;
    final ownedGoods = <String>{};
    String? selectedCharacter;
    final decorPositions = <String, Offset>{};
    final outfits = <String, List<String>>{};
    var avatarItems = <String>[];
    final raw = await context.store.read('progress');
    if (cancellation.isCancelled) return;
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        if (data is Map && data['schemaVersion'] == 1) {
          final balance = data['stars'];
          if (balance is int && balance >= 0) stars = balance;
          kitchenUnlocked = data['kitchenUnlocked'] == true;
          studyUnlocked = data['studyUnlocked'] == true;
          final goods = data['ownedGoods'];
          if (goods is List) ownedGoods.addAll(goods.whereType<String>());
          final character = data['selectedCharacter'];
          if (character is String) selectedCharacter = character;
          final savedOutfits = data['outfits'];
          if (savedOutfits is Map) {
            for (final entry in savedOutfits.entries) {
              if (entry case MapEntry(
                key: final String name,
                value: final List items,
              )) {
                outfits[name] = items.whereType<String>().toList();
              }
            }
          }
          final savedAvatarItems = data['avatarOutfit'];
          if (savedAvatarItems is List) {
            avatarItems = savedAvatarItems.whereType<String>().toList();
          }
          final placements = data['decorPositions'];
          if (placements is Map) {
            for (final entry in placements.entries) {
              final value = entry.value;
              if (entry.key is String &&
                  value is List &&
                  value.length == 2 &&
                  value[0] is num &&
                  value[1] is num) {
                decorPositions[entry.key as String] = Offset(
                  (value[0] as num).toDouble().clamp(0, 1),
                  (value[1] as num).toDouble().clamp(0, 1),
                );
              }
            }
          }
        }
      } on FormatException {
        context.log('整理成长记录无效。');
      }
    }
    _state = TidyState(
      round: Round.generate(_random),
      random: _random,
      stars: stars,
      kitchenUnlocked: kitchenUnlocked,
      studyUnlocked: studyUnlocked,
      ownedGoods: ownedGoods,
      selectedCharacter: selectedCharacter,
      decorPositions: decorPositions,
      outfits: outfits,
      avatarItems: avatarItems,
      onProgressChanged: () => unawaited(_writeProgress()),
    );
  }

  Future<void> _writeProgress() {
    final state = _state!;
    final ownedGoods = state.ownedGoods;
    final outfits = <String, List<String>>{};
    for (final character in state.availableCharacters) {
      final outfit = state.outfitFor(character);
      if (outfit.isNotEmpty) outfits[character.name] = outfit.values.toList();
    }
    final snapshot = jsonEncode({
      'schemaVersion': 1,
      'stars': state.stars,
      'kitchenUnlocked': state.kitchenUnlocked,
      'studyUnlocked': state.studyUnlocked,
      if (ownedGoods.isNotEmpty) 'ownedGoods': ownedGoods.toList(),
      if (outfits.isNotEmpty) 'outfits': outfits,
      if (state.avatarOutfit.isNotEmpty)
        'avatarOutfit': state.avatarOutfit.values.toList(),
      if (state.character.name != 'cat')
        'selectedCharacter': state.character.name,
      if (state.decorPositions.isNotEmpty)
        'decorPositions': {
          for (final entry in state.decorPositions.entries)
            entry.key: [entry.value.dx, entry.value.dy],
        },
    });
    _writes = _writes.then((_) async {
      try {
        await context.store.write('progress', snapshot);
      } catch (error) {
        context.log('保存整理成长记录失败：$error');
      }
    });
    return _writes;
  }

  @override
  Widget buildView(BuildContext context) =>
      TidyPage(state: _state!, onExit: this.context.requestExit);

  @override
  void pause() => _state?.setActive(false);

  @override
  void resume() => _state?.setActive(true);

  @override
  Future<void> save() => _writes;

  @override
  Future<void> dispose() async {
    _state?.dispose();
    _state = null;
  }
}

import 'dart:typed_data';

import 'package:flutter/widgets.dart';

abstract interface class TidyRemote {
  Future<TidyRemoteProgress> progress();
  Future<List<TidyRemoteGood>> shop();
  Future<TidyRemoteProgress> redeem(String sku);
  Future<TidyRemoteProgress> unlockRoom(String roomId);
  Future<Uint8List?> image(String imageUrl);
  Future<List<TidyRemoteRoom>> rooms();
  Future<TidyRemoteSettleResult> settle({
    required String roomId,
    String? characterId,
    required List<TidyRemoteItem> items,
    required TidyRemoteTask task,
    required List<TidyRemoteAction> actions,
  });
  Future<TidyRemoteTransactionPage> starTransactions({
    int limit = 20,
    String? cursor,
  });
}

class TidyRemoteProgress {
  const TidyRemoteProgress({
    required this.starBalance,
    required this.ownedSkus,
    required this.unlockedRoomIds,
  });

  final int starBalance;
  final Set<String> ownedSkus, unlockedRoomIds;
}

class TidyRemoteGood {
  const TidyRemoteGood({
    required this.sku,
    required this.displayName,
    required this.imageUrl,
    required this.starPrice,
    required this.sortOrder,
    required this.updatedAt,
  });

  final String sku, displayName, imageUrl, updatedAt;
  final int starPrice, sortOrder;
}

class TidyRemoteRoom {
  const TidyRemoteRoom({
    required this.roomId,
    required this.displayName,
    required this.unlockStarPrice,
    required this.unlocked,
  });

  final String roomId, displayName;
  final int unlockStarPrice;
  final bool unlocked;
}

class TidyRemoteItem {
  const TidyRemoteItem({
    required this.itemId,
    required this.x,
    required this.y,
  });

  final String itemId;
  final double x, y;

  Map<String, Object?> toJson() => {'itemId': itemId, 'x': x, 'y': y};
}

class TidyRemoteTask {
  const TidyRemoteTask({required this.triggerCount, required this.targetId});

  final int triggerCount;
  final String targetId;

  Map<String, Object?> toJson() => {
    'triggerCount': triggerCount,
    'targetId': targetId,
  };
}

class TidyRemoteSettlement {
  const TidyRemoteSettlement({
    required this.correctCount,
    required this.itemCount,
    required this.score,
    required this.taskCompleted,
    required this.scoreStars,
    required this.taskStars,
    required this.earnedStars,
    required this.settledAt,
  });

  final int correctCount, itemCount, score, scoreStars, taskStars, earnedStars;
  final bool taskCompleted;
  final DateTime settledAt;
}

class TidyRemoteSettleResult {
  const TidyRemoteSettleResult({
    required this.settlement,
    required this.progress,
  });

  final TidyRemoteSettlement settlement;
  final TidyRemoteProgress progress;
}

class TidyRemoteAction {
  const TidyRemoteAction.move({
    required this.itemId,
    required this.x,
    required this.y,
  }) : type = 'move';

  const TidyRemoteAction.deliver({required this.itemId})
    : type = 'deliver',
      x = null,
      y = null;

  final String type, itemId;
  final double? x, y;

  Map<String, Object?> toJson() => {
    'type': type,
    'itemId': itemId,
    if (type == 'move') 'x': x,
    if (type == 'move') 'y': y,
  };
}

class TidyRemoteTransaction {
  const TidyRemoteTransaction({
    required this.transactionId,
    required this.type,
    required this.delta,
    required this.balanceAfter,
    required this.itemRef,
    required this.createdAt,
  });

  final String transactionId, type;
  final int delta, balanceAfter;
  final String? itemRef;
  final DateTime createdAt;
}

class TidyRemoteTransactionPage {
  const TidyRemoteTransactionPage({
    required this.items,
    required this.nextCursor,
  });

  final List<TidyRemoteTransaction> items;
  final String? nextCursor;
}

class TidyRemoteException implements Exception {
  const TidyRemoteException({
    this.status,
    required this.message,
    this.errorCode,
    this.retryAfter,
  });

  final int? status;
  final String message;
  final String? errorCode;
  final Duration? retryAfter;

  @override
  String toString() => message;
}

class GameAsset {
  const GameAsset({required this.package, required this.path});
  final String package;
  final String path;
}

class GameManifest {
  const GameManifest({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.order,
    this.icon,
    this.cover,
    this.edgeToEdge = false,
  });
  final String id, title, description, category;
  final int order;
  final GameAsset? icon, cover;
  final bool edgeToEdge;
}

abstract interface class GameModule {
  GameManifest get manifest;
  GameSession createSession(GameContext context);
}

abstract interface class GameStore {
  Future<String?> read(String slot);
  Future<void> write(String slot, String json);
}

class GameContext {
  const GameContext({
    required this.gameId,
    required this.store,
    required this.requestExit,
    required this.log,
  });
  final String gameId;
  final GameStore store;
  final VoidCallback requestExit;
  final void Function(String) log;
}

class GameCancellation {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
}

abstract class GameSession {
  bool get needsExitConfirmation => false;
  Future<void> load(GameCancellation cancellation);
  Widget buildView(BuildContext context);
  void pause();
  void resume();
  Future<void> save();
  Future<void> dispose();
}

abstract final class RoutePaths {
  static const games = '/games';
  static const gameParameter = 'gameId';
  static const player = '/play/:$gameParameter';

  static String game(String id) => '/play/${Uri.encodeComponent(id)}';
}

import 'dart:math';
import 'dart:ui';

const roomSize = Size(600, 440);
const itemSize = Size(52, 48);
const minItems = 6;
const maxItems = 8;

enum Storage { books, clothes, toys }

const zones = {
  Storage.books: [
    Rect.fromLTRB(36, 115, 174, 155),
    Rect.fromLTRB(36, 182, 174, 222),
  ],
  Storage.clothes: [
    Rect.fromLTRB(223, 115, 365, 160),
    Rect.fromLTRB(223, 181, 365, 226),
  ],
  Storage.toys: [Rect.fromLTRB(425, 195, 565, 250)],
};

const items = <String, ({String name, Storage storage})>{
  'blocks': (name: '积木', storage: Storage.toys),
  'car': (name: '玩具车', storage: Storage.toys),
  'ball': (name: '皮球', storage: Storage.toys),
  'puzzle': (name: '拼图', storage: Storage.toys),
  'socks': (name: '袜子', storage: Storage.clothes),
  'shirt': (name: '上衣', storage: Storage.clothes),
  'hat': (name: '帽子', storage: Storage.clothes),
  'shoes': (name: '鞋子', storage: Storage.clothes),
  'picturebook': (name: '绘本', storage: Storage.books),
  'storybook': (name: '故事书', storage: Storage.books),
  'comic': (name: '漫画', storage: Storage.books),
  'songbook': (name: '童谣书', storage: Storage.books),
};

const _floor = [
  Offset(85, 298),
  Offset(192, 298),
  Offset(300, 298),
  Offset(409, 298),
  Offset(515, 298),
  Offset(115, 382),
  Offset(235, 382),
  Offset(365, 382),
  Offset(485, 382),
];

Offset clampPosition(Offset point) => Offset(
  point.dx.clamp(itemSize.width / 2, roomSize.width - itemSize.width / 2),
  point.dy.clamp(itemSize.height / 2, roomSize.height - itemSize.height / 2),
);

class Round {
  Round._(this.positions);

  factory Round.generate(Random random) {
    final pool = items.keys.toList()..shuffle(random);
    final used = <Storage>{};
    final ids = pool.where((id) => used.add(items[id]!.storage)).toList();
    final count = minItems + random.nextInt(maxItems - minItems + 1);
    ids.addAll(
      pool.where((id) => !ids.contains(id)).take(count - ids.length).toList(),
    );
    final points = _floor.toList()..shuffle(random);
    return Round._({for (var i = 0; i < ids.length; i++) ids[i]: points[i]});
  }

  static Round? decode(Object? json) {
    if (json is! Map || json['schemaVersion'] != 2 || json['room'] != 'bedroom')
      return null;
    final entries = json['positions'];
    if (entries is! List ||
        entries.length < minItems ||
        entries.length > maxItems)
      return null;
    final restored = <String, Offset>{};
    for (final entry in entries) {
      if (entry is! List || entry.length != 3) return null;
      final [id, x, y] = entry;
      if (id is! String ||
          !items.containsKey(id) ||
          restored.containsKey(id) ||
          x is! num ||
          y is! num ||
          !x.isFinite ||
          !y.isFinite ||
          x < 0 ||
          x > 1 ||
          y < 0 ||
          y > 1)
        return null;
      restored[id] = clampPosition(
        Offset(x * roomSize.width, y * roomSize.height),
      );
    }
    return Round._(restored);
  }

  // 从后往前对应由上至下的绘制顺序；存档同时保留层次。
  final Map<String, Offset> positions;

  bool isCorrect(String id) {
    final foot = positions[id]! + Offset(0, itemSize.height / 2);
    return zones[items[id]!.storage]!.any((zone) => zone.contains(foot));
  }

  int get correctCount => positions.keys.where(isCorrect).length;
  int get score => (100 * correctCount / positions.length).round();

  void move(String id, Offset center) {
    positions.remove(id);
    positions[id] = clampPosition(center);
  }

  Map<String, Object> toJson() => {
    'schemaVersion': 2,
    'room': 'bedroom',
    'positions': [
      for (final entry in positions.entries)
        [
          entry.key,
          entry.value.dx / roomSize.width,
          entry.value.dy / roomSize.height,
        ],
    ],
  };
}

import 'dart:math';
import 'dart:ui';

const roomSize = Size(600, 440);
const itemSize = Size(52, 48);

enum Difficulty {
  standard('标准', 6, 8),
  advanced('进阶', 9, 11);

  const Difficulty(this.label, this.minItems, this.maxItems);
  final String label;
  final int minItems;
  final int maxItems;
}

enum Storage {
  books,
  clothes,
  toys,
  dishes,
  fruit,
  cookware,
  stationery,
  studyBooks,
  documents,
}

enum Room {
  bedroom('儿童房', 0, [Storage.books, Storage.clothes, Storage.toys]),
  kitchen('厨房', 3, [Storage.dishes, Storage.fruit, Storage.cookware]),
  study('书房', 5, [Storage.stationery, Storage.studyBooks, Storage.documents]);

  const Room(this.label, this.cost, this.categories);
  final String label;
  final int cost;
  final List<Storage> categories;
}

const categoryLabels = {
  Storage.books: '书本',
  Storage.clothes: '衣物',
  Storage.toys: '玩具',
  Storage.dishes: '餐具',
  Storage.fruit: '水果',
  Storage.cookware: '锅具',
  Storage.stationery: '文具',
  Storage.studyBooks: '图书',
  Storage.documents: '文件',
};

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
  Storage.dishes: [
    Rect.fromLTRB(36, 115, 174, 155),
    Rect.fromLTRB(36, 182, 174, 222),
  ],
  Storage.fruit: [
    Rect.fromLTRB(223, 115, 365, 160),
    Rect.fromLTRB(223, 181, 365, 226),
  ],
  Storage.cookware: [Rect.fromLTRB(425, 195, 565, 250)],
  Storage.stationery: [
    Rect.fromLTRB(36, 115, 174, 155),
    Rect.fromLTRB(36, 182, 174, 222),
  ],
  Storage.studyBooks: [
    Rect.fromLTRB(223, 115, 365, 160),
    Rect.fromLTRB(223, 181, 365, 226),
  ],
  Storage.documents: [Rect.fromLTRB(425, 195, 565, 250)],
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
  'spoon': (name: '勺子', storage: Storage.dishes),
  'bowl': (name: '碗', storage: Storage.dishes),
  'plate': (name: '盘子', storage: Storage.dishes),
  'cup': (name: '杯子', storage: Storage.dishes),
  'apple': (name: '苹果', storage: Storage.fruit),
  'banana': (name: '香蕉', storage: Storage.fruit),
  'orange': (name: '橙子', storage: Storage.fruit),
  'pear': (name: '梨', storage: Storage.fruit),
  'pan': (name: '平底锅', storage: Storage.cookware),
  'pot': (name: '汤锅', storage: Storage.cookware),
  'lid': (name: '锅盖', storage: Storage.cookware),
  'kettle': (name: '水壶', storage: Storage.cookware),
  'pencil': (name: '铅笔', storage: Storage.stationery),
  'marker': (name: '彩笔', storage: Storage.stationery),
  'brush': (name: '画笔', storage: Storage.stationery),
  'ruler': (name: '尺子', storage: Storage.stationery),
  'workbook': (name: '练习册', storage: Storage.studyBooks),
  'atlas': (name: '地图册', storage: Storage.studyBooks),
  'magazine': (name: '杂志', storage: Storage.studyBooks),
  'notebook': (name: '笔记本', storage: Storage.studyBooks),
  'envelope': (name: '信封', storage: Storage.documents),
  'folder': (name: '文件夹', storage: Storage.documents),
  'document': (name: '文件纸', storage: Storage.documents),
  'clipboard': (name: '文件板', storage: Storage.documents),
};

const _floor = [
  Offset(65, 298),
  Offset(159, 298),
  Offset(253, 298),
  Offset(347, 298),
  Offset(441, 298),
  Offset(535, 298),
  Offset(65, 382),
  Offset(159, 382),
  Offset(253, 382),
  Offset(347, 382),
  Offset(441, 382),
  Offset(535, 382),
];

Offset clampPosition(Offset point) => Offset(
  point.dx.clamp(itemSize.width / 2, roomSize.width - itemSize.width / 2),
  point.dy.clamp(itemSize.height / 2, roomSize.height - itemSize.height / 2),
);

class Round {
  Round._(this.room, this.difficulty, this.task, this.positions);

  factory Round.generate(
    Random random, {
    Room room = Room.bedroom,
    Difficulty difficulty = Difficulty.standard,
  }) {
    final pool =
        items.keys
            .where((id) => room.categories.contains(items[id]!.storage))
            .toList()
          ..shuffle(random);
    final used = <Storage>{};
    final ids = pool.where((id) => used.add(items[id]!.storage)).toList();
    final count =
        difficulty.minItems +
        random.nextInt(difficulty.maxItems - difficulty.minItems + 1);
    ids.addAll(
      pool.where((id) => !ids.contains(id)).take(count - ids.length).toList(),
    );
    final points = _floor.toList()..shuffle(random);
    return Round._(
      room,
      difficulty,
      room.categories[random.nextInt(room.categories.length)],
      {for (var i = 0; i < ids.length; i++) ids[i]: points[i]},
    );
  }

  final Room room;
  final Difficulty difficulty;
  final Storage task;
  int awardedStars = 0;
  bool get taskComplete => countsFor(task).incorrect == 0;

  // 按插入顺序绘制，最后移动的物品在最上层。
  final Map<String, Offset> positions;

  bool isCorrect(String id) {
    final foot = positions[id]! + Offset(0, itemSize.height / 2);
    return zones[items[id]!.storage]!.any((zone) => zone.contains(foot));
  }

  int get correctCount => positions.keys.where(isCorrect).length;
  int get score => (100 * correctCount / positions.length).round();

  bool get qualifiesForAdvanced =>
      difficulty == Difficulty.standard &&
      correctCount * 4 >= positions.length * 3;

  void move(String id, Offset center) {
    positions.remove(id);
    positions[id] = clampPosition(center);
  }

  ({int correct, int incorrect}) countsFor(Storage storage) {
    final category = positions.keys.where(
      (id) => items[id]!.storage == storage,
    );
    final correct = category.where(isCorrect).length;
    return (correct: correct, incorrect: category.length - correct);
  }
}

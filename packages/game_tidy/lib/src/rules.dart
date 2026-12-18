import 'dart:math';
import 'dart:ui';

const roomSize = Size(600, 440);
const itemSize = Size(52, 48);
const objectSize = Size(65, 60);

typedef FurnitureGeometry = ({Offset pivot, double sx, double sy});
const leftFurniture = (pivot: Offset(105, 270), sx: 1.12, sy: 1.4);
const middleFurniture = (pivot: Offset(294, 270), sx: 1.12, sy: 1.4);
const rightFurniture = (pivot: Offset(495, 270), sx: 1.12, sy: 1.55);

extension FurnitureOpening on FurnitureGeometry {
  Rect opening(Rect rect) => Rect.fromLTRB(
    pivot.dx + (rect.left - pivot.dx) * sx,
    pivot.dy + (rect.top - pivot.dy) * sy,
    pivot.dx + (rect.right - pivot.dx) * sx,
    pivot.dy + (rect.bottom - pivot.dy) * sy,
  );
}

const bookTop = Rect.fromLTRB(36, 115, 174, 155);
const bookBottom = Rect.fromLTRB(36, 182, 174, 222);
const wardrobeTop = Rect.fromLTRB(223, 115, 365, 160);
const wardrobeBottom = Rect.fromLTRB(223, 181, 365, 226);
const chest = Rect.fromLTRB(425, 195, 565, 250);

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

final _leftOpenings = [
  leftFurniture.opening(bookTop),
  leftFurniture.opening(bookBottom),
];
final _middleOpenings = [
  middleFurniture.opening(wardrobeTop),
  middleFurniture.opening(wardrobeBottom),
];
final _rightOpenings = [rightFurniture.opening(chest)];

final zones = {
  Storage.books: _leftOpenings,
  Storage.clothes: _middleOpenings,
  Storage.toys: _rightOpenings,
  Storage.dishes: _leftOpenings,
  Storage.fruit: _middleOpenings,
  Storage.cookware: _rightOpenings,
  Storage.stationery: _leftOpenings,
  Storage.studyBooks: _middleOpenings,
  Storage.documents: _rightOpenings,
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
  Offset(65, 313),
  Offset(159, 313),
  Offset(253, 313),
  Offset(347, 313),
  Offset(441, 313),
  Offset(535, 313),
  Offset(65, 393),
  Offset(159, 393),
  Offset(253, 393),
  Offset(347, 393),
  Offset(441, 393),
  Offset(535, 393),
];

Offset clampPosition(Offset point, Size size) => Offset(
  point.dx.clamp(size.width / 2, roomSize.width - size.width / 2),
  point.dy.clamp(size.height / 2, roomSize.height - size.height / 2),
);

const extraItems = <String, ({String name, Storage storage, String artId})>{
  'rainbow_ball': (name: '彩虹皮球', storage: Storage.toys, artId: 'rainbow_ball'),
  'star_plate': (name: '星星餐盘', storage: Storage.dishes, artId: 'star_plate'),
  'moon_notebook': (
    name: '月亮笔记本',
    storage: Storage.studyBooks,
    artId: 'moon_notebook',
  ),
};

class Round {
  Round._(this.room, this.difficulty, this.positions);

  factory Round.generate(
    Random random, {
    Room room = Room.bedroom,
    Difficulty difficulty = Difficulty.standard,
    Iterable<String> unlockedItems = const [],
  }) {
    final pool =
        items.keys
            .where((id) => room.categories.contains(items[id]!.storage))
            .toList()
          ..shuffle(random);
    final count =
        difficulty.minItems +
        random.nextInt(difficulty.maxItems - difficulty.minItems + 1);
    final ids = unlockedItems.toSet().where((id) {
      final item = extraItems[id];
      return item != null && room.categories.contains(item.storage);
    }).toList()..shuffle(random);
    // 留出每个基础分类的空间，且不增加本局物品总数。
    if (ids.length > count - room.categories.length) {
      ids.removeRange(count - room.categories.length, ids.length);
    }
    final used = <Storage>{};
    ids.addAll(pool.where((id) => used.add(items[id]!.storage)));
    ids.addAll(
      pool.where((id) => !ids.contains(id)).take(count - ids.length).toList(),
    );
    final points = _floor.toList()..shuffle(random);
    return Round._(room, difficulty, {
      for (var i = 0; i < ids.length; i++) ids[i]: points[i],
    });
  }

  final Room room;
  final Difficulty difficulty;

  // 按插入顺序绘制，最后移动的物品在最上层。
  final Map<String, Offset> positions;

  ({String name, Storage storage}) itemDetails(String id) {
    final extra = extraItems[id];
    return extra == null
        ? items[id]!
        : (name: extra.name, storage: extra.storage);
  }

  String itemArtId(String id) => extraItems[id]?.artId ?? id;

  bool isCorrect(String id) {
    final center = positions[id]!;
    return zones[itemDetails(id).storage]!.any((zone) => zone.contains(center));
  }

  int get correctCount => positions.keys.where(isCorrect).length;
  int get score => (100 * correctCount / positions.length).round();

  bool get qualifiesForAdvanced =>
      difficulty == Difficulty.standard &&
      correctCount * 4 >= positions.length * 3;

  void move(String id, Offset center) {
    positions.remove(id);
    positions[id] = clampPosition(center, objectSize);
  }

  ({int correct, int incorrect}) countsFor(Storage storage) {
    final category = positions.keys.where(
      (id) => itemDetails(id).storage == storage,
    );
    final correct = category.where(isCorrect).length;
    return (correct: correct, incorrect: category.length - correct);
  }
}

import 'rules.dart';

enum TaskCharacter {
  cat('小猫', 'ball', '可以把皮球给我吗？'),
  bear('小熊', 'banana', '请给我一根香蕉！'),
  rabbit('小兔', 'envelope', '可以把信封递给我吗？');

  const TaskCharacter(this.label, this.requestItem, this._request);

  final String label;
  final String requestItem;
  final String _request;

  String get requestLine => '$label：$_request';
}

enum WearableSlot { accessory, clothing }

enum WearableArt { starClip, blueScarf }

class ShopGood {
  const ShopGood(
    this.name,
    this.price, {
    this.character,
    this.room,
    this.itemId,
    this.decorationArt,
    this.wearable,
  });

  final String name;
  final int price;
  final TaskCharacter? character;
  final Room? room;
  final String? itemId;
  final String? decorationArt;
  final ({WearableSlot slot, WearableArt art})? wearable;
}

const shopGoods = <String, ShopGood>{
  'cat_sticker': ShopGood('小猫贴纸', 5),
  'bear_companion': ShopGood('小熊伙伴', 10, character: TaskCharacter.bear),
  'rabbit_companion': ShopGood('小兔伙伴', 10, character: TaskCharacter.rabbit),
  'bedroom_bonus': ShopGood(
    '彩虹皮球',
    5,
    room: Room.bedroom,
    itemId: 'rainbow_ball',
  ),
  'kitchen_bonus': ShopGood(
    '星星餐盘',
    5,
    room: Room.kitchen,
    itemId: 'star_plate',
  ),
  'study_bonus': ShopGood(
    '月亮笔记本',
    5,
    room: Room.study,
    itemId: 'moon_notebook',
  ),
  'storage_ball': ShopGood('彩虹球装饰', 6, decorationArt: 'rainbow_ball'),
  'storage_plate': ShopGood('星星盘装饰', 6, decorationArt: 'star_plate'),
  'storage_book': ShopGood('月亮本装饰', 6, decorationArt: 'moon_notebook'),
  'star_clip': ShopGood(
    '星星发夹',
    8,
    wearable: (slot: WearableSlot.accessory, art: WearableArt.starClip),
  ),
  'blue_scarf': ShopGood(
    '蓝色领巾',
    8,
    wearable: (slot: WearableSlot.clothing, art: WearableArt.blueScarf),
  ),
};

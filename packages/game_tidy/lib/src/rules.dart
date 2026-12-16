import 'dart:math';

import 'package:flutter/material.dart';

const minItems = 6;
const maxItems = 8;
const slotCount = 9;

class Bin {
  const Bin(this.label, this.icon, this.color, this.items);
  final String label;
  final IconData icon;
  final Color color;
  final List<(String, IconData)> items;
}

class Room {
  const Room(this.id, this.name, this.color, this.icon, this.bins);
  final String id, name;
  final Color color;
  final IconData icon;
  final List<Bin> bins;

  bool accepts(String item, int bin) =>
      bins[bin].items.any((entry) => entry.$1 == item);
  IconData iconFor(String item) => bins
      .expand((bin) => bin.items)
      .firstWhere((entry) => entry.$1 == item)
      .$2;
}

const rooms = [
  Room('bedroom', '儿童房', Color(0xffeee3ff), Icons.bed, [
    Bin('玩具箱', Icons.toys, Color(0xffd7bdff), [
      ('积木', Icons.widgets),
      ('玩具车', Icons.directions_car),
      ('皮球', Icons.sports_basketball),
      ('拼图', Icons.extension),
    ]),
    Bin('衣篮', Icons.local_laundry_service, Color(0xffffd5e0), [
      ('袜子', Icons.roller_skating),
      ('上衣', Icons.checkroom),
      ('帽子', Icons.face_retouching_natural),
      ('鞋子', Icons.ice_skating),
    ]),
    Bin('书架', Icons.shelves, Color(0xffbfe9d7), [
      ('绘本', Icons.auto_stories),
      ('故事书', Icons.menu_book),
      ('漫画', Icons.collections_bookmark),
      ('童谣书', Icons.library_music),
    ]),
  ]),
  Room('kitchen', '厨房', Color(0xffffefd6), Icons.kitchen, [
    Bin('餐具架', Icons.restaurant, Color(0xffffdcab), [
      ('勺子', Icons.restaurant_menu),
      ('碗', Icons.ramen_dining),
      ('盘子', Icons.dinner_dining),
      ('杯子', Icons.local_cafe),
    ]),
    Bin('水果篮', Icons.shopping_basket, Color(0xffceeab5), [
      ('苹果', Icons.apple),
      ('葡萄', Icons.bubble_chart),
      ('橙子', Icons.circle),
      ('草莓', Icons.favorite),
    ]),
    Bin('锅具柜', Icons.countertops, Color(0xffc8e7ff), [
      ('炒锅', Icons.soup_kitchen),
      ('锅盖', Icons.room_service),
      ('烤盘', Icons.bakery_dining),
      ('水壶', Icons.coffee_maker),
    ]),
  ]),
  Room('study', '书房', Color(0xffdff5f7), Icons.desk, [
    Bin('笔筒', Icons.edit, Color(0xffbde8ff), [
      ('铅笔', Icons.create),
      ('彩笔', Icons.brush),
      ('钢笔', Icons.draw),
      ('荧光笔', Icons.border_color),
    ]),
    Bin('书架', Icons.shelves, Color(0xffffe6ab), [
      ('图书', Icons.book),
      ('画册', Icons.photo_album),
      ('词典', Icons.translate),
      ('练习册', Icons.import_contacts),
    ]),
    Bin('文件盒', Icons.inventory_2, Color(0xffddcff8), [
      ('信封', Icons.mail),
      ('文件夹', Icons.folder),
      ('便签', Icons.sticky_note_2),
      ('资料袋', Icons.work_outline),
    ]),
  ]),
];

class Round {
  Round(this.room, this.slots, this.placed);

  factory Round.generate(Random random, {Room? previous}) {
    final choices = rooms.where((room) => room != previous).toList();
    final room = choices[random.nextInt(choices.length)];
    final pools = [
      for (final bin in room.bins)
        bin.items.map((item) => item.$1).toList()..shuffle(random),
    ];
    final selected = [for (final pool in pools) pool.removeLast()];
    final remaining = pools.expand((pool) => pool).toList()..shuffle(random);
    final count = minItems + random.nextInt(maxItems - minItems + 1);
    selected.addAll(remaining.take(count - selected.length));
    return Round(
      room,
      <String?>[...selected, ...List<String?>.filled(slotCount - count, null)]
        ..shuffle(random),
      {},
    );
  }

  static Round? decode(Object? json) {
    if (json is! Map || json['schemaVersion'] != 1) return null;
    final room = rooms.where((room) => room.id == json['room']).firstOrNull;
    final slots = json['slots'];
    final placed = json['placed'];
    if (room == null ||
        slots is! List ||
        slots.length != slotCount ||
        placed is! Map)
      return null;
    final names = <String>{};
    for (final item in slots) {
      if (item == null) continue;
      if (item is! String ||
          !names.add(item) ||
          !room.bins.any((bin) => bin.items.any((entry) => entry.$1 == item)))
        return null;
    }
    if (names.length < minItems || names.length > maxItems) return null;
    final restored = <String, int>{};
    for (final entry in placed.entries) {
      final item = entry.key;
      final bin = entry.value;
      if (item is! String ||
          !names.contains(item) ||
          bin is! int ||
          bin < 0 ||
          bin >= room.bins.length ||
          !room.accepts(item, bin))
        return null;
      restored[item] = bin;
    }
    return Round(room, slots.cast<String?>().toList(), restored);
  }

  final Room room;
  final List<String?> slots;
  final Map<String, int> placed;
  int get total => slots.whereType<String>().length;
  bool get complete => placed.length == total;

  Map<String, Object> toJson() => {
    'schemaVersion': 1,
    'room': room.id,
    'slots': slots,
    'placed': placed,
  };
}

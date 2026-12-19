import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'rules.dart';
import 'shop_catalog.dart';

class TidyBackButton extends StatelessWidget {
  const TidyBackButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.home = false,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final bool home;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    excludeFromSemantics: true,
    child: FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xffffd66e),
        foregroundColor: const Color(0xff51324c),
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        side: const BorderSide(color: Color(0xffad6426), width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
      ),
      icon: Icon(
        home ? Icons.home_rounded : Icons.arrow_back_rounded,
        size: 24,
      ),
      label: Text(tooltip),
    ),
  );
}

class RoomArt extends StatelessWidget {
  const RoomArt({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(600, 440), painter: _RoomPainter());
}

class PersonalRoomArt extends StatelessWidget {
  const PersonalRoomArt({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(
    size: Size(600, 440),
    painter: _RoomPainter(_RoomKind.personal),
  );
}

class KitchenArt extends StatelessWidget {
  const KitchenArt({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(
    size: Size(600, 440),
    painter: _RoomPainter(_RoomKind.kitchen),
  );
}

class StudyArt extends StatelessWidget {
  const StudyArt({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(
    size: Size(600, 440),
    painter: _RoomPainter(_RoomKind.study),
  );
}

class CompanionArt extends StatelessWidget {
  const CompanionArt({
    super.key,
    required this.character,
    required this.outfit,
  });

  final TaskCharacter character;
  final Map<WearableSlot, String> outfit;

  @override
  Widget build(BuildContext context) {
    final (size, base, clip, scarf) = switch (character) {
      TaskCharacter.cat => (
        const Size(80, 64),
        const CatArt(),
        const Offset(46, 17),
        const Offset(38, 48),
      ),
      TaskCharacter.bear => (
        const Size(98, 76),
        const _PicnicBear(),
        const Offset(72, 17),
        const Offset(50, 62),
      ),
      TaskCharacter.rabbit => (
        const Size(80, 64),
        const _TaskRabbit(),
        const Offset(51, 23),
        const Offset(40, 54),
      ),
    };
    return FittedBox(
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            base,
            for (final id in outfit.values)
              if (shopGoods[id]?.wearable?.art case final art?)
                CustomPaint(
                  key: ValueKey('tidy-worn-${art.name}'),
                  painter: _WearablePainter(
                    art,
                    art == WearableArt.starClip ? clip : scarf,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class PersonalAvatarArt extends StatelessWidget {
  const PersonalAvatarArt({super.key, this.outfit = const {}});

  final Map<WearableSlot, String> outfit;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox(
      width: 100,
      height: 172,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _PersonalAvatarPainter()),
          for (final id in outfit.values)
            if (shopGoods[id]?.wearable?.art case final art?)
              CustomPaint(
                key: ValueKey('tidy-worn-${art.name}'),
                painter: _WearablePainter(
                  art,
                  art == WearableArt.starClip
                      ? const Offset(69, 29)
                      : const Offset(50, 78),
                ),
              ),
        ],
      ),
    ),
  );
}

class _PersonalAvatarPainter extends CustomPainter {
  const _PersonalAvatarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final a = _Art(canvas);
    const hair = Color(0xff65384f);
    const highlight = Color(0xff8f5270);
    const skin = Color(0xffffd3b5);
    const dress = Color(0xffe392a7);
    const hem = Color(0xff9f5379);
    a.oval(const Rect.fromLTWH(15, 156, 70, 14), const Color(0x35594368));
    a.rounded(const Rect.fromLTWH(20, 12, 60, 80), 29, hair);
    for (final x in [37.0, 54.0]) {
      a.rounded(Rect.fromLTWH(x, 127, 10, 29), 5, skin, edge: hair);
      a.rounded(Rect.fromLTWH(x - 3, 150, 16, 10), 5, hem, edge: hair);
    }
    a.rounded(const Rect.fromLTWH(43, 66, 14, 19), 5, skin, edge: hair);
    for (final side in [-1.0, 1.0]) {
      final shoulder = 50 + side * 16;
      final hand = 50 + side * 25;
      a.line(shoulder, 90, hand, 115, hair, 11);
      a.line(shoulder, 90, hand, 115, skin, 8);
      a.dot(shoulder, 89, 8, dress);
    }
    a.shape(
      Path()
        ..moveTo(38, 79)
        ..quadraticBezierTo(50, 86, 62, 79)
        ..quadraticBezierTo(66, 91, 60, 105)
        ..lineTo(72, 132)
        ..quadraticBezierTo(50, 141, 28, 132)
        ..lineTo(40, 105)
        ..quadraticBezierTo(34, 91, 38, 79)
        ..close(),
      dress,
      edge: hem,
    );
    a.line(41, 105, 59, 105, hem, 2);
    a.shape(
      Path()
        ..moveTo(33, 127)
        ..quadraticBezierTo(50, 133, 67, 127)
        ..lineTo(68, 130)
        ..quadraticBezierTo(50, 137, 32, 130)
        ..close(),
      const Color(0xffffc4cf),
    );
    a.dot(25, 51, 6, skin);
    a.dot(75, 51, 6, skin);
    a.rounded(const Rect.fromLTWH(25, 22, 50, 51), 24, skin, edge: hair);
    a.shape(
      Path()
        ..moveTo(23, 44)
        ..cubicTo(20, 20, 35, 12, 50, 12)
        ..cubicTo(70, 12, 80, 23, 77, 46)
        ..quadraticBezierTo(64, 42, 57, 27)
        ..quadraticBezierTo(43, 42, 23, 44)
        ..close(),
      hair,
    );
    canvas.drawPath(
      Path()
        ..moveTo(28, 35)
        ..quadraticBezierTo(33, 21, 48, 20),
      a.stroke(highlight, 3),
    );
    for (final x in [40.0, 60.0]) {
      a.oval(Rect.fromCenter(center: Offset(x, 49), width: 5, height: 8), hair);
      a.dot(x - 1, 47, 1, _white);
    }
    for (final x in [34.0, 66.0]) {
      a.oval(
        Rect.fromCenter(center: Offset(x, 57), width: 8, height: 4),
        const Color(0xffef9a9c),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(46, 59)
        ..quadraticBezierTo(50, 65, 54, 59),
      a.stroke(hair, 1.6),
    );
  }

  @override
  bool shouldRepaint(covariant _PersonalAvatarPainter oldDelegate) => false;
}

class WearableItemArt extends StatelessWidget {
  const WearableItemArt({super.key, required this.art});

  final WearableArt art;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: CustomPaint(
      size: const Size(42, 30),
      painter: _WearablePainter(art, const Offset(19, 14)),
    ),
  );
}

class _WearablePainter extends CustomPainter {
  const _WearablePainter(this.art, this.anchor);

  final WearableArt art;
  final Offset anchor;

  @override
  void paint(Canvas canvas, Size size) {
    final a = _Art(canvas);
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    switch (art) {
      case WearableArt.starClip:
        a.line(-10, 4, 4, -1, _ink, 3.6);
        a.line(-10, 4, 4, -1, _pink, 1.8);
        a.star(2, 0, 7.5, _yellow, edge: _ink);
        a.dot(1, -1, 1.4, _white);
      case WearableArt.blueScarf:
        const seam = Color(0xff27598e);
        a.polygon(
          const [
            Offset(7, 0),
            Offset(15, 1),
            Offset(19, 9),
            Offset(14, 7),
            Offset(12, 10),
          ],
          const Color(0xff448bc5),
          edge: seam,
        );
        a.shape(
          Path()
            ..moveTo(-13, 0)
            ..quadraticBezierTo(0, 5, 13, -1)
            ..lineTo(12, 5)
            ..quadraticBezierTo(5, 6, 1, 10)
            ..quadraticBezierTo(-5, 8, -13, 5)
            ..close(),
          _blue,
          edge: seam,
        );
        for (final x in [-8.0, -3.0, 2.0, 7.0]) {
          a.dot(x, x < 4 ? 5 : 3.5, 1.1, _white);
        }
        a.dot(12, 2, 2.3, const Color(0xff448bc5));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WearablePainter oldDelegate) =>
      art != oldDelegate.art || anchor != oldDelegate.anchor;
}

class _PicnicBear extends StatelessWidget {
  const _PicnicBear();

  @override
  Widget build(BuildContext context) => const Stack(
    alignment: Alignment.center,
    children: [
      Positioned(
        left: 8,
        top: 2,
        child: CircleAvatar(radius: 15, backgroundColor: Color(0xffbd7e50)),
      ),
      Positioned(
        right: 8,
        top: 2,
        child: CircleAvatar(radius: 15, backgroundColor: Color(0xffbd7e50)),
      ),
      Positioned(
        bottom: 0,
        child: CircleAvatar(radius: 35, backgroundColor: Color(0xffd69b68)),
      ),
      Positioned(
        bottom: 7,
        child: CircleAvatar(
          radius: 15,
          backgroundColor: Color(0xffffdfb4),
          child: Icon(Icons.favorite, size: 13, color: Color(0xff613e35)),
        ),
      ),
      Positioned(
        left: 33,
        top: 33,
        child: CircleAvatar(radius: 3, backgroundColor: Color(0xff613e35)),
      ),
      Positioned(
        right: 33,
        top: 33,
        child: CircleAvatar(radius: 3, backgroundColor: Color(0xff613e35)),
      ),
    ],
  );
}

class _TaskRabbit extends StatelessWidget {
  const _TaskRabbit();

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      for (final left in [22.0, 44.0])
        Positioned(
          left: left,
          top: 1,
          width: 14,
          height: 31,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xffffc4d9),
              border: Border.all(color: const Color(0xfff9ebff), width: 3),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      const Positioned(
        bottom: 1,
        child: CircleAvatar(radius: 22, backgroundColor: Color(0xfff9ebff)),
      ),
      for (final left in [30.0, 45.0])
        Positioned(
          left: left,
          top: 36,
          child: const CircleAvatar(
            radius: 2.5,
            backgroundColor: Color(0xff51324c),
          ),
        ),
      const Positioned(
        bottom: 12,
        child: Icon(Icons.favorite, size: 10, color: Color(0xffbd5f86)),
      ),
    ],
  );
}

class CatArt extends StatelessWidget {
  const CatArt({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(80, 64), painter: _CatPainter());
}

class _CatPainter extends CustomPainter {
  const _CatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 80, size.height / 64);
    final a = _Art(canvas);
    const fur = Color(0xffffb769);
    const stripe = Color(0xffb86d3f);
    a.shape(
      Path()
        ..moveTo(57, 49)
        ..quadraticBezierTo(76, 44, 72, 30)
        ..quadraticBezierTo(78, 24, 79, 33)
        ..quadraticBezierTo(83, 48, 59, 55)
        ..close(),
      fur,
      edge: _ink,
    );
    a.rounded(const Rect.fromLTWH(23, 36, 43, 24), 12, fur, edge: _ink);
    a.polygon(
      const [Offset(9, 30), Offset(11, 7), Offset(28, 20)],
      fur,
      edge: _ink,
    );
    a.polygon(
      const [Offset(35, 20), Offset(52, 7), Offset(54, 32)],
      fur,
      edge: _ink,
    );
    a.polygon(const [Offset(13, 23), Offset(14, 13), Offset(22, 21)], _pink);
    a.polygon(const [Offset(42, 21), Offset(50, 13), Offset(51, 23)], _pink);
    a.rounded(const Rect.fromLTWH(7, 18, 48, 36), 18, fur, edge: _ink);
    a.oval(const Rect.fromLTWH(20, 35, 23, 16), _cream);
    a.line(29, 20, 30, 25, stripe, 2);
    a.line(34, 20, 33, 25, stripe, 2);
    a.dot(21, 32, 2.4, _ink);
    a.dot(42, 32, 2.4, _ink);
    a.dot(31, 39, 2.5, _pink);
    a.line(12, 39, 18, 40, _ink, 1);
    a.line(45, 40, 51, 39, _ink, 1);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CatPainter oldDelegate) => false;
}

class ItemArt extends StatelessWidget {
  const ItemArt({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(52, 48), painter: _ItemPainter(id));
}

const _cream = Color(0xFFFFF4D7);
const _white = Color(0xFFFFFCF5);
const _ink = Color(0xFF3D4059);
const _pink = Color(0xFFFF8795);
const _yellow = Color(0xFFFFCF68);
const _mint = Color(0xFF79DABD);
const _blue = Color(0xFF77C9ED);
const _violet = Color(0xFFA998EB);

class _Art {
  _Art(this.canvas);

  final Canvas canvas;

  Paint fill(Color color) => Paint()..color = color;

  Paint stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  void box(Rect rect, Color color) => canvas.drawRect(rect, fill(color));

  void gradient(Rect rect, Color top, Color bottom, {double radius = 0}) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );
  }

  void rounded(Rect rect, double radius, Color color, {Color? edge}) {
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(shape, fill(color));
    if (edge != null) canvas.drawRRect(shape, stroke(edge, 1.3));
  }

  void oval(Rect rect, Color color) => canvas.drawOval(rect, fill(color));

  void dot(double x, double y, double r, Color color) =>
      canvas.drawCircle(Offset(x, y), r, fill(color));

  void line(double x, double y, double x2, double y2, Color color, double w) =>
      canvas.drawLine(Offset(x, y), Offset(x2, y2), stroke(color, w));

  void shape(Path path, Color color, {Color? edge}) {
    canvas.drawPath(path, fill(color));
    if (edge != null) canvas.drawPath(path, stroke(edge, 1.4));
  }

  void polygon(List<Offset> points, Color color, {Color? edge}) =>
      shape(Path()..addPolygon(points, true), color, edge: edge);

  void star(double x, double y, double radius, Color color, {Color? edge}) {
    polygon(
      List.generate(10, (i) {
        final theta = i * math.pi / 5 - math.pi / 2;
        final r = i.isEven ? radius : radius * .46;
        return Offset(x + math.cos(theta) * r, y + math.sin(theta) * r);
      }),
      color,
      edge: edge,
    );
  }
}

enum _RoomKind { bedroom, kitchen, study, personal }

class _RoomPainter extends CustomPainter {
  const _RoomPainter([this.kind = _RoomKind.bedroom]);

  final _RoomKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 600, size.height / 440);
    final a = _Art(canvas);
    if (kind != _RoomKind.personal) _background(a);
    switch (kind) {
      case _RoomKind.bedroom:
        _enlarge(a, leftFurniture, () => _bookshelf(a));
        _enlarge(a, middleFurniture, () => _wardrobe(a));
        _enlarge(a, rightFurniture, () => _toyChest(a));
      case _RoomKind.kitchen:
        _enlarge(a, leftFurniture, () => _dishRack(a));
        _enlarge(a, middleFurniture, () => _produceRack(a));
        _enlarge(a, rightFurniture, () => _cookwareCabinet(a));
      case _RoomKind.study:
        _enlarge(a, leftFurniture, () => _bookshelf(a, stationery: true));
        _enlarge(a, middleFurniture, () => _wardrobe(a, books: true));
        _enlarge(a, rightFurniture, () => _documentBox(a));
      case _RoomKind.personal:
        _personalBedroom(a);
    }
    canvas.restore();
  }

  void _personalBedroom(_Art a) {
    const lilac = Color(0xffc5b2df);
    const floorSeam = Color(0x4264527e);
    a.gradient(
      const Rect.fromLTRB(0, 0, 600, 270),
      const Color(0xfff4ecff),
      const Color(0xffd9c9ef),
    );
    for (var x = 28.0; x < 600; x += 44) {
      a.line(x, 0, x, 258, const Color(0x23a486c8), 2);
      for (final y in [32.0, 98.0, 164.0, 230.0]) {
        a.dot(x + 22, y, 1.7, const Color(0x37967cb8));
      }
    }
    a.box(const Rect.fromLTRB(0, 256, 600, 272), const Color(0xfff7f0ff));
    a.line(0, 257, 600, 257, lilac, 2);
    a.gradient(
      const Rect.fromLTRB(0, 272, 600, 440),
      const Color(0xff9585a8),
      const Color(0xffb4a4bf),
    );
    for (final y in [294.0, 327.0, 371.0, 423.0]) {
      a.line(0, y, 600, y, floorSeam, 1);
    }
    for (var i = -4; i <= 4; i++) {
      a.line(300.0 + i * 51, 272, 300.0 + i * 109, 440, floorSeam, 1);
    }
    a.oval(const Rect.fromLTRB(312, 341, 568, 430), const Color(0xffa291b0));
    a.oval(const Rect.fromLTRB(312, 336, 568, 421), const Color(0xffcf91aa));
    a.oval(const Rect.fromLTRB(323, 341, 557, 416), const Color(0xfff2bfce));
    a.rounded(const Rect.fromLTWH(345, 39, 140, 126), 18, lilac);
    a.rounded(const Rect.fromLTWH(351, 43, 128, 118), 15, _white);
    a.gradient(
      const Rect.fromLTWH(358, 50, 114, 103),
      const Color(0xffa4bcea),
      const Color(0xffffdcdf),
      radius: 10,
    );
    a.dot(439, 77, 13, const Color(0xffffefca));
    a.dot(446, 72, 12, const Color(0xffb2c3e8));
    a.star(390, 72, 5, _white);
    a.star(408, 102, 4, _white);
    a.line(415, 45, 415, 156, _white, 4);
    a.line(355, 113, 474, 113, _white, 4);
    a.rounded(const Rect.fromLTWH(340, 153, 150, 11), 5, _white);

    a.canvas.save();
    a.canvas.translate(-105, 6);
    _bed(a);
    a.canvas.restore();
  }

  void _bed(_Art a) {
    const frame = Color(0xffa25542);
    const blanket = Color(0xff8ec8e9);
    const trim = Color(0xff528ab7);
    a.oval(const Rect.fromLTRB(185, 270, 423, 304), const Color(0x35995a56));
    a.rounded(const Rect.fromLTRB(198, 144, 227, 289), 12, frame);
    a.rounded(const Rect.fromLTRB(215, 193, 414, 276), 15, frame);
    a.rounded(const Rect.fromLTRB(224, 197, 408, 239), 13, _white);
    a.rounded(
      const Rect.fromLTRB(229, 184, 285, 222),
      12,
      const Color(0xffffecbd),
      edge: frame,
    );
    a.rounded(const Rect.fromLTRB(282, 202, 408, 260), 12, blanket, edge: trim);
    a.line(296, 221, 396, 221, trim, 2);
    for (final x in [311.0, 344.0, 377.0]) {
      a.star(x, 240, 7, _white);
    }
    a.rounded(const Rect.fromLTRB(397, 217, 419, 289), 9, frame);
  }

  void _enlarge(_Art a, FurnitureGeometry geometry, VoidCallback draw) {
    a.canvas.save();
    a.canvas.translate(geometry.pivot.dx, geometry.pivot.dy);
    a.canvas.scale(geometry.sx, geometry.sy);
    a.canvas.translate(-geometry.pivot.dx, -geometry.pivot.dy);
    draw();
    a.canvas.restore();
  }

  void _background(_Art a) {
    a.gradient(
      const Rect.fromLTWH(0, 0, 600, 280),
      const Color(0xFFFFF1D8),
      const Color(0xFFFFDFBC),
    );
    for (var row = 0; row < 8; row++) {
      for (var col = 0; col < 16; col++) {
        a.dot(
          8.0 + col * 39 + (row.isOdd ? 19 : 0),
          12.0 + row * 34,
          1.5,
          const Color(0x39D78B7D),
        );
      }
    }
    a.box(const Rect.fromLTRB(0, 252, 600, 269), const Color(0xFFFFEBD1));
    a.line(0, 253, 600, 253, const Color(0xFFFFF7E8), 3);
    a.gradient(
      const Rect.fromLTRB(0, 269, 600, 440),
      const Color(0xFFE9AE80),
      const Color(0xFFF7CA9A),
    );
    for (final y in [289.0, 319.0, 357.0, 403.0]) {
      a.line(0, y, 600, y, const Color(0x38A95D4C), 1);
      a.line(0, y + 1.5, 600, y + 1.5, const Color(0x40FFE2B6), 1);
    }
    for (var i = -3; i <= 3; i++) {
      a.line(
        300.0 + i * 49,
        269,
        300.0 + i * 129,
        440,
        const Color(0x26A95D4C),
        1,
      );
    }
    a.oval(const Rect.fromLTRB(66, 299, 542, 436), const Color(0x21995A56));
    a.oval(const Rect.fromLTRB(65, 293, 539, 430), const Color(0xFF5AAEA5));
    a.oval(const Rect.fromLTRB(76, 299, 528, 424), const Color(0xFFABDDC9));
    a.oval(const Rect.fromLTRB(85, 305, 519, 418), const Color(0xFFD2EBDC));
    for (var i = 0; i < 40; i++) {
      final t = i * math.pi / 20;
      a.dot(302 + math.cos(t) * 218, 361.5 + math.sin(t) * 59, 1.6, _white);
    }
    _window(a);
    _bunting(a);
  }

  void _window(_Art a) {
    a.rounded(
      const Rect.fromLTRB(435, 29, 558, 135),
      16,
      const Color(0x23A66D62),
    );
    a.rounded(
      const Rect.fromLTRB(431, 24, 554, 129),
      16,
      _white,
      edge: const Color(0xFFE8B294),
    );
    const glass = Rect.fromLTRB(440, 32, 545, 119);
    a.canvas.save();
    a.canvas.clipRRect(
      RRect.fromRectAndRadius(glass, const Radius.circular(9)),
    );
    a.gradient(glass, const Color(0xFF8FD6F1), const Color(0xFFD6F4F3));
    a.dot(521, 53, 12, _yellow);
    a.oval(const Rect.fromLTRB(431, 75, 475, 88), _white);
    a.dot(450, 74, 8, _white);
    a.oval(const Rect.fromLTRB(490, 87, 530, 97), _white);
    a.dot(509, 86, 7, _white);
    a.oval(const Rect.fromLTRB(421, 102, 503, 146), _mint);
    a.oval(const Rect.fromLTRB(480, 102, 567, 147), const Color(0xFF8BCB9E));
    a.canvas.restore();
    a.line(492, 33, 492, 118, _white, 5);
    a.line(440, 77, 545, 77, _white, 5);
    a.rounded(
      const Rect.fromLTRB(426, 119, 559, 130),
      5,
      _cream,
      edge: const Color(0xFFE8B294),
    );
  }

  void _bunting(_Art a) {
    a.canvas.drawPath(
      Path()
        ..moveTo(38, 29)
        ..quadraticBezierTo(202, 100, 388, 29),
      a.stroke(const Color(0xFFBB816B), 1.8),
    );
    const colors = [_pink, _yellow, _mint, _blue, _violet, _pink, _yellow];
    for (var i = 0; i < colors.length; i++) {
      final t = .08 + i * .14;
      final x = 38 + 328 * t + 22 * t * t;
      final y = 29 + 142 * t * (1 - t);
      final tilt = 5 - i * 1.6;
      a.polygon([
        Offset(x - 11, y - tilt),
        Offset(x + 11, y + tilt),
        Offset(x + tilt, y + 23),
      ], colors[i]);
      a.dot(x, y + 7, 1.7, _white);
    }
    a.star(405, 101, 8, _yellow);
    a.star(404, 126, 4, _pink);
  }

  void _opening(_Art a, Rect rect, Color top, Color bottom, Color shelf) {
    a.gradient(rect, top, bottom);
    a.polygon([
      rect.bottomLeft,
      rect.bottomLeft.translate(13, -9),
      rect.bottomRight.translate(-13, -9),
      rect.bottomRight,
    ], shelf);
    a.polygon([
      rect.topLeft,
      rect.topLeft.translate(13, 6),
      rect.bottomLeft.translate(13, -9),
      rect.bottomLeft,
    ], const Color(0x24964B50));
    a.polygon([
      rect.topRight,
      rect.topRight.translate(-13, 6),
      rect.bottomRight.translate(-13, -9),
      rect.bottomRight,
    ], const Color(0x30FFF3D9));
    a.box(
      Rect.fromLTWH(rect.left, rect.top, rect.width, 3),
      const Color(0x24964B50),
    );
  }

  void _bookshelf(_Art a, {bool stationery = false}) {
    const edge = Color(0xFFAD6C54);
    a.oval(const Rect.fromLTRB(17, 248, 192, 273), const Color(0x29A65E50));
    for (final x in [31.0, 163.0]) {
      a.rounded(Rect.fromLTWH(x, 239, 15, 23), 4, edge);
    }
    a.rounded(const Rect.fromLTRB(23, 98, 187, 249), 12, edge);
    a.gradient(
      const Rect.fromLTRB(25, 100, 185, 247),
      const Color(0xFFFFD590),
      const Color(0xFFECA970),
      radius: 10,
    );
    a.rounded(
      const Rect.fromLTRB(21, 97, 189, 110),
      6,
      const Color(0xFFF8BE7C),
      edge: edge,
    );
    a.line(30, 100, 179, 100, _cream, 2);
    for (final rect in [bookTop, bookBottom]) {
      a.box(rect.inflate(1.5), edge);
      _opening(
        a,
        rect,
        const Color(0xFFC58964),
        const Color(0xFFE0AA76),
        const Color(0xFFF9CB89),
      );
    }
    if (stationery) {
      _sample(a, 'pencil', 56, 148, .72);
      _sample(a, 'marker', 76, 148, .72);
      _sample(a, 'brush', 129, 215, .72);
      _sample(a, 'ruler', 151, 215, .72);
    } else {
      _bookSpine(a, 52, 148, 9, 24, const Color(0xFF879C8A));
      _bookSpine(a, 62, 148, 11, 20, const Color(0xFFB7837E));
      _bookSpine(a, 74, 148, 8, 26, const Color(0xFF8C8DA5));
      _bookSpine(a, 132, 215, 11, 22, const Color(0xFF8E929F));
      _bookSpine(a, 144, 215, 9, 27, const Color(0xFFB7996C));
    }
    a.rounded(
      const Rect.fromLTRB(40, 160, 170, 174),
      4,
      const Color(0xFFFFD89E),
    );
    a.rounded(
      const Rect.fromLTRB(40, 230, 170, 241),
      4,
      const Color(0xFFFFD89E),
    );
    for (final x in [48.0, 162.0]) {
      a.dot(x, 167, 1.6, edge);
      a.dot(x, 235, 1.6, edge);
    }
    a.star(105, 167, 5, _white);
  }

  void _bookSpine(
    _Art a,
    double x,
    double bottom,
    double width,
    double height,
    Color color,
  ) {
    final top = bottom - height;
    const band = Color(0x70FFF4D7);
    a.rounded(Rect.fromLTWH(x, top, width, height), 1.5, color);
    a.line(x + 2, top + 5, x + width - 2, top + 5, band, 1.2);
    a.line(x + 2, bottom - 4, x + width - 2, bottom - 4, band, 1.2);
  }

  void _wardrobe(_Art a, {bool books = false}) {
    const edge = Color(0xFF467F7D);
    a.oval(const Rect.fromLTRB(193, 247, 395, 275), const Color(0x29A65E50));
    for (final x in [212.0, 362.0]) {
      a.rounded(Rect.fromLTWH(x, 245, 14, 19), 4, edge);
    }
    a.rounded(const Rect.fromLTRB(208, 93, 380, 254), 13, edge);
    a.gradient(
      const Rect.fromLTRB(210, 95, 378, 252),
      const Color(0xFFABDECC),
      const Color(0xFF69B3AB),
      radius: 11,
    );
    for (final rect in [wardrobeTop, wardrobeBottom]) {
      a.box(rect.inflate(1.5), edge);
      _opening(
        a,
        rect,
        const Color(0xFF588A8D),
        const Color(0xFF7BADAA),
        const Color(0xFFA2D2BE),
      );
    }
    if (books) {
      _sample(a, 'workbook', 249, 153, .72);
      _sample(a, 'atlas', 277, 153, .76);
      _sample(a, 'magazine', 312, 219, .76);
      _sample(a, 'notebook', 342, 219, .72);
    } else {
      a.line(234, 123, 354, 123, const Color(0xFFDBEBCC), 2);
      _hangingClothes(a);
    }
    a.rounded(
      const Rect.fromLTRB(222, 232, 366, 246),
      4,
      const Color(0xFF9ED2BD),
      edge: edge,
    );
    a.rounded(const Rect.fromLTRB(285, 236, 303, 242), 3, _cream);
    a.rounded(
      const Rect.fromLTRB(204, 92, 384, 108),
      7,
      const Color(0xFFA4DBCC),
      edge: edge,
    );
    a.line(220, 96, 368, 96, const Color(0xFFD9F0DE), 2);
  }

  void _hangingClothes(_Art a) {
    const hanger = Color(0xFFCED9C0);
    for (final x in [250.0, 332.0]) {
      a.canvas.save();
      a.canvas.translate(x, 123);
      a.canvas.drawPath(
        Path()
          ..moveTo(0, 6)
          ..lineTo(0, 4)
          ..quadraticBezierTo(5, 1, 1, 0)
          ..quadraticBezierTo(-2, -1, -2, 2)
          ..moveTo(-9, 11)
          ..lineTo(0, 6)
          ..lineTo(9, 11),
        a.stroke(hanger, 1.2),
      );
      final shirt = x < 300;
      a.polygon([
        const Offset(-5, 9),
        const Offset(0, 12),
        const Offset(5, 9),
        Offset(shirt ? 13 : 10, shirt ? 14 : 11),
        Offset(shirt ? 10 : 7, shirt ? 20 : 17),
        const Offset(5, 17),
        Offset(shirt ? 7 : 11, 29),
        Offset(shirt ? -7 : -11, 29),
        const Offset(-5, 17),
        Offset(shirt ? -10 : -7, shirt ? 20 : 17),
        Offset(shirt ? -13 : -10, shirt ? 14 : 11),
      ], shirt ? const Color(0xFFC4A28C) : const Color(0xFF9BA1BD));
      if (shirt) {
        a.line(-5, 24, 5, 24, const Color(0x70FFF4D7), 1.2);
      } else {
        a.line(-5, 19, 5, 19, const Color(0x70FFF4D7), 1.2);
      }
      a.canvas.restore();
    }
  }

  void _toyChest(_Art a) {
    const edge = Color(0xFF986179);
    a.oval(const Rect.fromLTRB(409, 251, 581, 277), const Color(0x29A65E50));
    a.rounded(const Rect.fromLTRB(414, 185, 576, 266), 12, edge);
    a.gradient(
      const Rect.fromLTRB(416, 187, 574, 264),
      const Color(0xFFF3A7AC),
      const Color(0xFFE58796),
      radius: 10,
    );
    a.rounded(const Rect.fromLTRB(421, 153, 569, 195), 10, edge);
    a.gradient(
      const Rect.fromLTRB(423, 155, 567, 195),
      const Color(0xFFFFBDB6),
      const Color(0xFFDD879B),
      radius: 8,
    );
    a.rounded(
      const Rect.fromLTRB(431, 161, 559, 188),
      7,
      const Color(0xFFF4A6AB),
      edge: const Color(0xFFD48293),
    );
    a.star(495, 175, 9, _cream);
    a.dot(477, 175, 2.3, _cream);
    a.dot(513, 175, 2.3, _cream);
    a.rounded(
      const Rect.fromLTRB(415, 188, 575, 197),
      4,
      const Color(0xFFFFC4B7),
      edge: edge,
    );
    a.box(chest.inflate(1.5), edge);
    _opening(
      a,
      chest,
      const Color(0xFFA96079),
      const Color(0xFFC67D91),
      const Color(0xFFEB9EA7),
    );
    chestToys(a);
    a.rounded(
      const Rect.fromLTRB(420, 252, 570, 262),
      4,
      const Color(0xFFF9B2B4),
    );
    a.rounded(const Rect.fromLTRB(484, 254, 506, 259), 2.5, edge);
  }

  void chestToys(_Art a) {
    const fur = Color(0xFFBD957D);
    const muzzle = Color(0xFFD8B69A);
    const face = Color(0xFF79595B);
    a.oval(const Rect.fromLTRB(440, 222, 468, 243), fur);
    a.dot(446, 213, 4.5, fur);
    a.dot(462, 213, 4.5, fur);
    a.dot(446, 213, 2.3, muzzle);
    a.dot(462, 213, 2.3, muzzle);
    a.oval(const Rect.fromLTRB(442, 212, 466, 232), fur);
    a.oval(const Rect.fromLTRB(449, 222, 459, 229), muzzle);
    a.dot(449, 220, 1, face);
    a.dot(459, 220, 1, face);
    a.dot(454, 224, 1.4, face);
    a.rounded(
      const Rect.fromLTRB(525, 228, 541, 243),
      2,
      const Color(0xFF829C99),
    );
    a.rounded(
      const Rect.fromLTRB(541, 231, 552, 243),
      2,
      const Color(0xFFB99A73),
    );
    a.polygon(const [
      Offset(524, 228),
      Offset(533, 218),
      Offset(542, 228),
    ], const Color(0xFF9C90AA));
    a.dot(533, 235, 2, const Color(0x80FFF4D7));
  }

  void _dishRack(_Art a) {
    const edge = Color(0xFF537E94);
    a.oval(const Rect.fromLTRB(17, 248, 192, 273), const Color(0x29A65E50));
    for (final x in [31.0, 163.0]) {
      a.rounded(Rect.fromLTWH(x, 239, 15, 23), 4, edge);
    }
    a.rounded(const Rect.fromLTRB(23, 98, 187, 249), 12, edge);
    a.gradient(
      const Rect.fromLTRB(25, 100, 185, 247),
      const Color(0xFFC6EDF2),
      const Color(0xFF86BDCF),
      radius: 10,
    );
    a.rounded(const Rect.fromLTRB(21, 96, 189, 109), 6, _white, edge: edge);
    for (final rect in [bookTop, bookBottom]) {
      a.box(rect.inflate(1.5), edge);
      _opening(
        a,
        rect,
        const Color(0xFF6892A6),
        const Color(0xFF9DC7D1),
        const Color(0xFFCCE7E6),
      );
    }
    for (var i = 0; i < 5; i++) {
      final x = 46.0 + i * 24;
      a.line(x, 150, x + 10, 150, _white, 1.3);
      a.line(x, 217, x + 10, 217, _white, 1.3);
    }
    _sample(a, 'plate', 62, 148, .66);
    _sample(a, 'plate', 77, 149, .6);
    _sample(a, 'cup', 142, 216, .72);
    a.rounded(const Rect.fromLTRB(42, 232, 168, 240), 4, _white, edge: edge);
    a.dot(48, 236, 1.6, edge);
    a.dot(162, 236, 1.6, edge);
  }

  void _produceRack(_Art a) {
    const edge = Color(0xFF937052);
    a.oval(const Rect.fromLTRB(193, 247, 395, 275), const Color(0x29A65E50));
    for (final x in [211.0, 363.0]) {
      a.rounded(Rect.fromLTWH(x, 96, 14, 167), 5, edge);
      a.line(x + 4, 112, x + 4, 254, const Color(0xFFFFD79D), 2);
    }
    a.rounded(
      const Rect.fromLTRB(204, 92, 384, 109),
      7,
      const Color(0xFFF2BB7D),
      edge: edge,
    );
    a.line(218, 96, 370, 96, _cream, 2);
    for (final rect in [wardrobeTop, wardrobeBottom]) {
      a.box(rect.inflate(1.5), edge);
      _opening(
        a,
        rect,
        const Color(0xFF9A765B),
        const Color(0xFFCBA077),
        const Color(0xFFFFD397),
      );
      if (rect == wardrobeTop) {
        _sample(a, 'apple', 250, 153, .67);
        _sample(a, 'pear', 270, 153, .72);
      } else {
        _sample(a, 'banana', 324, 219, .76);
        _sample(a, 'orange', 343, 219, .62);
      }
      final rim = Rect.fromLTRB(
        rect.left,
        rect.bottom - 7,
        rect.right,
        rect.bottom,
      );
      a.rounded(rim, 2.5, const Color(0xFFEEBD82), edge: edge);
      for (var i = 0; i < 16; i++) {
        final x = rim.left + 5 + i * 8;
        a.line(x, rim.top + 2, x + 2, rim.bottom - 2, _cream, 1.2);
      }
    }
  }

  void _cookwareCabinet(_Art a) {
    const edge = Color(0xFF537E76);
    a.oval(const Rect.fromLTRB(409, 251, 581, 277), const Color(0x29A65E50));
    for (final x in [426.0, 552.0]) {
      a.rounded(Rect.fromLTWH(x, 248, 13, 17), 4, edge);
    }
    a.rounded(const Rect.fromLTRB(414, 157, 576, 259), 12, edge);
    a.gradient(
      const Rect.fromLTRB(416, 159, 574, 257),
      const Color(0xFFBFE4C9),
      const Color(0xFF78B7A2),
      radius: 10,
    );
    a.rounded(const Rect.fromLTRB(411, 153, 579, 164), 5, _cream, edge: edge);
    for (final x in [425.0, 497.0]) {
      a.rounded(
        Rect.fromLTWH(x, 170, 68, 18),
        4,
        const Color(0xFFD3EDD4),
        edge: edge,
      );
      a.rounded(Rect.fromLTWH(x + 27, 176, 14, 3), 1.5, edge);
    }
    a.box(chest.inflate(1.5), edge);
    _opening(
      a,
      chest,
      const Color(0xFF5C8780),
      const Color(0xFF83B2A5),
      const Color(0xFFADDDC4),
    );
    _sample(a, 'pot', 456, 243, .83);
    _sample(a, 'kettle', 533, 243, .88);
  }

  void _documentBox(_Art a) {
    const edge = Color(0xFF786792);
    a.oval(const Rect.fromLTRB(409, 251, 581, 277), const Color(0x29A65E50));
    a.rounded(const Rect.fromLTRB(414, 173, 576, 265), 12, edge);
    a.gradient(
      const Rect.fromLTRB(416, 175, 574, 263),
      const Color(0xFFE0D5F6),
      const Color(0xFFADA0D6),
      radius: 10,
    );
    a.rounded(const Rect.fromLTRB(411, 168, 579, 185), 6, _violet, edge: edge);
    a.line(425, 173, 565, 173, _cream, 2);
    a.box(chest.inflate(1.5), edge);
    _opening(
      a,
      chest,
      const Color(0xFF82719E),
      const Color(0xFFA293BD),
      const Color(0xFFD8C9EB),
    );
    _sample(a, 'folder', 449, 243, .76);
    _sample(a, 'envelope', 470, 244, .62);
    _sample(a, 'document', 520, 243, .75);
    _sample(a, 'clipboard', 543, 243, .8);
    a.rounded(const Rect.fromLTRB(478, 252, 512, 262), 3, _cream, edge: edge);
    a.line(486, 257, 504, 257, edge, 1.2);
  }

  void _sample(_Art a, String id, double x, double bottom, double scale) {
    a.canvas.save();
    a.canvas.translate(x - 26 * scale, bottom - 42 * scale);
    a.canvas.scale(scale);
    if (kind == _RoomKind.study) {
      _studyItem(a, id);
    } else {
      _kitchenItem(a, id);
    }
    a.canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RoomPainter oldDelegate) =>
      kind != oldDelegate.kind;
}

void _kitchenItem(_Art a, String id) {
  const orange = Color(0xFFFFA64C);
  const leaf = Color(0xFF63AD78);
  const stem = Color(0xFF8D624F);
  const metal = Color(0xFFC8DCE7);
  switch (id) {
    case 'spoon':
      a.canvas.save();
      a.canvas.translate(26, 24);
      a.canvas.rotate(.48);
      a.rounded(const Rect.fromLTRB(-3.5, -5, 3.5, 19), 3, _blue, edge: _ink);
      a.shape(
        Path()..addOval(const Rect.fromLTRB(-9, -20, 9, 1)),
        metal,
        edge: _ink,
      );
      a.oval(const Rect.fromLTRB(-5, -16, 0, -8), _white);
      a.canvas.restore();
    case 'bowl':
      a.shape(
        Path()
          ..moveTo(6, 20)
          ..quadraticBezierTo(8, 41, 26, 41)
          ..quadraticBezierTo(44, 41, 46, 20)
          ..close(),
        _blue,
        edge: _ink,
      );
      a.shape(
        Path()..addOval(const Rect.fromLTRB(6, 13, 46, 27)),
        _white,
        edge: _ink,
      );
      a.oval(const Rect.fromLTRB(12, 17, 40, 23), metal);
      a.line(14, 30, 19, 34, _white, 1.6);
    case 'plate':
      a.shape(
        Path()..addOval(const Rect.fromLTRB(7, 6, 45, 42)),
        _white,
        edge: _ink,
      );
      a.oval(const Rect.fromLTRB(12, 11, 40, 37), _mint);
      a.oval(const Rect.fromLTRB(15, 14, 37, 34), _cream);
      a.star(26, 24, 5, _yellow);
    case 'cup':
      a.rounded(const Rect.fromLTRB(32, 17, 46, 31), 6, _pink, edge: _ink);
      a.rounded(const Rect.fromLTRB(35, 20, 42, 28), 3, _white, edge: _ink);
      a.shape(
        Path()
          ..moveTo(8, 13)
          ..lineTo(36, 13)
          ..lineTo(34, 34)
          ..quadraticBezierTo(33, 40, 27, 40)
          ..lineTo(17, 40)
          ..quadraticBezierTo(11, 40, 10, 34)
          ..close(),
        _pink,
        edge: _ink,
      );
      a.shape(
        Path()..addOval(const Rect.fromLTRB(8, 9, 36, 17)),
        _white,
        edge: _ink,
      );
      a.star(22, 27, 5, _cream);
    case 'apple':
      a.line(26, 16, 28, 7, stem, 2.4);
      a.oval(const Rect.fromLTRB(28, 6, 39, 12), leaf);
      a.shape(
        Path()
          ..moveTo(26, 16)
          ..cubicTo(8, 5, 3, 25, 14, 38)
          ..quadraticBezierTo(19, 44, 26, 40)
          ..quadraticBezierTo(33, 44, 38, 38)
          ..cubicTo(49, 25, 44, 5, 26, 16)
          ..close(),
        _pink,
        edge: _ink,
      );
      a.oval(const Rect.fromLTRB(14, 19, 20, 26), _white);
    case 'banana':
      a.shape(
        Path()
          ..moveTo(8, 18)
          ..quadraticBezierTo(19, 31, 37, 15)
          ..lineTo(39, 9)
          ..lineTo(44, 11)
          ..lineTo(43, 17)
          ..cubicTo(39, 42, 14, 44, 7, 25)
          ..quadraticBezierTo(4, 20, 8, 18)
          ..close(),
        _yellow,
        edge: _ink,
      );
      a.canvas.drawPath(
        Path()
          ..moveTo(12, 25)
          ..quadraticBezierTo(24, 34, 38, 21),
        a.stroke(_cream, 1.8),
      );
      a.line(40, 10, 43, 11, stem, 2);
    case 'orange':
      a.oval(const Rect.fromLTRB(24, 6, 37, 13), leaf);
      a.shape(
        Path()..addOval(const Rect.fromLTRB(9, 10, 43, 42)),
        orange,
        edge: _ink,
      );
      a.oval(const Rect.fromLTRB(15, 16, 22, 21), _cream);
      a.dot(34, 32, 1.2, _cream);
      a.dot(30, 36, 1, _cream);
      a.dot(36, 28, .9, _cream);
    case 'pear':
      a.line(26, 13, 29, 5, stem, 2.3);
      a.oval(const Rect.fromLTRB(29, 6, 39, 11), leaf);
      a.shape(
        Path()
          ..moveTo(26, 11)
          ..cubicTo(17, 11, 19, 20, 13, 26)
          ..cubicTo(6, 35, 14, 42, 26, 42)
          ..cubicTo(38, 42, 46, 35, 39, 26)
          ..cubicTo(33, 20, 35, 11, 26, 11)
          ..close(),
        const Color(0xFFB7D779),
        edge: _ink,
      );
      a.line(21, 23, 17, 29, _white, 1.7);
    case 'pan':
      a.line(32, 24, 47, 14, _ink, 7);
      a.line(36, 21, 46, 15, _violet, 3);
      a.shape(
        Path()..addOval(const Rect.fromLTRB(4, 17, 37, 39)),
        _violet,
        edge: _ink,
      );
      a.shape(Path()..addOval(const Rect.fromLTRB(4, 15, 37, 32)), _ink);
      a.oval(const Rect.fromLTRB(8, 18, 33, 29), const Color(0xFF68708C));
      a.line(11, 23, 16, 21, metal, 1.3);
    case 'pot':
      a.rounded(const Rect.fromLTRB(3, 21, 13, 28), 3, _mint, edge: _ink);
      a.rounded(const Rect.fromLTRB(39, 21, 49, 28), 3, _mint, edge: _ink);
      a.rounded(const Rect.fromLTRB(10, 16, 42, 41), 7, _mint, edge: _ink);
      _potLid(a, _mint);
      a.line(15, 26, 15, 32, _white, 1.7);
    case 'lid':
      a.canvas.save();
      a.canvas.translate(-3, 7);
      a.canvas.scale(1.12);
      _potLid(a, _blue);
      a.canvas.restore();
    case 'kettle':
      a.canvas.drawPath(
        Path()
          ..moveTo(16, 20)
          ..cubicTo(13, 3, 40, 2, 38, 22),
        a.stroke(_ink, 3.5),
      );
      a.shape(
        Path()
          ..moveTo(17, 35)
          ..quadraticBezierTo(9, 33, 5, 19)
          ..lineTo(12, 20)
          ..quadraticBezierTo(13, 26, 19, 26)
          ..close(),
        _yellow,
        edge: _ink,
      );
      a.rounded(const Rect.fromLTRB(14, 18, 46, 41), 10, _yellow, edge: _ink);
      a.rounded(const Rect.fromLTRB(20, 16, 40, 21), 2.5, orange, edge: _ink);
      a.rounded(const Rect.fromLTRB(27, 12, 33, 17), 2, _ink);
      a.line(20, 28, 22, 25, _white, 1.8);
  }
}

void _potLid(_Art a, Color color) {
  a.shape(
    Path()
      ..moveTo(8, 19)
      ..quadraticBezierTo(11, 10, 26, 10)
      ..quadraticBezierTo(41, 10, 44, 19)
      ..quadraticBezierTo(26, 27, 8, 19)
      ..close(),
    color,
    edge: _ink,
  );
  a.rounded(const Rect.fromLTRB(21, 6, 31, 11), 2.5, _ink);
  a.line(15, 17, 20, 15, _white, 1.5);
}

void _studyItem(_Art a, String id) {
  switch (id) {
    case 'pencil':
    case 'marker':
    case 'brush':
    case 'ruler':
      _stationery(a, id);
    case 'workbook':
      _ItemPainter._book(a, _yellow, id);
    case 'atlas':
      _ItemPainter._book(a, _blue, id);
    case 'magazine':
      _ItemPainter._book(a, _pink, id);
    case 'notebook':
      _ItemPainter._book(a, _violet, id);
    case 'envelope':
      a.rounded(const Rect.fromLTRB(5, 12, 47, 37), 4, _cream, edge: _ink);
      a.line(7, 35, 21, 24, _ink, 1.2);
      a.line(45, 35, 31, 24, _ink, 1.2);
      a.shape(
        Path()
          ..moveTo(7, 14)
          ..lineTo(23, 27)
          ..quadraticBezierTo(26, 29, 29, 27)
          ..lineTo(45, 14),
        _white,
        edge: _ink,
      );
      a.dot(26, 27, 3, _pink);
    case 'folder':
      a.polygon(
        const [
          Offset(6, 38),
          Offset(6, 10),
          Offset(21, 10),
          Offset(26, 16),
          Offset(44, 16),
          Offset(44, 38),
        ],
        _yellow,
        edge: _ink,
      );
      a.rounded(const Rect.fromLTRB(12, 18, 41, 31), 2, _white, edge: _ink);
      a.polygon(
        const [Offset(6, 38), Offset(11, 22), Offset(48, 22), Offset(44, 38)],
        _yellow,
        edge: _ink,
      );
      a.rounded(const Rect.fromLTRB(16, 27, 30, 32), 2, _cream);
    case 'document':
      a.rounded(const Rect.fromLTRB(11, 6, 41, 41), 2, _blue, edge: _ink);
      a.polygon(
        const [
          Offset(8, 8),
          Offset(30, 8),
          Offset(38, 16),
          Offset(38, 42),
          Offset(8, 42),
        ],
        _white,
        edge: _ink,
      );
      a.polygon(
        const [Offset(30, 8), Offset(30, 16), Offset(38, 16)],
        _blue,
        edge: _ink,
      );
      a.line(14, 17, 23, 17, _blue, 2.4);
      for (final y in [23.0, 28.0, 33.0]) {
        a.line(14, y, y == 33 ? 26 : 32, y, _ink, 1.1);
      }
    case 'clipboard':
      a.rounded(const Rect.fromLTRB(9, 7, 43, 43), 4, _mint, edge: _ink);
      a.rounded(const Rect.fromLTRB(13, 12, 39, 39), 2, _white);
      a.rounded(const Rect.fromLTRB(18, 5, 34, 14), 3, _violet, edge: _ink);
      a.dot(26, 8, 1.2, _white);
      for (final y in [21.0, 27.0, 33.0]) {
        a.rounded(Rect.fromLTWH(17, y - 2, 4, 4), 1, _mint, edge: _ink);
        a.line(25, y, 34, y, _ink, 1.1);
      }
  }
}

void _stationery(_Art a, String id) {
  a.canvas.save();
  a.canvas.translate(26, 24);
  a.canvas.rotate(id == 'ruler' ? .58 : .45);
  switch (id) {
    case 'pencil':
      a.polygon(
        const [Offset(-4, 10), Offset(4, 10), Offset(0, 21)],
        _cream,
        edge: _ink,
      );
      a.polygon(const [Offset(-1.8, 16), Offset(1.8, 16), Offset(0, 21)], _ink);
      a.rounded(const Rect.fromLTRB(-4, -19, 4, 12), 2, _yellow, edge: _ink);
      a.rounded(const Rect.fromLTRB(-4, -20, 4, -13), 2, _pink, edge: _ink);
      a.line(-1, -9, -1, 8, _cream, 1.4);
    case 'marker':
      a.rounded(const Rect.fromLTRB(-5, -15, 5, 20), 3, _white, edge: _ink);
      a.rounded(const Rect.fromLTRB(-6, -19, 6, -4), 3, _pink, edge: _ink);
      a.line(3, -15, 3, -7, _cream, 1.5);
      a.rounded(const Rect.fromLTRB(-3, 3, 3, 14), 2, _pink);
    case 'brush':
      a.shape(
        Path()
          ..moveTo(-4, -4)
          ..quadraticBezierTo(-8, -10, 0, -20)
          ..quadraticBezierTo(1, -15, 5, -12)
          ..quadraticBezierTo(9, -8, 4, -4)
          ..close(),
        const Color(0xFFAA7865),
        edge: _ink,
      );
      a.shape(
        Path()
          ..moveTo(-3.5, -1)
          ..lineTo(3.5, -1)
          ..quadraticBezierTo(4, 11, 2, 19)
          ..quadraticBezierTo(0, 22, -2, 19)
          ..quadraticBezierTo(-4, 11, -3.5, -1)
          ..close(),
        _mint,
        edge: _ink,
      );
      a.rounded(const Rect.fromLTRB(-5, -6, 5, 0), 1.4, _blue, edge: _ink);
    case 'ruler':
      a.rounded(const Rect.fromLTRB(-7, -20, 7, 20), 2, _blue, edge: _ink);
      for (var i = 0; i < 8; i++) {
        final y = -16.0 + i * 4.5;
        a.line(-6, y, i.isEven ? 0 : -3, y, _ink, 1);
      }
      a.dot(3, 15, 1.5, _white);
  }
  a.canvas.restore();
}

class _ItemPainter extends CustomPainter {
  const _ItemPainter(this.id);

  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 52, size.height / 48);
    final a = _Art(canvas);
    switch (id) {
      case 'blocks':
        _blocks(a);
      case 'car':
        _car(a);
      case 'ball':
        _ball(a);
      case 'rainbow_ball':
        _ball(a, base: _violet, stripe: _mint);
      case 'star_plate':
        _kitchenItem(a, 'plate');
        a.star(26, 24, 8, _yellow);
      case 'moon_notebook':
        _studyItem(a, 'notebook');
        a.dot(26, 25, 7, _yellow);
        a.dot(29, 22, 5, _violet);
      case 'puzzle':
        _puzzle(a);
      case 'socks':
        _socks(a);
      case 'shirt':
        _shirt(a);
      case 'hat':
        _hat(a);
      case 'shoes':
        _shoes(a);
      case 'picturebook':
        _book(a, _mint, id);
      case 'storybook':
        _book(a, _violet, id);
      case 'comic':
        _book(a, _yellow, id);
      case 'songbook':
        _book(a, _pink, id);
      case 'pencil':
      case 'marker':
      case 'brush':
      case 'ruler':
      case 'workbook':
      case 'atlas':
      case 'magazine':
      case 'notebook':
      case 'envelope':
      case 'folder':
      case 'document':
      case 'clipboard':
        _studyItem(a, id);
      default:
        _kitchenItem(a, id);
    }
    canvas.restore();
  }

  void _blocks(_Art a) {
    a.rounded(const Rect.fromLTRB(6, 23, 26, 41), 3, _pink, edge: _ink);
    a.rounded(const Rect.fromLTRB(26, 23, 46, 41), 3, _blue, edge: _ink);
    a.polygon(
      const [Offset(13, 23), Offset(26, 6), Offset(39, 23)],
      _yellow,
      edge: _ink,
    );
    a.dot(16, 32, 4, _white);
    a.star(36, 32, 5, _white);
    a.line(24, 12, 18, 20, _white, 1.6);
  }

  void _car(_Art a) {
    a.shape(
      Path()
        ..moveTo(9, 26)
        ..lineTo(14, 16)
        ..quadraticBezierTo(16, 11, 21, 11)
        ..lineTo(32, 11)
        ..quadraticBezierTo(36, 11, 39, 17)
        ..lineTo(43, 26)
        ..close(),
      _pink,
      edge: _ink,
    );
    a.polygon(const [
      Offset(15, 24),
      Offset(20, 15),
      Offset(25, 15),
      Offset(25, 24),
    ], const Color(0xFFD9F7F5));
    a.polygon(const [
      Offset(28, 15),
      Offset(33, 15),
      Offset(39, 24),
      Offset(28, 24),
    ], const Color(0xFFD9F7F5));
    a.rounded(const Rect.fromLTRB(4, 24, 48, 36), 5, _pink, edge: _ink);
    a.rounded(const Rect.fromLTRB(41, 27, 47, 31), 2, _yellow);
    a.line(9, 28, 19, 28, _white, 1.5);
    for (final x in [14.0, 38.0]) {
      a.dot(x, 36, 5.5, _ink);
      a.dot(x, 36, 2.3, _cream);
    }
  }

  void _ball(_Art a, {Color base = _yellow, Color stripe = _blue}) {
    const center = Offset(26, 24);
    a.dot(26, 24, 18, base);
    a.canvas.save();
    a.canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: 18)),
    );
    a.shape(
      Path()
        ..moveTo(11, 11)
        ..quadraticBezierTo(12, 30, 38, 40)
        ..lineTo(50, 29)
        ..quadraticBezierTo(26, 26, 24, 4)
        ..close(),
      stripe,
    );
    a.shape(
      Path()
        ..moveTo(8, 33)
        ..quadraticBezierTo(28, 29, 39, 8)
        ..lineTo(47, 15)
        ..quadraticBezierTo(38, 38, 15, 42)
        ..close(),
      _pink,
    );
    a.canvas.restore();
    a.canvas.drawCircle(center, 18, a.stroke(_ink, 1.4));
    a.oval(const Rect.fromLTRB(14, 12, 22, 16), _white);
  }

  void _puzzle(_Art a) {
    a.shape(
      Path()
        ..moveTo(11, 11)
        ..lineTo(21, 11)
        ..cubicTo(18, 2, 32, 2, 29, 11)
        ..lineTo(40, 11)
        ..lineTo(40, 21)
        ..cubicTo(31, 18, 31, 31, 40, 28)
        ..lineTo(40, 38)
        ..lineTo(29, 38)
        ..cubicTo(32, 46, 18, 46, 21, 38)
        ..lineTo(11, 38)
        ..lineTo(11, 28)
        ..cubicTo(2, 31, 2, 18, 11, 21)
        ..close(),
      _mint,
      edge: _ink,
    );
    a.star(24, 24, 8, _white);
    a.dot(22, 24, 0.9, _ink);
    a.dot(26, 24, 0.9, _ink);
  }

  void _socks(_Art a) {
    for (var i = 0; i < 2; i++) {
      a.canvas.save();
      a.canvas.translate(13.0 + 17 * i, 6.0 + 5 * i);
      a.canvas.rotate(i == 0 ? -.20 : .14);
      a.shape(
        Path()
          ..moveTo(0, 0)
          ..lineTo(13, 0)
          ..lineTo(13, 18)
          ..quadraticBezierTo(13, 21, 10, 23)
          ..lineTo(1, 30)
          ..cubicTo(-7, 35, -13, 26, -7, 22)
          ..lineTo(0, 17)
          ..close(),
        i == 0 ? _violet : _pink,
        edge: _ink,
      );
      a.box(const Rect.fromLTRB(1, 3, 12, 6), _white);
      a.box(const Rect.fromLTRB(1, 8, 12, 10), _cream);
      a.dot(7, 16, 2, _white);
      a.canvas.restore();
    }
  }

  void _shirt(_Art a) {
    a.shape(
      Path()
        ..moveTo(18, 8)
        ..quadraticBezierTo(26, 16, 34, 8)
        ..lineTo(46, 15)
        ..lineTo(41, 25)
        ..lineTo(35, 22)
        ..lineTo(37, 40)
        ..quadraticBezierTo(26, 43, 15, 40)
        ..lineTo(17, 22)
        ..lineTo(11, 25)
        ..lineTo(6, 15)
        ..close(),
      _blue,
      edge: _ink,
    );
    a.canvas.drawPath(
      Path()
        ..moveTo(17, 10)
        ..quadraticBezierTo(26, 21, 35, 10),
      a.stroke(_white, 2),
    );
    a.star(26, 27, 7, _yellow);
  }

  void _hat(_Art a) {
    a.shape(
      Path()
        ..moveTo(9, 28)
        ..cubicTo(10, 5, 40, 4, 42, 28)
        ..close(),
      _yellow,
      edge: _ink,
    );
    a.shape(
      Path()
        ..moveTo(10, 24)
        ..quadraticBezierTo(25, 29, 41, 23)
        ..lineTo(42, 29)
        ..lineTo(9, 29)
        ..close(),
      _pink,
    );
    a.shape(
      Path()
        ..moveTo(9, 27)
        ..quadraticBezierTo(27, 33, 42, 26)
        ..cubicTo(55, 29, 49, 38, 26, 38)
        ..cubicTo(7, 38, -1, 32, 9, 27)
        ..close(),
      _yellow,
      edge: _ink,
    );
    a.dot(33, 24, 3.5, _white);
    a.dot(33, 24, 1.5, _pink);
    a.line(17, 18, 21, 15, _white, 2);
  }

  void _shoes(_Art a) {
    for (var i = 0; i < 2; i++) {
      a.canvas.save();
      a.canvas.translate(4.0 + i * 9, 7.0 + i * 10);
      a.shape(
        Path()
          ..moveTo(1, 18)
          ..lineTo(2, 9)
          ..quadraticBezierTo(7, 6, 13, 8)
          ..lineTo(18, 13)
          ..lineTo(27, 14)
          ..quadraticBezierTo(33, 15, 34, 21)
          ..lineTo(34, 23)
          ..lineTo(1, 23)
          ..close(),
        i == 0 ? _violet : _mint,
        edge: _ink,
      );
      a.rounded(const Rect.fromLTRB(0, 20, 35, 25), 2.3, _white, edge: _ink);
      a.line(12, 14, 16, 12, _white, 1.6);
      a.line(16, 16, 20, 14, _white, 1.6);
      a.canvas.restore();
    }
  }

  static void _book(_Art a, Color color, String cover) {
    a.canvas.save();
    a.canvas.translate(26, 24);
    a.canvas.rotate(cover == 'comic' || cover == 'picturebook' ? -.13 : .13);
    a.rounded(const Rect.fromLTRB(-17, -19, 17, 20), 4, _ink);
    a.rounded(const Rect.fromLTRB(-15, -15, 16, 18), 3, _cream);
    a.line(-9, 16, 13, 16, const Color(0xFFC8A88D), 1);
    a.rounded(const Rect.fromLTRB(-16, -18, 16, 14), 3, color);
    a.rounded(
      const Rect.fromLTRB(-16, -18, -10, 14),
      2,
      const Color(0x400E2940),
    );
    a.line(-12, -14, -12, 10, const Color(0x80FFFCF5), 1);
    switch (cover) {
      case 'picturebook':
        a.rounded(const Rect.fromLTRB(-7, -11, 12, 7), 3, _white);
        a.dot(7, -6, 2.6, _yellow);
        a.polygon(const [
          Offset(-6, 5),
          Offset(0, -4),
          Offset(5, 2),
          Offset(8, -1),
          Offset(11, 5),
        ], const Color(0xFF459F87));
      case 'storybook':
        a.star(3, -2, 9, _cream);
        a.star(11, -10, 3, _white);
        a.dot(-5, 6, 1.5, _white);
      case 'comic':
        a.star(3, -2, 11, _pink, edge: _ink);
        a.polygon(const [
          Offset(4, -10),
          Offset(-2, -1),
          Offset(3, -1),
          Offset(1, 7),
          Offset(8, -3),
          Offset(3, -3),
        ], _white);
      case 'songbook':
        a.dot(3, -2, 10, _cream);
        a.oval(const Rect.fromLTRB(-3, 0, 4, 5), _ink);
        a.line(3, 2, 3, -8, _ink, 1.6);
        a.canvas.drawPath(
          Path()
            ..moveTo(3, -8)
            ..quadraticBezierTo(9, -7, 8, -3),
          a.stroke(_ink, 1.6),
        );
      case 'workbook':
        a.rounded(const Rect.fromLTRB(-6, -12, 12, 9), 2, _cream);
        for (final y in [-7.0, -2.0, 3.0]) {
          a.line(-3, y, -1, y + 2, _ink, 1);
          a.line(-1, y + 2, 2, y - 1, _ink, 1);
          a.line(5, y, 9, y, _ink, 1);
        }
      case 'atlas':
        a.dot(3, -2, 9, _cream);
        a.oval(const Rect.fromLTRB(-2, -11, 8, 7), _mint);
        a.line(-5, -2, 11, -2, _ink, 1);
        a.line(3, -10, 3, 6, _ink, 1);
      case 'magazine':
        a.line(-6, -11, 12, -11, _cream, 2.8);
        a.rounded(const Rect.fromLTRB(-6, -7, 12, 3), 2, _blue);
        a.star(3, -2, 4, _white);
        a.line(-6, 7, 12, 7, _white, 1.2);
        a.line(-6, 10, 6, 10, _white, 1.2);
      case 'notebook':
        for (final y in [-13.0, -6.0, 1.0, 8.0]) {
          a.line(-19, y, -12, y, _ink, 2);
          a.dot(-12, y, 1, _cream);
        }
        a.rounded(const Rect.fromLTRB(-5, -9, 11, 3), 2, _white);
        a.line(-2, -3, 8, -3, _violet, 1.4);
    }
    a.canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ItemPainter oldDelegate) =>
      id != oldDelegate.id;
}

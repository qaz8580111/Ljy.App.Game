import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class RoomArt extends StatelessWidget {
  const RoomArt({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(600, 440), painter: _RoomPainter());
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

class _RoomPainter extends CustomPainter {
  const _RoomPainter();

  static const _bookTop = Rect.fromLTRB(36, 115, 174, 155);
  static const _bookBottom = Rect.fromLTRB(36, 182, 174, 222);
  static const _wardrobeTop = Rect.fromLTRB(223, 115, 365, 160);
  static const _wardrobeBottom = Rect.fromLTRB(223, 181, 365, 226);
  static const _chest = Rect.fromLTRB(425, 195, 565, 250);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 600, size.height / 440);
    final a = _Art(canvas);
    _background(a);
    _bookshelf(a);
    _wardrobe(a);
    _toyChest(a);
    canvas.restore();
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

  void _bookshelf(_Art a) {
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
    for (final rect in [_bookTop, _bookBottom]) {
      a.box(rect.inflate(1.5), edge);
      _opening(
        a,
        rect,
        const Color(0xFFC58964),
        const Color(0xFFE0AA76),
        const Color(0xFFF9CB89),
      );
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

  void _wardrobe(_Art a) {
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
    for (final rect in [_wardrobeTop, _wardrobeBottom]) {
      a.box(rect.inflate(1.5), edge);
      _opening(
        a,
        rect,
        const Color(0xFF588A8D),
        const Color(0xFF7BADAA),
        const Color(0xFFA2D2BE),
      );
    }
    a.line(234, 123, 354, 123, const Color(0xFFDBEBCC), 2);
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
    a.box(_chest.inflate(1.5), edge);
    _opening(
      a,
      _chest,
      const Color(0xFFA96079),
      const Color(0xFFC67D91),
      const Color(0xFFEB9EA7),
    );
    a.rounded(
      const Rect.fromLTRB(420, 252, 570, 262),
      4,
      const Color(0xFFF9B2B4),
    );
    a.rounded(const Rect.fromLTRB(484, 254, 506, 259), 2.5, edge);
  }

  @override
  bool shouldRepaint(covariant _RoomPainter oldDelegate) => false;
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

  void _ball(_Art a) {
    const center = Offset(26, 24);
    a.dot(26, 24, 18, _yellow);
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
      _blue,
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

  void _book(_Art a, Color color, String cover) {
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
    }
    a.canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ItemPainter oldDelegate) =>
      id != oldDelegate.id;
}

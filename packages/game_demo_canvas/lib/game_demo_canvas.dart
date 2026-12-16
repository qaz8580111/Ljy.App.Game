import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:game_core/game_core.dart';

final class CanvasModule implements GameModule {
  const CanvasModule();

  @override
  GameManifest get manifest => const GameManifest(
    id: 'canvas',
    title: '画布实验室',
    description: '点按画布，验证缩放、坐标映射和前后台暂停。',
    category: '画布验证',
    order: 1,
  );

  @override
  GameSession createSession(GameContext context) => _CanvasSession();
}

final class _CanvasSession extends GameSession {
  _CanvasSession() {
    _ticker = Ticker((elapsed) {
      _seconds.value =
          _base + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    });
  }

  static const _size = Size(480, 270);
  final _seconds = ValueNotifier(0.0);
  final _point = ValueNotifier(const Offset(240, 135));
  late final Ticker _ticker;
  double _base = 0;
  bool _disposed = false;

  @override
  Future<void> load(GameCancellation cancellation) async {}

  @override
  Widget buildView(BuildContext context) => Column(
    children: [
      const Padding(padding: EdgeInsets.all(8), child: Text('点按画布移动标记')),
      Expanded(
        child: Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox.fromSize(
              size: _size,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) {
                  if (_ticker.isActive) _point.value = details.localPosition;
                },
                child: CustomPaint(painter: _CanvasPainter(_seconds, _point)),
              ),
            ),
          ),
        ),
      ),
    ],
  );

  @override
  void pause() {
    if (!_ticker.isActive) return;
    _base = _seconds.value;
    _ticker.stop();
  }

  @override
  void resume() {
    if (!_disposed && !_ticker.isActive) _ticker.start();
  }

  @override
  Future<void> save() async {}

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    pause();
    _ticker.dispose();
    _seconds.dispose();
    _point.dispose();
  }
}

final class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.seconds, this.point)
    : super(repaint: Listenable.merge([seconds, point]));
  final ValueNotifier<double> seconds;
  final ValueNotifier<Offset> point;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xff142840),
    );
    final grid = Paint()..color = const Color(0xff28445d);
    for (double x = 30; x < size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 30; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawCircle(
      point.value,
      12,
      Paint()..color = const Color(0xff80ead9),
    );
    final x = (seconds.value * 90) % size.width;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()..color = const Color(0xfff5c478),
    );
  }

  @override
  bool shouldRepaint(_CanvasPainter oldDelegate) =>
      oldDelegate.seconds != seconds || oldDelegate.point != point;
}

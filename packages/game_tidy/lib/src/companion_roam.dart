import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 伙伴在房间地板上的活动状态。
enum CompanionActivity { idle, rest, play, sleep, walk }

/// 「我的空间」伙伴层的展示规格：图片由调用方提供，动作全部在运行时合成。
class CompanionRoamSpec {
  const CompanionRoamSpec({
    required this.id,
    required this.label,
    required this.bubble,
    required this.artBuilder,
    this.aspectRatio = 1,
    this.baseFacing = 1,
    this.seed = 0,
  });

  final String id;
  final String label;
  final String bubble;
  final WidgetBuilder artBuilder;
  final double aspectRatio;

  /// 贴图默认朝向：1 为朝右，-1 为朝左。
  final double baseFacing;
  final int seed;
}

class CompanionRoamLayer extends StatelessWidget {
  const CompanionRoamLayer({
    super.key,
    required this.companions,
    required this.reducedMotion,
  });

  final List<CompanionRoamSpec> companions;
  final bool reducedMotion;

  static const _lanes = [.73, .80, .87];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final roomSize = constraints.biggest;
      if (roomSize.isEmpty) return const SizedBox.shrink();
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < companions.length; i++)
            _RoamingCompanion(
              key: ValueKey('tidy-roam-${companions[i].id}'),
              spec: companions[i],
              index: i,
              lane: _lanes[i % _lanes.length],
              roomSize: roomSize,
              reducedMotion: reducedMotion,
            ),
        ],
      );
    },
  );
}

class _RoamingCompanion extends StatefulWidget {
  const _RoamingCompanion({
    super.key,
    required this.spec,
    required this.index,
    required this.lane,
    required this.roomSize,
    required this.reducedMotion,
  });

  final CompanionRoamSpec spec;
  final int index;
  final double lane;
  final Size roomSize;
  final bool reducedMotion;

  @override
  State<_RoamingCompanion> createState() => _RoamingCompanionState();
}

class _RoamingCompanionState extends State<_RoamingCompanion>
    with SingleTickerProviderStateMixin {
  static const _minX = .10;
  static const _maxX = .90;
  static const _minY = .70;
  static const _maxY = .905;

  late final AnimationController _controller;
  late final math.Random _random;
  Timer? _timer;
  Timer? _bubbleTimer;

  late Offset _from;
  late Offset _to;
  CompanionActivity _activity = CompanionActivity.idle;
  double _facing = 1;
  int _walkCycles = 3;
  int _stayStreak = 0;
  String? _bubble;
  bool _resumeAfterBubble = false;

  @override
  void initState() {
    super.initState();
    _random = math.Random(20261219 + widget.spec.seed * 31 + widget.index * 7);
    final startX = const [.22, .50, .76][widget.index % 3];
    _from = Offset(startX, _laneY());
    _to = _from;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addStatusListener(_onStatus);
    if (!widget.reducedMotion) {
      _schedule(const Duration(milliseconds: 900));
    }
  }

  double _laneY() =>
      (widget.lane + (_random.nextDouble() - .5) * .03).clamp(_minY, _maxY);

  Offset get _position => _activity == CompanionActivity.walk
      ? Offset.lerp(_from, _to, Curves.easeInOut.transform(_controller.value))!
      : _to;

  @override
  void didUpdateWidget(covariant _RoamingCompanion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reducedMotion == oldWidget.reducedMotion) return;
    if (widget.reducedMotion) {
      _timer?.cancel();
      _timer = null;
      final current = _position;
      _controller.stop();
      _activity = CompanionActivity.idle;
      _from = current;
      _to = current;
      _controller.value = 0;
      _stayStreak = 0;
    } else {
      _schedule(const Duration(milliseconds: 700));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _bubbleTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      _timer = null;
      if (!mounted || widget.reducedMotion || _bubble != null) return;
      _pickNext();
    });
  }

  void _pickNext() {
    // 每次歇息后至少走一段，避免长时间停在原地。
    final stay = _stayStreak < 1 && _random.nextBool();
    if (stay) {
      _stayStreak++;
      final roll = _random.nextDouble();
      if (roll < .30) {
        _enterIdle();
      } else if (roll < .60) {
        _enterStay(CompanionActivity.rest, const Duration(milliseconds: 480));
      } else if (roll < .80) {
        _enterStay(CompanionActivity.play, const Duration(milliseconds: 950));
      } else {
        _enterStay(CompanionActivity.sleep, const Duration(milliseconds: 520));
      }
      return;
    }
    _startWalk();
  }

  void _enterIdle() {
    final current = _position;
    setState(() {
      _from = current;
      _to = current;
      _activity = CompanionActivity.idle;
      _controller.value = 0;
    });
    _schedule(Duration(milliseconds: 1200 + _random.nextInt(1400)));
  }

  void _enterStay(CompanionActivity activity, Duration duration) {
    final current = _position;
    setState(() {
      _from = current;
      _to = current;
      _activity = activity;
      _controller.duration = duration;
    });
    _controller.forward(from: 0);
  }

  void _startWalk() {
    final current = _position;
    // 目标总落在对面半区，形成来回走动而不是原地打转。
    final targetX = current.dx < .5
        ? .58 + _random.nextDouble() * (_maxX - .58)
        : _minX + _random.nextDouble() * (.42 - _minX);
    final targetY = _laneY();
    final target = Offset(targetX, targetY);
    final distance = (target - current).distance;
    final duration = (1500 + distance * 3200).round().clamp(1600, 4200);
    setState(() {
      _from = current;
      _to = target;
      _activity = CompanionActivity.walk;
      _facing = target.dx >= current.dx ? 1 : -1;
      _walkCycles = math.max(2, (distance / .16).round());
      _controller.duration = Duration(milliseconds: duration);
    });
    _controller.forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    switch (_activity) {
      case CompanionActivity.walk:
        _from = _to;
        _stayStreak = 0;
        _schedule(Duration(milliseconds: 350 + _random.nextInt(700)));
      case CompanionActivity.rest:
      case CompanionActivity.sleep:
        _schedule(Duration(milliseconds: 1500 + _random.nextInt(2000)));
      case CompanionActivity.play:
        _schedule(Duration(milliseconds: 450 + _random.nextInt(700)));
      case CompanionActivity.idle:
        _schedule(const Duration(milliseconds: 1200));
    }
  }

  void _onTap() {
    if (!mounted) return;
    _timer?.cancel();
    _timer = null;
    _bubbleTimer?.cancel();
    final animating = _controller.isAnimating;
    if (animating) _controller.stop();
    _resumeAfterBubble = _resumeAfterBubble || animating;
    setState(() => _bubble = widget.spec.bubble);
    _bubbleTimer = Timer(const Duration(milliseconds: 1600), () {
      _bubbleTimer = null;
      if (!mounted) return;
      setState(() => _bubble = null);
      if (widget.reducedMotion) {
        _resumeAfterBubble = false;
        return;
      }
      if (_resumeAfterBubble) {
        _resumeAfterBubble = false;
        _controller.forward();
      } else {
        _schedule(const Duration(milliseconds: 550));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.roomSize;
    final height = math
        .min(room.width * .16, room.height * .24)
        .clamp(40.0, 96.0);
    final width = height * widget.spec.aspectRatio;
    final hopHeight = math.max(3.0, room.height * .014);
    final art = widget.spec.artBuilder(context);
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          final position = _position;
          var hop = 0.0;
          var scaleX = 1.0;
          var scaleY = 1.0;
          var tilt = 0.0;
          var shadowScale = 1.0;
          switch (_activity) {
            case CompanionActivity.walk:
              final bounce = math.sin(math.pi * t * _walkCycles).abs();
              hop = bounce * hopHeight;
              scaleX = 1 - .03 * bounce;
              scaleY = 1 + .045 * bounce;
              tilt = .02 * math.sin(2 * math.pi * t * _walkCycles) * _facing;
              shadowScale = 1 - .22 * bounce;
            case CompanionActivity.rest:
              final p = Curves.easeOut.transform(t);
              scaleX = 1 + .05 * p;
              scaleY = 1 - .08 * p;
              tilt = -.025 * p;
            case CompanionActivity.sleep:
              final p = Curves.easeOut.transform(t);
              scaleX = 1 + .07 * p;
              scaleY = 1 - .12 * p;
              tilt = -.045 * p;
            case CompanionActivity.play:
              final bounce = math.sin(math.pi * t * 2).abs();
              hop = bounce * hopHeight * 1.8;
              scaleX = 1 - .05 * bounce;
              scaleY = 1 + .08 * bounce;
              tilt = .07 * math.sin(math.pi * t * 4);
              shadowScale = 1 - .30 * bounce;
            case CompanionActivity.idle:
              break;
          }
          final centerX = position.dx * room.width;
          final left = centerX - width / 2;
          final top = position.dy * room.height - height - hop;
          final shadowWidth = width * .56 * shadowScale;
          final flip = _facing * widget.spec.baseFacing;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: centerX - shadowWidth / 2,
                top: position.dy * room.height - height * .055,
                width: shadowWidth,
                height: height * .11,
                child: const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0x334a3b5c),
                      borderRadius: BorderRadius.all(Radius.elliptical(20, 10)),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                width: width,
                height: height,
                child: GestureDetector(
                  key: ValueKey('tidy-companion-${widget.spec.id}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _onTap,
                  child: Semantics(
                    label: '伙伴：${widget.spec.label}',
                    button: true,
                    child: Transform.rotate(
                      angle: tilt,
                      alignment: Alignment.bottomCenter,
                      child: Transform.scale(
                        scaleX: flip * scaleX,
                        scaleY: scaleY,
                        alignment: Alignment.bottomCenter,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
              if (_bubble case final text?)
                Positioned(
                  left: (centerX - 58).clamp(
                    4.0,
                    math.max(4.0, room.width - 120),
                  ),
                  top: math.max(
                    4.0,
                    position.dy * room.height - height - hop - 40,
                  ),
                  width: 116,
                  child: IgnorePointer(
                    child: Center(
                      child: DecoratedBox(
                        key: ValueKey(
                          'tidy-companion-bubble-${widget.spec.id}',
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xfffffcf4),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xffc27b32),
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x22000000),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Text(
                            text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xff51324c),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        child: art,
      ),
    );
  }
}

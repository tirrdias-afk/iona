import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Кнопка из макета: блик, нажатие, загрузка с точками и галочка.
class ShinyButton extends StatefulWidget {
  const ShinyButton({
    super.key,
    required this.width,
    required this.loadingWidth,
    required this.height,
    required this.radius,
    required this.background,
    required this.foreground,
    required this.shine,
    required this.label,
    this.fontWeight = FontWeight.w400,
    this.loading = false,
    this.done = false,
    this.dim = false,
    this.locked = false,
    this.shineDelay = 3,
    this.onTap,
  });

  final double width;
  final double loadingWidth;
  final double height;
  final double radius;
  final Color background;
  final Color foreground;
  final Color shine;
  final String label;
  final FontWeight fontWeight;
  final bool loading;
  final bool done;
  final bool dim;
  final bool locked;
  final double shineDelay;
  final VoidCallback? onTap;

  @override
  State<ShinyButton> createState() => _ShinyButtonState();
}

class _ShinyButtonState extends State<ShinyButton>
    with TickerProviderStateMixin {
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();
  late final AnimationController _check = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  Timer? _shineTimer;
  Timer? _dotsTimer;
  bool _dotsVisible = false;
  bool _down = false;
  Offset _rippleAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _scheduleShine();
    _syncDots();
    if (widget.done) _check.value = 1;
  }

  @override
  void didUpdateWidget(covariant ShinyButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loading != widget.loading) _syncDots();
    if (widget.done && !oldWidget.done) {
      _check.forward(from: 0);
    } else if (!widget.done) {
      _check.value = 0;
    }
  }

  void _scheduleShine() {
    _shineTimer?.cancel();
    if (widget.shineDelay <= 0) {
      _shine.repeat();
    } else {
      _shineTimer = Timer(
        Duration(milliseconds: (widget.shineDelay * 1000).round()),
        () {
          if (mounted) _shine.repeat();
        },
      );
    }
  }

  void _syncDots() {
    _dotsTimer?.cancel();
    if (widget.loading) {
      _dotsTimer = Timer(const Duration(milliseconds: 150), () {
        if (mounted) setState(() => _dotsVisible = true);
      });
    } else {
      _dotsVisible = false;
    }
  }

  @override
  void dispose() {
    _shineTimer?.cancel();
    _dotsTimer?.cancel();
    _ripple.dispose();
    _shine.dispose();
    _bounce.dispose();
    _check.dispose();
    super.dispose();
  }

  void _tapDown(TapDownDetails details) {
    if (widget.locked) return;
    setState(() {
      _down = true;
      _rippleAt = details.localPosition;
    });
    _ripple.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final shrinking = widget.loading || widget.done;
    final targetWidth = shrinking ? widget.loadingWidth : widget.width;
    final scale = _down ? .95 : (widget.dim ? .97 : 1.0);

    return MouseRegion(
      cursor: widget.locked
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _tapDown,
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.locked ? null : widget.onTap,
        child: AnimatedOpacity(
          opacity: widget.dim ? .4 : 1,
          duration: const Duration(milliseconds: 350),
          child: AnimatedScale(
            scale: scale,
            duration: Duration(milliseconds: _down ? 120 : 550),
            curve: _down ? Curves.easeOut : const Cubic(.3, 1.7, .5, 1),
            child: SizedBox(
              width: widget.width,
              height: widget.height,
              child: Center(
                child: AnimatedContainer(
                  width: targetWidth,
                  height: widget.height,
                  duration: const Duration(milliseconds: 480),
                  curve: const Cubic(.65, 0, .35, 1),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: widget.background,
                    borderRadius: BorderRadius.circular(widget.radius),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: AnimatedOpacity(
                          opacity: shrinking ? 0 : 1,
                          duration: const Duration(milliseconds: 180),
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              color: widget.foreground,
                              fontSize: 22,
                              height: 1,
                              fontWeight: widget.fontWeight,
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: AnimatedOpacity(
                          opacity: widget.loading && _dotsVisible ? 1 : 0,
                          duration: const Duration(milliseconds: 260),
                          child: AnimatedBuilder(
                            animation: _bounce,
                            builder: (context, _) {
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(3, (i) {
                                  final p = (_bounce.value - i * .12) % 1.0;
                                  final y = p < .6
                                      ? -7 * math.sin(math.pi * (p / .6))
                                      : 0.0;
                                  return Container(
                                    width: 9,
                                    height: 9,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 4.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: widget.foreground,
                                      shape: BoxShape.circle,
                                    ),
                                    transform: Matrix4.translationValues(
                                      0,
                                      y,
                                      0,
                                    ),
                                  );
                                }),
                              );
                            },
                          ),
                        ),
                      ),
                      Center(
                        child: Opacity(
                          opacity: widget.done ? 1 : 0,
                          child: SizedBox(
                            width: 46,
                            height: 36,
                            child: AnimatedBuilder(
                              animation: _check,
                              builder: (context, _) {
                                final t = clamp01(
                                  (_check.value * 850 - 350) / 500,
                                );
                                return CustomPaint(
                                  painter: _CheckPainter(t, widget.foreground),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      if (!shrinking)
                        AnimatedBuilder(
                          animation: _shine,
                          builder: (context, _) {
                            final t = _shine.value;
                            final x = t < .18
                                ? -140 +
                                      620 * Curves.easeInOut.transform(t / .18)
                                : 480.0;
                            return Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: 90,
                              child: Transform.translate(
                                offset: Offset(x, 0),
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.skewX(-20 * math.pi / 180),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          widget.shine,
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      AnimatedBuilder(
                        animation: _ripple,
                        builder: (context, _) {
                          final t = _ripple.value;
                          if (t <= 0) return const SizedBox.shrink();
                          return Positioned(
                            left: _rippleAt.dx - 356,
                            top: _rippleAt.dy - 356,
                            width: 712,
                            height: 712,
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: .2 * (1 - t),
                                child: Transform.scale(
                                  scale: Curves.easeOut.transform(t),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: widget.foreground,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double clamp01(double x) => x.clamp(0.0, 1.0);

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(12, 20)
      ..lineTo(20, 28)
      ..lineTo(35, 9);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (progress <= 0) return;
    if (progress >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * progress), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

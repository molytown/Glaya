import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/colors.dart';

/// Gentle snowfall overlay — active during the Christmas season
/// (Nov 1 → Jan 5). Renders nothing outside the season.
class SnowfallOverlay extends StatefulWidget {
  const SnowfallOverlay({super.key});

  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Flake> _flakes;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    final random = Random();
    _flakes = List.generate(55, (_) => _Flake(random));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!GlayaColors.isChristmasSeason) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _SnowPainter(_flakes, _controller.value),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _Flake {
  _Flake(Random r)
      : x = r.nextDouble(),
        ySeed = r.nextDouble(),
        speed = 0.35 + r.nextDouble() * 0.5,
        size = 1.5 + r.nextDouble() * 3.0,
        opacity = 0.35 + r.nextDouble() * 0.55,
        swayPhase = r.nextDouble() * 2 * pi,
        swayAmount = 8 + r.nextDouble() * 20;

  final double x;
  final double ySeed;
  final double speed;
  final double size;
  final double opacity;
  final double swayPhase;
  final double swayAmount;
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.flakes, this.progress);

  final List<_Flake> flakes;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint();
    for (final f in flakes) {
      // Each flake falls at its own speed; wrap vertically using its seed.
      final t = (progress * f.speed + f.ySeed) % 1.0;
      final y = t * (size.height + 24) - 12;
      final sway = sin((progress * 2 * pi * f.speed) + f.swayPhase) *
          f.swayAmount;
      var dx = (f.x * size.width + sway) % size.width;
      if (dx < 0) dx += size.width;
      paint.color = Colors.white.withValues(alpha: f.opacity);
      canvas.drawCircle(Offset(dx, y), f.size, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

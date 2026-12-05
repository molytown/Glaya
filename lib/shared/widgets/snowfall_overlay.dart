import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/colors.dart';

/// Gentle snowfall + faint Christmas trees overlay — active during the
/// Christmas season (Nov 1 → Jan 5). Renders nothing outside the season.
class SnowfallOverlay extends StatefulWidget {
  const SnowfallOverlay({super.key});

  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Flake> _flakes;
  late final List<_Tree> _trees;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    final random = Random();
    _flakes = List.generate(55, (_) => _Flake(random));
    _trees = List.generate(14, (_) => _Tree(random));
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
            painter: _SnowPainter(_flakes, _trees, _controller.value),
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

class _Tree {
  _Tree(Random r)
      : x = r.nextDouble(),
        baseY = 0.68 + r.nextDouble() * 0.32,
        height = 45 + r.nextDouble() * 95,
        opacity = 0.05 + r.nextDouble() * 0.08,
        colorIndex = r.nextInt(3),
        ornaments = r.nextInt(4);

  final double x;
  final double baseY;
  final double height;
  final double opacity;
  final int colorIndex;
  final int ornaments;
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.flakes, this.trees, this.progress);

  final List<_Flake> flakes;
  final List<_Tree> trees;
  final double progress;

  static const _greens = [
    Color(0xFF2E7D32),
    Color(0xFF388E3C),
    Color(0xFF1B5E20),
  ];
  static const _ornamentRed = Color(0xFFC8102E);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    for (final t in trees) {
      _drawTree(canvas, t, size);
    }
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

  void _drawTree(Canvas canvas, _Tree t, Size size) {
    final baseX = t.x * size.width;
    final baseY = t.baseY * size.height;
    final h = t.height;
    final w = h * 0.6;
    final color = _greens[t.colorIndex];

    // Trunk
    canvas.drawRect(
      Rect.fromLTWH(baseX - w * 0.05, baseY - h * 0.14, w * 0.1, h * 0.14),
      Paint()..color = color.withValues(alpha: t.opacity),
    );

    // Three stacked pine layers
    for (var i = 0; i < 3; i++) {
      final layerTop = baseY - h * 0.14 - i * (h * 0.3);
      final layerH = h * 0.42;
      final layerW = w * (1 - i * 0.24);
      final path = Path()
        ..moveTo(baseX - layerW / 2, layerTop)
        ..lineTo(baseX, layerTop - layerH)
        ..lineTo(baseX + layerW / 2, layerTop)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: t.opacity),
      );
    }

    // A few tiny red ornaments on the middle layer
    if (t.ornaments > 0) {
      final paint = Paint()
        ..color = _ornamentRed.withValues(alpha: t.opacity * 1.8);
      final layerTop = baseY - h * 0.14 - h * 0.3;
      for (var i = 0; i < t.ornaments; i++) {
        final ox = baseX - w * 0.22 + (w * 0.44) * ((i + 1) / (t.ornaments + 1));
        final oy = layerTop - h * 0.12 - (i % 2) * h * 0.08;
        canvas.drawCircle(Offset(ox, oy), h * 0.022, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

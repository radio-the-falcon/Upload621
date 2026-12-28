import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Displays a one-shot falling confetti burst overlay without blocking input.
class ConfettiBurstOverlay extends StatefulWidget {
  const ConfettiBurstOverlay({
    super.key,
    required this.trigger,
    required this.child,
  });

  /// Changing from `false` to `true` plays the confetti burst.
  final bool trigger;
  final Widget child;

  @override
  State<ConfettiBurstOverlay> createState() => _ConfettiBurstOverlayState();
}

class _ConfettiBurstOverlayState extends State<ConfettiBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<_ConfettiParticle> _particles;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _particles = _generateParticles();

    if (widget.trigger) {
      _controller.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant ConfettiBurstOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.trigger && widget.trigger) {
      _particles = _generateParticles();
      _controller.forward(from: 0);
    } else if (oldWidget.trigger && !widget.trigger) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_ConfettiParticle> _generateParticles() {
    final rng = math.Random();
    const palette = <Color>[
      Color(0xFFFBBF24), // Amber
      Color(0xFF38BDF8), // Sky blue
      Color(0xFF34D399), // Emerald
      Color(0xFFF472B6), // Pink
      Color(0xFFA78BFA), // Violet
      Color(0xFFFB7185), // Coral
    ];

    return List.generate(70, (_) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * 1.5;
      final speed = 0.35 + rng.nextDouble() * 0.75;
      return _ConfettiParticle(
        startX: 0.2 + rng.nextDouble() * 0.6,
        startY: 0.15 + rng.nextDouble() * 0.15,
        vx: math.cos(angle) * speed * 0.5,
        vy: math.sin(angle) * speed * 0.55,
        size: 6 + rng.nextDouble() * 6,
        rotationSpeed: (rng.nextDouble() - 0.5) * 10,
        initialRotation: rng.nextDouble() * math.pi * 2,
        color: palette[rng.nextInt(palette.length)],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                if (!_controller.isAnimating && _controller.value == 0) {
                  return const SizedBox.shrink();
                }
                if (_controller.isCompleted) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _ConfettiPainter(
                    particles: _particles,
                    progress: _controller.value,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.startX,
    required this.startY,
    required this.vx,
    required this.vy,
    required this.size,
    required this.rotationSpeed,
    required this.initialRotation,
    required this.color,
  });

  final double startX;
  final double startY;
  final double vx;
  final double vy;
  final double size;
  final double rotationSpeed;
  final double initialRotation;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.particles, required this.progress});

  final List<_ConfettiParticle> particles;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = progress > 0.75
        ? ((1.0 - progress) / 0.25).clamp(0.0, 1.0)
        : 1.0;

    for (final p in particles) {
      final dx = (p.startX + p.vx * progress) * size.width;
      final gravity = 1.25 * progress * progress;
      final dy = (p.startY + p.vy * progress + gravity) * size.height;

      if (dy > size.height + 20) continue;

      final paint = Paint()..color = p.color.withValues(alpha: opacity);
      final rotation = p.initialRotation + p.rotationSpeed * progress;
      final tilt = math.cos(progress * 12 + p.initialRotation);

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(rotation);
      canvas.scale(1.0, tilt.abs().clamp(0.25, 1.0));
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: p.size,
          height: p.size * 0.55,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

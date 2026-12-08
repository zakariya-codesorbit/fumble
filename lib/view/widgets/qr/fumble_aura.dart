import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

enum FumbleAuraPhase { idle, sharing }

/// Soft galaxy Aura — orbital glow + sparse star points around a center mark.
class FumbleAura extends StatefulWidget {
  const FumbleAura({
    super.key,
    required this.size,
    this.phase = FumbleAuraPhase.idle,
    this.child,
    this.onTap,
    this.onDoubleTap,
  });

  final double size;
  final FumbleAuraPhase phase;
  final Widget? child;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  @override
  State<FumbleAura> createState() => _FumbleAuraState();
}

class _FumbleAuraState extends State<FumbleAura> with TickerProviderStateMixin {
  late final AnimationController _orbit;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _orbit = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 28),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _sync();
  }

  @override
  void didUpdateWidget(FumbleAura oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) _sync();
  }

  void _sync() {
    final live = widget.phase == FumbleAuraPhase.sharing;
    if (live) {
      _orbit.repeat();
      _pulse.repeat(reverse: true);
    } else {
      _orbit
        ..stop()
        ..value = 0;
      _pulse
        ..stop()
        ..value = 0.45;
    }
  }

  @override
  void dispose() {
    _orbit.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTap: widget.onDoubleTap,
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge([_orbit, _pulse]),
          builder: (context, _) {
            final breath = 1.0 + _pulse.value * 0.018;
            return Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(widget.size),
                  painter: _GalaxyPainter(
                    orbit: _orbit.value,
                    pulse: _pulse.value,
                    active: widget.phase == FumbleAuraPhase.sharing,
                  ),
                ),
                Transform.scale(scale: breath, child: widget.child),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GalaxyPainter extends CustomPainter {
  _GalaxyPainter({
    required this.orbit,
    required this.pulse,
    required this.active,
  });

  final double orbit;
  final double pulse;
  final bool active;

  static const _starCount = 42;
  static final _stars = List<_Star>.generate(_starCount, (i) {
    final t = i * 0.6180339887;
    return _Star(
      angle: t * math.pi * 2,
      radius: 0.42 + (i % 7) * 0.07 + (t % 0.05),
      size: 0.9 + (i % 5) * 0.45,
      phase: (i * 0.17) % 1.0,
      bright: i % 4 == 0,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final spin = orbit * math.pi * 2;

    // Soft nebula haze (single blurred disc — cheap).
    canvas.drawCircle(
      center,
      radius * 0.9,
      Paint()
        ..color = AppColors.primary.withValues(alpha: 0.08 + pulse * 0.045)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 36),
    );

    // Soft orbital rings — all outside the QR child (~0.68 of this radius).
    const ringRadii = [0.74, 0.85, 0.96];
    const ringWidths = [1.0, 1.2, 1.4];
    for (var i = 0; i < ringRadii.length; i++) {
      final r = radius * ringRadii[i];
      final width = ringWidths[i];
      final alpha = 0.14 + (i == 1 ? 0.08 : 0) + pulse * 0.05;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = AppColors.primary.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );

      // Sparse arc highlight that drifts with orbit.
      if (active) {
        final start = spin * (i.isEven ? 1 : -0.7) + i;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r),
          start,
          0.9,
          false,
          Paint()
            ..color = AppColors.primary.withValues(alpha: 0.34)
            ..style = PaintingStyle.stroke
            ..strokeWidth = width + 0.3
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Slow comet trail on outer orbit.
    if (active) {
      final trailAngle = -spin * 0.85;
      final trailR = radius * 0.96;
      for (var i = 0; i < 8; i++) {
        final a = trailAngle - i * 0.08;
        final p = Offset(
          center.dx + trailR * math.cos(a),
          center.dy + trailR * math.sin(a),
        );
        canvas.drawCircle(
          p,
          2.3 - i * 0.18,
          Paint()..color = AppColors.primary.withValues(alpha: 0.28 - i * 0.026),
        );
      }
    }

    // Glowing star points — no per-star blur.
    for (final star in _stars) {
      final drift = active ? spin * (star.bright ? 0.35 : -0.22) : 0.0;
      final a = star.angle + drift;
      final r = radius * star.radius;
      final twinkle =
          0.35 +
          0.65 * (0.5 + 0.5 * math.sin((pulse + star.phase) * math.pi * 2));
      final p = Offset(
        center.dx + r * math.cos(a),
        center.dy + r * math.sin(a),
      );
      final s = star.size * (0.88 + twinkle * 0.28);

      if (star.bright) {
        canvas.drawCircle(
          p,
          s * 2.5,
          Paint()..color = AppColors.primary.withValues(alpha: 0.13 * twinkle),
        );
      }
      canvas.drawCircle(
        p,
        s,
        Paint()
          ..color = (star.bright ? AppColors.primary : AppColors.primaryMuted)
              .withValues(alpha: 0.42 + 0.45 * twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GalaxyPainter oldDelegate) {
    return oldDelegate.orbit != orbit ||
        oldDelegate.pulse != pulse ||
        oldDelegate.active != active;
  }
}

class _Star {
  const _Star({
    required this.angle,
    required this.radius,
    required this.size,
    required this.phase,
    required this.bright,
  });

  final double angle;
  final double radius;
  final double size;
  final double phase;
  final bool bright;
}

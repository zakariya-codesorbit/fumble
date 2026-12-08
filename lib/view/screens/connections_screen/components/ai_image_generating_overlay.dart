import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// Animated wait state for AI Image / Video Memory generation.
///
/// Cycles through [messages] (defaults to image copy) with a fade/slide
/// transition and a branded pulsing loader.
class AiImageGeneratingOverlay extends StatefulWidget {
  const AiImageGeneratingOverlay({
    super.key,
    this.messages,
    this.icon = AppIcons.autoAwesome,
  });

  final List<String>? messages;
  final IconData icon;

  @override
  State<AiImageGeneratingOverlay> createState() =>
      _AiImageGeneratingOverlayState();
}

class _AiImageGeneratingOverlayState extends State<AiImageGeneratingOverlay>
    with TickerProviderStateMixin {
  static const _messageInterval = Duration(milliseconds: 3200);

  late final AnimationController _spinController;
  late final AnimationController _pulseController;
  late final Animation<double> _pulse;

  var _messageIndex = 0;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut);
    _scheduleNextMessage();
  }

  List<String> get _messages =>
      widget.messages ?? AppConstant.aiImageGeneratingMessages;

  void _scheduleNextMessage() {
    Future<void>.delayed(_messageInterval, () {
      if (!mounted) return;
      final messages = _messages;
      if (messages.isEmpty) return;
      setState(() => _messageIndex = (_messageIndex + 1) % messages.length);
      _scheduleNextMessage();
    });
  }

  @override
  void dispose() {
    _spinController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = _messages;
    final message = messages.isEmpty
        ? AppConstant.generating
        : messages[_messageIndex % messages.length];

    return ColoredBox(
      color: AppColors.onPrimary.withValues(alpha: 0.72),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_spinController, _pulse]),
              builder: (context, child) {
                final pulseScale = 0.92 + (_pulse.value * 0.14);
                return Transform.scale(
                  scale: pulseScale,
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(64, 64),
                          painter: _AiLoaderRingPainter(
                            progress: _spinController.value,
                            color: AppColors.primary,
                            trackColor: AppColors.primaryMuted.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        Icon(
                          widget.icon,
                          size: 24,
                          color: AppColors.primary.withValues(
                            alpha: 0.75 + (_pulse.value * 0.25),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            18.height,
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final offset = Tween<Offset>(
                  begin: const Offset(0, 0.22),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(position: offset, child: child),
                );
              },
              child: KeyedSubtree(
                key: ValueKey<int>(_messageIndex),
                child: message.toText(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: AppStyle.w500,
                  textAlign: TextAlign.center,
                  maxLine: 3,
                ),
              ),
            ),
            10.height,
            AppConstant.generating.toText(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: AppStyle.w600,
              letterSpacing: 1.1,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _AiLoaderRingPainter extends CustomPainter {
  _AiLoaderRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 3;
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);

    final start = progress * math.pi * 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      math.pi * 1.15,
      false,
      arc,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start + math.pi,
      math.pi * 0.55,
      false,
      arc..color = color.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(covariant _AiLoaderRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}

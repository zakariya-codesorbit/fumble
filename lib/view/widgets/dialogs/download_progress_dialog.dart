import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:fumble/core/navigation/navigator_keys.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// Mutable download progress for [showDownloadProgressDialog].
class DownloadProgress {
  const DownloadProgress({
    this.received = 0,
    this.total,
    this.indeterminate = true,
  });

  final int received;
  final int? total;
  final bool indeterminate;

  double? get fraction {
    final t = total;
    if (t == null || t <= 0) return null;
    return (received / t).clamp(0.0, 1.0);
  }

  int get percent {
    final f = fraction;
    if (f == null) return 0;
    return (f * 100).round().clamp(0, 100);
  }

  DownloadProgress copyWith({
    int? received,
    int? total,
    bool? indeterminate,
    bool clearTotal = false,
  }) {
    return DownloadProgress(
      received: received ?? this.received,
      total: clearTotal ? null : (total ?? this.total),
      indeterminate: indeterminate ?? this.indeterminate,
    );
  }
}

/// Shows a non-dismissible download progress dialog. Returns the notifier
/// that drives the UI; call [hideDownloadProgressDialog] when finished.
Future<ValueNotifier<DownloadProgress>> showDownloadProgressDialog({
  String? message,
}) async {
  final nav = navigatorKey.currentState;
  final progress = ValueNotifier<DownloadProgress>(const DownloadProgress());
  if (nav == null) return progress;

  // Fire-and-forget dialog; caller dismisses via [hideDownloadProgressDialog].
  // ignore: unawaited_futures
  showDialog<void>(
    context: nav.context,
    barrierDismissible: false,
    barrierColor: AppColors.background.withValues(alpha: 0.72),
    builder: (_) {
      return PopScope(
        canPop: false,
        child: Center(
          child: Material(
            color: AppColors.clear,
            child: _DownloadProgressCard(
              progressListenable: progress,
              message: message ?? AppConstant.wait2Downloading,
            ),
          ),
        ),
      );
    },
  );

  // Let the dialog route settle before the first progress tick.
  await Future<void>.delayed(Duration.zero);
  return progress;
}

void hideDownloadProgressDialog() {
  final nav = navigatorKey.currentState;
  if (nav == null || !nav.canPop()) return;
  nav.pop();
}

class _DownloadProgressCard extends StatelessWidget {
  const _DownloadProgressCard({
    required this.progressListenable,
    required this.message,
  });

  final ValueNotifier<DownloadProgress> progressListenable;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 168.w,
      padding: EdgeInsets.fromLTRB(22.w, 28.h, 22.w, 24.h),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: ValueListenableBuilder<DownloadProgress>(
        valueListenable: progressListenable,
        builder: (context, progress, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AnimatedDownloadRing(progress: progress),
              18.height,
              message.toText(
                textAlign: TextAlign.center,
                fontSize: 12,
                fontWeight: AppStyle.w500,
                color: AppColors.textSecondary,
              ),
              6.height,
              _progressLabel(progress).toText(
                textAlign: TextAlign.center,
                fontSize: 16,
                fontWeight: AppStyle.w600,
                color: AppColors.primary,
              ),
            ],
          );
        },
      ),
    );
  }
}

String _progressLabel(DownloadProgress progress) {
  final fraction = progress.fraction;
  if (fraction != null) {
    return AppConstant.wait2DownloadPercent(progress.percent);
  }
  if (progress.received > 0) {
    return AppConstant.wait2DownloadBytes(progress.received);
  }
  return AppConstant.wait2DownloadPreparing;
}

class _AnimatedDownloadRing extends StatefulWidget {
  const _AnimatedDownloadRing({required this.progress});

  final DownloadProgress progress;

  @override
  State<_AnimatedDownloadRing> createState() => _AnimatedDownloadRingState();
}

class _AnimatedDownloadRingState extends State<_AnimatedDownloadRing>
    with TickerProviderStateMixin {
  late final AnimationController _spin;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);

    if (widget.progress.fraction == null) {
      _spin.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedDownloadRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    final wasIndeterminate = oldWidget.progress.fraction == null;
    final isIndeterminate = widget.progress.fraction == null;
    if (wasIndeterminate && !isIndeterminate) {
      _spin.stop();
      _spin.value = 0;
    } else if (!wasIndeterminate && isIndeterminate && !_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fraction = widget.progress.fraction;
    return AnimatedBuilder(
      animation: Listenable.merge([_spin, _pulse]),
      builder: (context, _) {
        final pulse = 0.96 + (_pulse.value * 0.08);
        return Transform.scale(
          scale: pulse,
          child: SizedBox(
            width: 84,
            height: 84,
            child: CustomPaint(
              painter: _DownloadRingPainter(
                fraction: fraction,
                spin: _spin.value,
                color: AppColors.primary,
                trackColor: AppColors.primaryMuted.withValues(alpha: 0.35),
              ),
              child: Center(
                child: Icon(
                  Icons.download_rounded,
                  size: 26,
                  color: AppColors.primary.withValues(
                    alpha: 0.72 + (_pulse.value * 0.28),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DownloadRingPainter extends CustomPainter {
  _DownloadRingPainter({
    required this.fraction,
    required this.spin,
    required this.color,
    required this.trackColor,
  });

  final double? fraction;
  final double spin;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, track);

    final rect = Rect.fromCircle(center: center, radius: radius);
    if (fraction != null) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * fraction!.clamp(0.0, 1.0),
        false,
        arc,
      );
    } else {
      final start = spin * math.pi * 2;
      canvas.drawArc(rect, start, math.pi * 0.7, false, arc);
    }
  }

  @override
  bool shouldRepaint(covariant _DownloadRingPainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.spin != spin ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}

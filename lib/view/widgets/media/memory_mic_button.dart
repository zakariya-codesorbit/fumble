import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';

/// Shared Record Memory mic control (Base44).
/// Idle: outline mic → Starting: spinner → Listening: filled gold + stop.
class MemoryMicButton extends StatelessWidget {
  const MemoryMicButton({
    super.key,
    required this.isListening,
    this.isStarting = false,
    this.onTap,
    this.size = 44,
  });

  final bool isListening;
  final bool isStarting;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final active = isListening || isStarting;
    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isListening ? AppColors.primaryMuted : AppColors.clear,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? AppColors.primaryMuted
                  : AppColors.primary.withValues(alpha: 0.40),
            ),
          ),
          child: isStarting
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primaryMuted,
                  ),
                )
              : Icon(
                  isListening ? Icons.stop_rounded : AppIcons.mic,
                  size: 22,
                  color: isListening
                      ? AppColors.background
                      : AppColors.primaryMuted,
                ),
        ),
      ),
    );
  }
}

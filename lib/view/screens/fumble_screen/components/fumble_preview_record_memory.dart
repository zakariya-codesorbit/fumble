import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// Shared Record Memory control on the fumble preview (same listen states as
/// connection / Wait 2 mic: idle → starting → listening/stop).
class FumblePreviewRecordMemory extends StatelessWidget {
  const FumblePreviewRecordMemory({
    super.key,
    this.onTap,
    this.isListening = false,
    this.isStarting = false,
  });

  final VoidCallback? onTap;
  final bool isListening;
  final bool isStarting;

  @override
  Widget build(BuildContext context) {
    final active = isListening || isStarting;
    final label = active
        ? AppConstant.readingItMemory
        : AppConstant.recordMemory;
    final fill = isListening ? AppColors.primaryMuted : AppColors.surface;
    final accent = active ? AppColors.primaryMuted : AppColors.primary;
    final labelColor = isListening ? AppColors.background : accent;

    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: double.infinity,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accent,
              width: active ? 1.4 : 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isStarting)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primaryMuted,
                  ),
                )
              else
                Icon(
                  isListening ? Icons.stop_rounded : AppIcons.mic,
                  size: 22,
                  color: labelColor,
                ),
              10.width,
              label.toText(
                color: labelColor,
                fontSize: 16,
                fontWeight: AppStyle.w700,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

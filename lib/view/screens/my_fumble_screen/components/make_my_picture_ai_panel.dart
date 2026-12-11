import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// Inline "MAKE MY PICTURE AI" editor under the My Fumble avatar.
class MakeMyPictureAiPanel extends StatelessWidget {
  const MakeMyPictureAiPanel({
    super.key,
    required this.controller,
    required this.isGenerating,
    required this.onCancel,
    required this.onGenerate,
  });

  final TextEditingController controller;
  final bool isGenerating;
  final VoidCallback onCancel;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppConstant.makeMyPictureAiTitle.toText(
            color: AppColors.primary,
            fontSize: 11,
            fontWeight: AppStyle.w700,
            letterSpacing: 1.6,
          ),
          10.height,
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.45),
              ),
            ),
            child: TextField(
              controller: controller,
              enabled: !isGenerating,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              cursorColor: AppColors.primary,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) {
                if (!isGenerating) onGenerate();
              },
              style: TextStyle(
                fontSize: 13,
                fontWeight: AppStyle.w400,
                color: AppColors.textPrimary,
                fontFamily: AppStyle.fontFamily,
                fontFamilyFallback: AppStyle.fontFamilyFallback,
                height: 1.35,
              ),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                hintText: AppConstant.makeMyPictureAiHint,
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: AppColors.textDisabled,
                  fontFamily: AppStyle.fontFamily,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                  height: 1.35,
                ),
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
              ),
            ),
          ),
          12.height,
          Row(
            children: [
              Expanded(
                child: _PanelButton(
                  label: AppConstant.cancel.toUpperCase(),
                  filled: false,
                  enabled: !isGenerating,
                  onTap: onCancel,
                ),
              ),
              10.width,
              Expanded(
                flex: 2,
                child: _PanelButton(
                  label: isGenerating
                      ? AppConstant.makingItAi
                      : AppConstant.makeItAi,
                  filled: true,
                  enabled: !isGenerating,
                  showSparkle: true,
                  showSpinner: isGenerating,
                  onTap: onGenerate,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.label,
    required this.filled,
    required this.enabled,
    required this.onTap,
    this.showSparkle = false,
    this.showSpinner = false,
  });

  final String label;
  final bool filled;
  final bool enabled;
  final VoidCallback onTap;
  final bool showSparkle;
  final bool showSpinner;

  @override
  Widget build(BuildContext context) {
    final fg = filled
        ? AppColors.onPrimary
        : (enabled ? AppColors.textPrimary : AppColors.textDisabled);
    return Material(
      color: filled ? AppColors.primary : AppColors.background,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: filled
                  ? AppColors.primary
                  : AppColors.textPrimary.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSpinner) ...[
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fg,
                  ),
                ),
                8.width,
              ] else if (showSparkle) ...[
                Icon(AppIcons.autoAwesome, size: 15, color: fg),
                6.width,
              ],
              Flexible(
                child: label.toText(
                  color: fg,
                  fontSize: 12,
                  fontWeight: AppStyle.w700,
                  letterSpacing: 0.6,
                  textAlign: TextAlign.center,
                  maxLine: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

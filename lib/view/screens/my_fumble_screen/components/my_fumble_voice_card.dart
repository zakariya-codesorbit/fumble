import 'dart:io';

import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/services/speech/voice_template_service.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/my_fumble_group_card.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/media/voice_audio_player.dart';

enum VoiceTemplatePhase {
  idle,
  recording,
  review,
  ready,
}

/// Voice-clone template card — record → review → save/clone → preview.
class MyFumbleVoiceCard extends StatelessWidget {
  const MyFumbleVoiceCard({
    super.key,
    required this.firstName,
    required this.phase,
    required this.elapsedSeconds,
    required this.service,
    this.reviewFile,
    this.previewUrl,
    this.isSaving = false,
    this.onRecordTap,
    this.onStopTap,
    this.onSaveTap,
    this.onReRecordTap,
  });

  final String firstName;
  final VoiceTemplatePhase phase;
  final int elapsedSeconds;
  final VoiceTemplateService service;
  final File? reviewFile;
  final String? previewUrl;
  final bool isSaving;
  final VoidCallback? onRecordTap;
  final VoidCallback? onStopTap;
  final VoidCallback? onSaveTap;
  final VoidCallback? onReRecordTap;

  bool get _ready => phase == VoiceTemplatePhase.ready;
  bool get _recording => phase == VoiceTemplatePhase.recording;
  bool get _review => phase == VoiceTemplatePhase.review;

  @override
  Widget build(BuildContext context) {
    final displayName =
        firstName.trim().isEmpty ? AppConstant.brand : firstName.trim();
    return MyFumbleGroupCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppConstant.yourVoiceLabel.toText(
            color: AppColors.primary,
            fontSize: 12,
            fontWeight: AppStyle.w600,
            letterSpacing: 1.4,
          ),
          14.height,
          AppConstant.voiceTemplateTitle.toText(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: AppStyle.w700,
          ),
          8.height,
          AppConstant.voiceTemplateBody.toText(
            color: AppColors.textSecondary,
            fontSize: 14,
            fontWeight: AppStyle.w400,
            maxLine: 5,
          ),
          14.height,
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: AppConstant.voiceTemplatePrompt(displayName).toText(
              color: AppColors.textSecondary,
              fontSize: 14,
              fontWeight: AppStyle.w400,
              fontStyle: FontStyle.italic,
              maxLine: 8,
            ),
          ),
          if (_recording) ...[
            14.height,
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE25555),
                    shape: BoxShape.circle,
                  ),
                ),
                8.width,
                AppConstant.voiceRecordingTimer(
                  elapsedSeconds,
                  VoiceTemplateService.minSeconds,
                ).toText(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: AppStyle.w600,
                ),
              ],
            ),
            10.height,
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: (elapsedSeconds / VoiceTemplateService.minSeconds)
                    .clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: AppColors.textPrimary.withValues(alpha: 0.12),
                color: elapsedSeconds >= VoiceTemplateService.minSeconds
                    ? const Color(0xFF34D399)
                    : AppColors.primary,
              ),
            ),
            16.height,
            SizedBox(
              width: double.infinity,
              child: _VoiceOutlineButton(
                label: AppConstant.stopRecordingVoice,
                icon: Icons.stop_rounded,
                onTap: onStopTap,
              ),
            ),
          ] else if (_review || _ready) ...[
            if (elapsedSeconds > 0) ...[
              14.height,
              AppConstant.voiceSecondsRecorded(elapsedSeconds).toText(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: AppStyle.w700,
                letterSpacing: 0.8,
              ),
              10.height,
            ] else
              14.height,
            VoiceAudioPlayer(
              service: service,
              localFile: _review ? reviewFile : null,
              remoteUrl: _ready ? previewUrl : null,
            ),
            12.height,
            (_review
                    ? AppConstant.voiceReviewHint
                    : AppConstant.voiceReadyHint)
                .toText(
              color: AppColors.textTertiary,
              fontSize: 12,
              fontWeight: AppStyle.w400,
              maxLine: 3,
            ),
            16.height,
            if (isSaving)
              Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                  10.width,
                  Expanded(
                    child: AppConstant.voiceCloning.toText(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: AppStyle.w500,
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _VoiceFilledButton(
                      label: AppConstant.reRecordVoice,
                      filled: false,
                      onTap: onReRecordTap,
                    ),
                  ),
                  if (_review) ...[
                    10.width,
                    Expanded(
                      child: _VoiceFilledButton(
                        label: AppConstant.saveVoice,
                        icon: Icons.check_rounded,
                        filled: true,
                        onTap: onSaveTap,
                      ),
                    ),
                  ],
                ],
              ),
          ] else ...[
            16.height,
            SizedBox(
              width: double.infinity,
              child: _VoiceOutlineButton(
                label: AppConstant.recordMyVoice,
                icon: AppIcons.mic,
                onTap: onRecordTap,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VoiceOutlineButton extends StatelessWidget {
  const _VoiceOutlineButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary, width: 1.2),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          8.width,
          label.toText(
            color: AppColors.primary,
            fontSize: 14,
            fontWeight: AppStyle.w600,
          ),
        ],
      ),
    );
  }
}

class _VoiceFilledButton extends StatelessWidget {
  const _VoiceFilledButton({
    required this.label,
    required this.filled,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool filled;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (filled) {
      return ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppStyle.radiusPill),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: AppColors.onPrimary),
              6.width,
            ],
            Flexible(
              child: label.toText(
                color: AppColors.onPrimary,
                fontSize: 14,
                fontWeight: AppStyle.w700,
                maxLine: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        backgroundColor: AppColors.surfaceElevated,
        side: BorderSide(
          color: AppColors.textPrimary.withValues(alpha: 0.18),
        ),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        ),
      ),
      child: label.toText(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: AppStyle.w600,
        textAlign: TextAlign.center,
      ),
    );
  }
}

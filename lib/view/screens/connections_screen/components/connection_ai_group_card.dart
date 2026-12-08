import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/connections_screen/components/ai_image_generating_overlay.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_record_memory.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/extention/widget_extension.dart';
import 'package:fumble/view/widgets/media/ai_image_full_view.dart';
import 'package:fumble/view/widgets/media/ai_test_video_player.dart';

enum ConnectionAiTab { record, generation, video }

/// Tabbed AI Group card — Record Memory / AI Generation / AI Video Memory.
class ConnectionAiGroupCard extends StatelessWidget {
  const ConnectionAiGroupCard({
    super.key,
    required this.tab,
    required this.onTabChanged,
    required this.noteController,
    required this.promptController,
    required this.isListening,
    required this.noteEnabled,
    this.aiImageUrl,
    this.aiVideoUrl,
    this.showVideoTab = true,
    this.isGeneratingImage = false,
    this.isGeneratingVideo = false,
    this.isLockingImage = false,
    this.canLockImage = false,
    this.imageLocked = false,
    this.onRecordTap,
    this.onGenerateTap,
    this.onLockImageTap,
    this.onRegenerateVideoTap,
    this.onEditTap,
  });

  final ConnectionAiTab tab;
  final ValueChanged<ConnectionAiTab> onTabChanged;
  final TextEditingController noteController;
  final TextEditingController promptController;
  final bool isListening;
  final bool noteEnabled;
  final String? aiImageUrl;
  final String? aiVideoUrl;

  /// When false (Half Fumble detail), only Record Memory + AI Generation.
  final bool showVideoTab;
  final bool isGeneratingImage;
  final bool isGeneratingVideo;
  final bool isLockingImage;
  final bool canLockImage;
  final bool imageLocked;
  final VoidCallback? onRecordTap;
  final VoidCallback? onGenerateTap;
  final VoidCallback? onLockImageTap;
  final VoidCallback? onRegenerateVideoTap;
  final VoidCallback? onEditTap;

  List<ConnectionAiTab> get _tabs => showVideoTab
      ? ConnectionAiTab.values
      : const [ConnectionAiTab.record, ConnectionAiTab.generation];

  @override
  Widget build(BuildContext context) {
    final activeTab = _tabs.contains(tab) ? tab : ConnectionAiTab.record;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++) ...[
                  if (i > 0) 4.width,
                  Expanded(
                    child: _AiTabChip(
                      label: switch (_tabs[i]) {
                        ConnectionAiTab.record => AppConstant.recordMemoryTab,
                        ConnectionAiTab.generation =>
                          AppConstant.aiGenerationTab,
                        ConnectionAiTab.video => AppConstant.aiVideoMemoryTab,
                      },
                      selected: activeTab == _tabs[i],
                      onTap: () => onTabChanged(_tabs[i]),
                    ),
                  ),
                ],
              ],
            ),
          ),
          12.height,
          const Divider(height: 1, thickness: 1, color: AppColors.navDivider),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: switch (activeTab) {
              ConnectionAiTab.record => _RecordMemoryPanel(
                noteController: noteController,
                enabled: noteEnabled,
                isListening: isListening,
                onRecordTap: onRecordTap,
              ),
              ConnectionAiTab.generation => _AiGenerationPanel(
                noteController: noteController,
                promptController: promptController,
                imageUrl: aiImageUrl,
                isGenerating: isGeneratingImage,
                isLocking: isLockingImage,
                canLock: canLockImage,
                imageLocked: imageLocked,
                onGenerateTap: onGenerateTap,
                onLockTap: onLockImageTap,
                onEditTap: onEditTap,
              ),
              ConnectionAiTab.video => _AiVideoPanel(
                noteController: noteController,
                imageUrl: aiImageUrl,
                videoUrl: aiVideoUrl,
                isGenerating: isGeneratingVideo,
                onRegenerateTap: onRegenerateVideoTap,
                onEditTap: onEditTap,
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _AiTabChip extends StatelessWidget {
  const _AiTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          children: [
            label.toText(
              color: selected ? AppColors.primary : AppColors.textSecondary,
              fontSize: 10,
              fontWeight: AppStyle.w600,
              letterSpacing: 0.4,
              textAlign: TextAlign.center,
              maxLine: 2,
            ),
            8.height,
            Container(
              height: 2,
              decoration: BoxDecoration(
                color: selected ? AppColors.primary : AppColors.clear,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordMemoryPanel extends StatelessWidget {
  const _RecordMemoryPanel({
    required this.noteController,
    required this.enabled,
    required this.isListening,
    this.onRecordTap,
  });

  final TextEditingController noteController;
  final bool enabled;
  final bool isListening;
  final VoidCallback? onRecordTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppConstant.sayItLikeThis.toText(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: AppStyle.w600,
                letterSpacing: 1.2,
              ),
              12.height,
              for (var i = 0; i < AppConstant.memoryPrompts.length; i++) ...[
                if (i > 0) 8.height,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    '${i + 1}'.toText(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: AppStyle.w700,
                    ),
                    8.width,
                    Expanded(
                      child: AppConstant.memoryPrompts[i].toText(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: AppStyle.w400,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        14.height,
        FumblePreviewRecordMemory(isListening: isListening, onTap: onRecordTap),
        14.height,
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: TextField(
            controller: noteController,
            enabled: enabled,
            maxLines: 5,
            minLines: 3,
            cursorColor: AppColors.primary,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textPrimary,
              fontFamily: AppStyle.fontFamily,
              fontFamilyFallback: AppStyle.fontFamilyFallback,
            ),
            decoration: InputDecoration(
              isDense: false,
              filled: false,
              hintText: AppConstant.typeMemoryHint,
              hintStyle: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textDisabled,
                fontFamily: AppStyle.fontFamily,
                fontFamilyFallback: AppStyle.fontFamilyFallback,
              ),
              contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              border: InputBorder.none,
            ),
          ),
        ),
        12.height,
        Row(
          children: [
            Expanded(
              child: AppConstant.savedPermanentlyWithFumble.toText(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: AppStyle.w400,
              ),
            ),
            8.width,
            AppConstant.aiMemoryLabel.toText(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: AppStyle.w600,
              letterSpacing: 1.1,
            ),
            6.width,
            const Icon(
              AppIcons.autoAwesome,
              size: 14,
              color: AppColors.primary,
            ),
          ],
        ),
      ],
    );
  }
}

class _AiGenerationPanel extends StatelessWidget {
  const _AiGenerationPanel({
    required this.noteController,
    required this.promptController,
    this.imageUrl,
    this.isGenerating = false,
    this.isLocking = false,
    this.canLock = false,
    this.imageLocked = false,
    this.onGenerateTap,
    this.onLockTap,
    this.onEditTap,
  });

  final TextEditingController noteController;
  final TextEditingController promptController;
  final String? imageUrl;
  final bool isGenerating;
  final bool isLocking;
  final bool canLock;
  final bool imageLocked;
  final VoidCallback? onGenerateTap;
  final VoidCallback? onLockTap;
  final VoidCallback? onEditTap;

  @override
  Widget build(BuildContext context) {
    final memory = noteController.text.trim();
    final quote = memory.isEmpty ? AppConstant.typeMemoryHint : '“$memory”';
    final busy = isGenerating || isLocking;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppConstant.paintedFromYourMemory.toText(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: AppStyle.w600,
                      letterSpacing: 1.2,
                    ),
                  ),
                  AppConstant.editLabel
                      .toText(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: AppStyle.w600,
                        letterSpacing: 1,
                      )
                      .onPress(busy ? () {} : (onEditTap ?? () {})),
                ],
              ),
              12.height,
              quote.toText(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: AppStyle.w400,
                fontStyle: FontStyle.italic,
                maxLine: 8,
              ),
              10.height,
              AppConstant.pictureKeepsMoment.toText(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: AppStyle.w400,
                maxLine: 3,
              ),
            ],
          ),
        ),
        14.height,
        Stack(
          alignment: Alignment.center,
          children: [
            _AiMediaFrame(
              imageUrl: imageUrl,
              onTap: (imageUrl?.trim().isNotEmpty ?? false) && !busy
                  ? () => showAiImageFullView(
                        context: context,
                        imageUrl: imageUrl!,
                      )
                  : null,
            ),
            if (isGenerating)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: const AiImageGeneratingOverlay(),
                ),
              ),
          ],
        ),
        14.height,
        AppConstant.addToIt.toText(
          color: AppColors.primary,
          fontSize: 11,
          fontWeight: AppStyle.w600,
          letterSpacing: 1.2,
        ),
        8.height,
        Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: TextField(
            controller: promptController,
            enabled: !busy,
            maxLines: 3,
            minLines: 2,
            cursorColor: AppColors.primary,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textPrimary,
              fontFamily: AppStyle.fontFamily,
              fontFamilyFallback: AppStyle.fontFamilyFallback,
            ),
            decoration: InputDecoration(
              isDense: false,
              filled: false,
              hintText: AppConstant.addToItHint,
              hintStyle: TextStyle(
                fontSize: 13,
                color: AppColors.textDisabled,
                fontFamily: AppStyle.fontFamily,
                fontFamilyFallback: AppStyle.fontFamilyFallback,
              ),
              contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              border: InputBorder.none,
            ),
          ),
        ),
        16.height,
        _OutlinedAiButton(
          label: isGenerating
              ? AppConstant.generating
              : ((imageUrl?.trim().isNotEmpty ?? false)
                  ? AppConstant.regenerate
                  : AppConstant.generate),
          icon: AppIcons.autoAwesome,
          onTap: busy ? null : onGenerateTap,
        ),
      ],
    );
  }
}

class _AiVideoPanel extends StatelessWidget {
  const _AiVideoPanel({
    required this.noteController,
    this.imageUrl,
    this.videoUrl,
    this.isGenerating = false,
    this.onRegenerateTap,
    this.onEditTap,
  });

  final TextEditingController noteController;
  final String? imageUrl;
  final String? videoUrl;
  final bool isGenerating;
  final VoidCallback? onRegenerateTap;
  final VoidCallback? onEditTap;

  @override
  Widget build(BuildContext context) {
    final memory = noteController.text.trim();
    final quote = memory.isEmpty ? AppConstant.typeMemoryHint : '“$memory”';
    final hasVideo = videoUrl?.trim().isNotEmpty ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppConstant.filmedFromYourMemory.toText(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: AppStyle.w600,
                      letterSpacing: 1.2,
                    ),
                  ),
                  AppConstant.editLabel
                      .toText(
                        color: isGenerating
                            ? AppColors.textDisabled
                            : AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: AppStyle.w600,
                        letterSpacing: 1,
                      )
                      .onPress(isGenerating ? () {} : (onEditTap ?? () {})),
                ],
              ),
              12.height,
              quote.toText(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: AppStyle.w400,
                fontStyle: FontStyle.italic,
                maxLine: 8,
              ),
              10.height,
              AppConstant.videoPlaysMoment.toText(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: AppStyle.w400,
                maxLine: 3,
              ),
            ],
          ),
        ),
        14.height,
        Stack(
          children: [
            AiTestVideoPlayer(
              key: ValueKey(
                videoUrl?.trim() ?? imageUrl?.trim() ?? 'ai-video-empty',
              ),
              url: videoUrl,
              posterImageUrl: imageUrl,
              aspectRatio: 16 / 9,
            ),
            if (isGenerating)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: AiImageGeneratingOverlay(
                    messages: AppConstant.aiVideoGeneratingMessages,
                    icon: AppIcons.videocam,
                  ),
                ),
              ),
          ],
        ),
        20.height,
        _OutlinedAiButton(
          label: isGenerating
              ? AppConstant.generating
              : (hasVideo
                  ? AppConstant.regenerateVideo
                  : AppConstant.generateVideoMemory),
          icon: AppIcons.videocam,
          onTap: isGenerating ? null : onRegenerateTap,
        ),
      ],
    );
  }
}

class _AiMediaFrame extends StatelessWidget {
  const _AiMediaFrame({
    this.imageUrl,
    this.aspectRatio = 16 / 9,
    this.onTap,
  });

  final String? imageUrl;

  /// Matches Fal generation output (`aspect_ratio: "16:9"`).
  final double aspectRatio;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim() ?? '';
    final hasNetwork = url.isNotEmpty;

    Widget media;
    if (hasNetwork) {
      media = CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        placeholder: (_, _) =>
            const ColoredBox(color: AppColors.surfaceElevated),
        errorWidget: (_, _, _) => const ColoredBox(
          color: AppColors.surfaceElevated,
          child: Center(
            child: Icon(
              AppIcons.autoAwesome,
              color: AppColors.primary,
              size: 32,
            ),
          ),
        ),
      );
    } else {
      media = const ColoredBox(
        color: AppColors.surfaceElevated,
        child: Center(
          child: Icon(AppIcons.autoAwesome, color: AppColors.primary, size: 32),
        ),
      );
    }

    return Material(
      color: AppColors.clear,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: media,
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlinedAiButton extends StatelessWidget {
  const _OutlinedAiButton({
    required this.label,
    required this.icon,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled
        ? AppColors.primary
        : AppColors.primary.withValues(alpha: 0.45);
    return Center(
      child: Material(
        color: AppColors.clear,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 12.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppStyle.radiusPill),
              border: Border.all(color: color, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: color),
                8.width,
                label.toText(
                  color: color,
                  fontSize: 14,
                  fontWeight: AppStyle.w600,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

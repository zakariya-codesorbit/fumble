import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/connections_screen/components/ai_image_generating_overlay.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/media/ai_image_full_view.dart';
import 'package:fumble/view/widgets/media/ai_test_video_player.dart';

enum ConnectionAiTab { record, generation, video }

/// Tabbed AI card — Record Memory / AI Image Memory / AI Video Memory (Base44).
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
    this.onSaveMemoryTap,
    this.canSaveMemory = false,
  });

  final ConnectionAiTab tab;
  final ValueChanged<ConnectionAiTab> onTabChanged;
  final TextEditingController noteController;
  final TextEditingController promptController;
  final bool isListening;
  final bool noteEnabled;
  final String? aiImageUrl;
  final String? aiVideoUrl;

  /// When false (Half Fumble detail), only Record Memory + AI Image Memory.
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
  final VoidCallback? onSaveMemoryTap;
  final bool canSaveMemory;

  List<ConnectionAiTab> get _tabs => showVideoTab
      ? ConnectionAiTab.values
      : const [ConnectionAiTab.record, ConnectionAiTab.generation];

  @override
  Widget build(BuildContext context) {
    final activeTab = _tabs.contains(tab) ? tab : ConnectionAiTab.record;

    // Base44: rounded-2xl border border-[#C59435]/20 bg-card
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.20),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Base44: grid border-b border-white/10 grid-cols-3
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: AppColors.textPrimary.withValues(alpha: 0.10),
                ),
              ),
            ),
            child: Row(
              children: [
                for (final entry in _tabs)
                  Expanded(
                    child: _AiTabChip(
                      label: switch (entry) {
                        // Base44 wraps each tab title onto two lines.
                        ConnectionAiTab.record => 'RECORD\nMEMORY',
                        ConnectionAiTab.generation => 'AI IMAGE\nMEMORY',
                        ConnectionAiTab.video => 'AI VIDEO\nMEMORY',
                      },
                      selected: activeTab == entry,
                      onTap: () => onTabChanged(entry),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: switch (activeTab) {
              ConnectionAiTab.record => _RecordMemoryPanel(
                noteController: noteController,
                enabled: noteEnabled,
                isListening: isListening,
                onRecordTap: onRecordTap,
                onSaveTap: onSaveMemoryTap,
                canSave: canSaveMemory,
              ),
              ConnectionAiTab.generation => _AiGenerationPanel(
                noteController: noteController,
                imageUrl: aiImageUrl,
                isGenerating: isGeneratingImage,
                isLocking: isLockingImage,
                onGenerateTap: onGenerateTap,
              ),
              ConnectionAiTab.video => _AiVideoPanel(
                noteController: noteController,
                imageUrl: aiImageUrl,
                videoUrl: aiVideoUrl,
                isGenerating: isGeneratingVideo,
                onRegenerateTap: onRegenerateVideoTap,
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
    // Base44: text-[10px] font-bold uppercase leading-tight tracking-[.08em]
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
        child: Column(
          children: [
            SizedBox(
              height: 26,
              child: Center(
                child: label.toText(
                  color: selected
                      ? AppColors.primaryMuted
                      : AppColors.textDisabled,
                  fontSize: 10,
                  fontWeight: AppStyle.w700,
                  letterSpacing: 0.8,
                  textAlign: TextAlign.center,
                  maxLine: 2,
                  lineHeight: 1.25,
                ),
              ),
            ),
            8.height,
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 2,
              width: double.infinity,
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryMuted : AppColors.clear,
                borderRadius: BorderRadius.circular(999),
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
    this.onSaveTap,
    this.canSave = false,
  });

  final TextEditingController noteController;
  final bool enabled;
  final bool isListening;
  final VoidCallback? onRecordTap;
  final VoidCallback? onSaveTap;
  final bool canSave;

  int _wordCount(String value) {
    return value
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
  }

  bool _hasAny(String text, List<String> needles) {
    final lower = text.toLowerCase();
    return needles.any(lower.contains);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: noteController,
      builder: (context, _) {
        final text = noteController.text;
        final words = _wordCount(text);
        final placeDone = words >= 2;
        final insideDone = _hasAny(text, const [
          'inside',
          'outside',
          'indoor',
          'outdoor',
          'indoors',
          'outdoors',
        ]);
        final firstDone = _hasAny(text, const [
          'first time',
          'first meet',
          'met before',
          'already met',
          'known',
          'know each',
        ]);
        final occasionDone = _hasAny(text, const [
          'party',
          'event',
          'wedding',
          'conference',
          'dinner',
          'lunch',
          'coffee',
          'christmas',
          'birthday',
          'occasion',
        ]);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Base44: rounded-xl border border-[#D9A52A]/25 bg-black/40 p-3
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.background.withValues(alpha: 0.40),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primaryMuted.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppConstant.typeItOrSayItInOneGo.toText(
                    color: AppColors.primaryMuted,
                    fontSize: 10,
                    fontWeight: AppStyle.w700,
                    letterSpacing: 1.6,
                  ),
                  4.height,
                  AppConstant.fumbledMemoryHint.toText(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: AppStyle.w400,
                    lineHeight: 1.45,
                  ),
                  8.height,
                  _MemoryChecklistRow(
                    label: AppConstant.memoryChecklistPlace,
                    done: placeDone,
                  ),
                  6.height,
                  _MemoryChecklistRow(
                    label: AppConstant.memoryChecklistInsideOutside,
                    done: insideDone,
                  ),
                  6.height,
                  _MemoryChecklistRow(
                    label: AppConstant.memoryChecklistFirstTime,
                    done: firstDone,
                  ),
                  6.height,
                  _MemoryChecklistRow(
                    label: AppConstant.memoryChecklistOccasion,
                    done: occasionDone,
                  ),
                  8.height,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.background.withValues(alpha: 0.40),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.20),
                            ),
                          ),
                          child: TextField(
                            controller: noteController,
                            enabled: enabled,
                            maxLines: 5,
                            minLines: 4,
                            cursorColor: AppColors.primary,
                            inputFormatters: [
                              _MaxWordsFormatter(
                                AppConstant.fumbledMemoryMaxWords,
                              ),
                            ],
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
                                fontSize: 13,
                                height: 1.4,
                                color: AppColors.textDisabled,
                                fontFamily: AppStyle.fontFamily,
                                fontFamilyFallback:
                                    AppStyle.fontFamilyFallback,
                              ),
                              contentPadding: const EdgeInsets.all(12),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                      8.width,
                      Material(
                        color: AppColors.clear,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: enabled ? onRecordTap : null,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isListening
                                    ? AppColors.primaryMuted
                                    : AppColors.primary.withValues(
                                        alpha: 0.40,
                                      ),
                              ),
                            ),
                            child: Icon(
                              isListening ? Icons.mic : AppIcons.mic,
                              size: 20,
                              color: AppColors.primaryMuted,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  4.height,
                  Align(
                    alignment: Alignment.centerRight,
                    child: AppConstant.fumbledMemoryWordCount(words).toText(
                      color: AppColors.textSecondary.withValues(alpha: 0.70),
                      fontSize: 10,
                      fontWeight: AppStyle.w500,
                    ),
                  ),
                  8.height,
                  _FullWidthOutlineButton(
                    label: AppConstant.saveTheMemory,
                    icon: AppIcons.autoAwesome,
                    onTap: canSave ? onSaveTap : null,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MemoryChecklistRow extends StatelessWidget {
  const _MemoryChecklistRow({required this.label, required this.done});

  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final border = done
        ? const Color(0xFF10B981).withValues(alpha: 0.60)
        : AppColors.primaryMuted.withValues(alpha: 0.40);
    final bg = done
        ? const Color(0xFF10B981).withValues(alpha: 0.10)
        : AppColors.clear;
    final check = done
        ? const Color(0xFF34D399)
        : AppColors.textPrimary.withValues(alpha: 0.20);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(Icons.check_rounded, size: 12, color: check),
          6.width,
          Expanded(
            child: label.toText(
              color: AppColors.textPrimary,
              fontSize: 10,
              fontWeight: AppStyle.w600,
              letterSpacing: 0.6,
              maxLine: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _AiGenerationPanel extends StatelessWidget {
  const _AiGenerationPanel({
    required this.noteController,
    this.imageUrl,
    this.isGenerating = false,
    this.isLocking = false,
    this.onGenerateTap,
  });

  final TextEditingController noteController;
  final String? imageUrl;
  final bool isGenerating;
  final bool isLocking;
  final VoidCallback? onGenerateTap;

  @override
  Widget build(BuildContext context) {
    final memory = noteController.text.trim();
    final busy = isGenerating || isLocking;
    final hasImage = imageUrl?.trim().isNotEmpty ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _YourMemoryCard(memory: memory),
        12.height,
        Stack(
          alignment: Alignment.center,
          children: [
            _AiMediaFrame(
              imageUrl: imageUrl,
              aspectRatio: 16 / 10,
              onTap: hasImage && !busy
                  ? () => showAiImageFullView(
                        context: context,
                        imageUrl: imageUrl!,
                      )
                  : null,
            ),
            if (isGenerating)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: const AiImageGeneratingOverlay(),
                ),
              ),
          ],
        ),
        12.height,
        _FullWidthOutlineButton(
          label: isGenerating
              ? AppConstant.generating
              : AppConstant.generateImageMemory,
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
  });

  final TextEditingController noteController;
  final String? imageUrl;
  final String? videoUrl;
  final bool isGenerating;
  final VoidCallback? onRegenerateTap;

  @override
  Widget build(BuildContext context) {
    final memory = noteController.text.trim();
    final hasVideo = videoUrl?.trim().isNotEmpty ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _YourMemoryCard(memory: memory),
        12.height,
        Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primaryMuted.withValues(alpha: 0.20),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: AiTestVideoPlayer(
                key: ValueKey(
                  videoUrl?.trim() ?? imageUrl?.trim() ?? 'ai-video-empty',
                ),
                url: videoUrl,
                posterImageUrl: imageUrl,
                aspectRatio: 16 / 10,
                borderRadius: BorderRadius.circular(11),
                showBorder: false,
              ),
            ),
            if (isGenerating)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AiImageGeneratingOverlay(
                    messages: AppConstant.aiVideoGeneratingMessages,
                    icon: AppIcons.videocam,
                  ),
                ),
              ),
          ],
        ),
        12.height,
        _FullWidthOutlineButton(
          label: isGenerating
              ? AppConstant.generating
              : (hasVideo
                  ? AppConstant.regenerateVideo
                  : AppConstant.generateVideo),
          icon: AppIcons.videocam,
          onTap: isGenerating ? null : onRegenerateTap,
        ),
      ],
    );
  }
}

class _YourMemoryCard extends StatelessWidget {
  const _YourMemoryCard({required this.memory});

  final String memory;

  @override
  Widget build(BuildContext context) {
    final body = memory.isEmpty ? AppConstant.typeMemoryHint : memory;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.40),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primaryMuted.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppConstant.yourMemory.toText(
            color: AppColors.primaryMuted,
            fontSize: 10,
            fontWeight: AppStyle.w700,
            letterSpacing: 1.6,
          ),
          4.height,
          body.toText(
            color: AppColors.textSecondary,
            fontSize: 14,
            fontWeight: AppStyle.w400,
            lineHeight: 1.45,
            maxLine: 8,
          ),
        ],
      ),
    );
  }
}

class _AiMediaFrame extends StatelessWidget {
  const _AiMediaFrame({
    this.imageUrl,
    this.aspectRatio = 16 / 10,
    this.onTap,
  });

  final String? imageUrl;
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
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primaryMuted.withValues(alpha: 0.20),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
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

class _FullWidthOutlineButton extends StatelessWidget {
  const _FullWidthOutlineButton({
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
        ? AppColors.primaryMuted
        : AppColors.primaryMuted.withValues(alpha: 0.40);
    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppStyle.radiusPill),
            border: Border.all(
              color: color.withValues(alpha: enabled ? 0.50 : 0.30),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              8.width,
              label.toText(
                color: color,
                fontSize: 11,
                fontWeight: AppStyle.w700,
                letterSpacing: 1.2,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MaxWordsFormatter extends TextInputFormatter {
  _MaxWordsFormatter(this.maxWords);

  final int maxWords;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final words = newValue.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length <= maxWords) return newValue;
    final limited = words.take(maxWords).join(' ');
    return TextEditingValue(
      text: limited,
      selection: TextSelection.collapsed(offset: limited.length),
    );
  }
}

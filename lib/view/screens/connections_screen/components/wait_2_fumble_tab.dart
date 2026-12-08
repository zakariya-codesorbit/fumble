import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/dialogs/app_bottom_sheet.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';
import 'package:fumble/view/widgets/media/ai_test_video_player.dart';

enum _Wait2Mode { makeYourOwn, presetVideos }

enum _MediaSource { fromGallery, generateWithAi }

class _PresetScene {
  const _PresetScene({
    required this.title,
    required this.tag,
    required this.imageUrl,
  });

  final String title;
  final String tag;
  final String imageUrl;
}

/// Public Base44 Wait 2 Fumble demo media (UI reference).
abstract final class _Wait2DemoMedia {
  /// Two clips so carousel / swipe can be tested.
  static const sampleVideoUrls = <String>[
    'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/12157135a799599e4af2cb9720cecdbb_wait2fumble-clip.mp4',
    'https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4',
  ];

  static const referenceImages = <({String url, String alt})>[
    (
      url: 'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/cc9135cf4d7f001b8c3d8f7cf9b8be79_italy-reference-1.png',
      alt: 'Dinner in a trattoria alley',
    ),
    (
      url: 'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/703ef86d1918affcfcd584dff081f883_italy-reference-2.png',
      alt: 'Boat ride through the Venice canals',
    ),
    (
      url: 'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/7a6b3c25a04029a5ac6f13dc77a3cbee_italy-reference-3.png',
      alt: 'The Duomo in Florence',
    ),
    (
      url: 'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/cfe7ead089113dd3191092771f2a883c_italy-reference-4.png',
      alt: 'The Leaning Tower of Pisa',
    ),
  ];

  static const presets = <_PresetScene>[
    _PresetScene(
      title: 'DEFIANT BOXER',
      tag: 'ACTION',
      imageUrl: 'https://media.base44.com/images/public/6a789d07ec305ded14034c10/b9ac945df_generated_image.png/v1/fill/w_400,h_300,al_c,q_90,enc_webp,quality_auto/b9ac945df_generated_image.webp',
    ),
    _PresetScene(
      title: 'PUPPY ATTACK',
      tag: 'COMEDY',
      imageUrl: 'https://media.base44.com/images/public/6a789d07ec305ded14034c10/8a59b52bb_generated_image.png/v1/fill/w_400,h_300,al_c,q_90,enc_webp,quality_auto/8a59b52bb_generated_image.webp',
    ),
    _PresetScene(
      title: 'THE LONE COWBOY',
      tag: 'ADVENTURE',
      imageUrl: 'https://media.base44.com/images/public/6a789d07ec305ded14034c10/5385cb0df_generated_image.png/v1/fill/w_400,h_300,al_c,q_90,enc_webp,quality_auto/5385cb0df_generated_image.webp',
    ),
    _PresetScene(
      title: 'FLAMENGO DANCER',
      tag: 'CARNIVAL',
      imageUrl: 'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/4038b7070_flamengo-carnival-dancer.png',
    ),
  ];
}

/// Wait 2 Fumble tab — matched to Base44 contacts / Wait 2 Fumble.
class Wait2FumbleTab extends StatefulWidget {
  const Wait2FumbleTab({super.key});

  @override
  State<Wait2FumbleTab> createState() => _Wait2FumbleTabState();
}

class _Wait2FumbleTabState extends State<Wait2FumbleTab> {
  final _prompt = TextEditingController();
  late final PageController _videoPageController;
  var _mode = _Wait2Mode.makeYourOwn;
  var _mediaSource = _MediaSource.fromGallery;
  var _sampleIndex = 0;

  List<String> get _sampleVideos => _Wait2DemoMedia.sampleVideoUrls;

  @override
  void initState() {
    super.initState();
    _videoPageController = PageController();
    _prompt.addListener(_onPromptChanged);
  }

  void _onPromptChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _prompt.removeListener(_onPromptChanged);
    _prompt.dispose();
    _videoPageController.dispose();
    super.dispose();
  }

  void _goToVideo(int index) {
    final count = _sampleVideos.length;
    if (count <= 1) return;
    final next = index.clamp(0, count - 1);
    if (next == _sampleIndex) return;
    _videoPageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _comingSoon() => showAppToast(AppConstant.aiComingSoon);

  Future<void> _showVideoOptions() {
    return showAppBottomSheet<void>(
      context: context,
      title: AppConstant.wait2VideoOptions,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _VideoOptionRow(
              icon: Icons.download_rounded,
              label: AppConstant.wait2Download,
              onTap: () {
                Navigator.of(sheetContext).maybePop();
                showAppToast(AppConstant.wait2ComingSoon);
              },
            ),
            _VideoOptionRow(
              icon: Icons.slow_motion_video_rounded,
              label: AppConstant.wait2PlaybackSpeed,
              onTap: () {
                Navigator.of(sheetContext).maybePop();
                showAppToast(AppConstant.wait2ComingSoon);
              },
            ),
            _VideoOptionRow(
              icon: Icons.picture_in_picture_alt_rounded,
              label: AppConstant.wait2PictureInPicture,
              onTap: () {
                Navigator.of(sheetContext).maybePop();
                showAppToast(AppConstant.wait2ComingSoon);
              },
            ),
          ],
        );
      },
    );
  }

  int get _wordCount {
    final parts = _prompt.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    return parts.length;
  }

  void _onPromptEdited(String value) {
    final words = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length <= AppConstant.wait2MaxWords) return;
    final limited = words.take(AppConstant.wait2MaxWords).join(' ');
    _prompt.value = TextEditingValue(
      text: limited,
      selection: TextSelection.collapsed(offset: limited.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        _PillSegmentedControl<_Wait2Mode>(
          leftValue: _Wait2Mode.makeYourOwn,
          rightValue: _Wait2Mode.presetVideos,
          leftLabel: AppConstant.wait2MakeYourOwn,
          rightLabel: AppConstant.wait2PresetVideos,
          selected: _mode,
          onChanged: (mode) => setState(() => _mode = mode),
        ),
        16.height,
        if (_mode == _Wait2Mode.makeYourOwn) ...[
          _MakeYourOwnCard(
            promptController: _prompt,
            wordCount: _wordCount,
            mediaSource: _mediaSource,
            onPromptChanged: _onPromptEdited,
            onMediaSourceChanged: (source) =>
                setState(() => _mediaSource = source),
            onAddReference: _comingSoon,
            onRecordTap: _comingSoon,
            onGenerateVideo: _comingSoon,
          ),
          16.height,
          _Wait2PreviewCard(
            videoUrls: _sampleVideos,
            pageIndex: _sampleIndex,
            pageController: _videoPageController,
            onPageChanged: (index) => setState(() => _sampleIndex = index),
            onPrevious: () => _goToVideo(_sampleIndex - 1),
            onNext: () => _goToVideo(_sampleIndex + 1),
            onMoreTap: _showVideoOptions,
          ),
        ] else
          _PresetVideosCard(onPresetTap: (_) => _comingSoon()),
      ],
    );
  }
}

class _VideoOptionRow extends StatelessWidget {
  const _VideoOptionRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.clear,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          child: Row(
            children: [
              Icon(icon, color: AppColors.textPrimary, size: 22),
              14.width,
              Expanded(
                child: label.toText(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: AppStyle.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MakeYourOwnCard extends StatelessWidget {
  const _MakeYourOwnCard({
    required this.promptController,
    required this.wordCount,
    required this.mediaSource,
    required this.onPromptChanged,
    required this.onMediaSourceChanged,
    required this.onAddReference,
    required this.onRecordTap,
    required this.onGenerateVideo,
  });

  final TextEditingController promptController;
  final int wordCount;
  final _MediaSource mediaSource;
  final ValueChanged<String> onPromptChanged;
  final ValueChanged<_MediaSource> onMediaSourceChanged;
  final VoidCallback onAddReference;
  final VoidCallback onRecordTap;
  final VoidCallback onGenerateVideo;

  @override
  Widget build(BuildContext context) {
    // Base44: rounded-3xl border border-dashed border-[#C59435]/40 p-5
    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(
        color: AppColors.primary.withValues(alpha: 0.40),
        radius: 24,
        strokeWidth: 1.2,
        dashWidth: 4,
        dashGap: 4,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppConstant.whileYouWait2Fumble.toText(
              color: AppColors.primary,
              fontSize: 12,
              fontWeight: AppStyle.w700,
              letterSpacing: 1.4,
            ),
            8.height,
            AppConstant.wait2CaptureHint.toText(
              color: AppColors.textSecondary,
              fontSize: 14,
              fontWeight: AppStyle.w400,
              lineHeight: 1.4,
              maxLine: 5,
            ),
            16.height,
            _TypeItCard(
              promptController: promptController,
              wordCount: wordCount,
              onPromptChanged: onPromptChanged,
              onRecordTap: onRecordTap,
            ),
            16.height,
            // Add reference images — above gallery title (Base44 order).
            _SquareIconButton(
              icon: AppIcons.addPhoto,
              tooltip: AppConstant.wait2AddReferenceImages,
              dashed: true,
              onTap: onAddReference,
            ),
            16.height,
            AppConstant.wait2ReferenceGallery.toText(
              color: AppColors.primary,
              fontSize: 11,
              fontWeight: AppStyle.w700,
              letterSpacing: 1.2,
            ),
            8.height,
            const _ReferenceThumbs(),
            16.height,
            _PillSegmentedControl<_MediaSource>(
              leftValue: _MediaSource.fromGallery,
              rightValue: _MediaSource.generateWithAi,
              leftLabel: AppConstant.wait2FromGallery,
              rightLabel: AppConstant.wait2GenerateWithAi,
              selected: mediaSource,
              onChanged: onMediaSourceChanged,
              compact: true,
            ),
            12.height,
            _OutlinedActionButton(
              label: AppConstant.generateVideoMemory,
              icon: AppIcons.videocam,
              onTap: onGenerateVideo,
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeItCard extends StatelessWidget {
  const _TypeItCard({
    required this.promptController,
    required this.wordCount,
    required this.onPromptChanged,
    required this.onRecordTap,
  });

  final TextEditingController promptController;
  final int wordCount;
  final ValueChanged<String> onPromptChanged;
  final VoidCallback onRecordTap;

  @override
  Widget build(BuildContext context) {
    // Base44: rounded-xl border border-[#D9A52A]/25 bg-black/40 p-3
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
          AppConstant.wait2TypeItOrSayIt.toText(
            color: AppColors.primaryMuted,
            fontSize: 10,
            fontWeight: AppStyle.w700,
            letterSpacing: 1.6,
          ),
          4.height,
          AppConstant.wait2ThreeThingsHint.toText(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: AppStyle.w400,
            lineHeight: 1.4,
            maxLine: 3,
          ),
          8.height,
          // Base44: grid grid-cols-1 gap-1.5 — full-width stacked rows.
          const Column(
            children: [
              _ChecklistRow(label: AppConstant.wait2WhereTheyAre),
              SizedBox(height: 6),
              _ChecklistRow(label: AppConstant.wait2WhosIncluded),
              SizedBox(height: 6),
              _ChecklistRow(label: AppConstant.wait2WhatYouAreDoing),
            ],
          ),
          8.height,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: promptController,
                  minLines: 4,
                  maxLines: 6,
                  cursorColor: AppColors.primary,
                  onChanged: onPromptChanged,
                  inputFormatters: [LengthLimitingTextInputFormatter(400)],
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: AppStyle.w400,
                    color: AppColors.textPrimary,
                    fontFamily: AppStyle.fontFamily,
                    fontFamilyFallback: AppStyle.fontFamilyFallback,
                    height: 1.4,
                  ),
                  decoration: InputDecoration(
                    hintText: AppConstant.wait2PromptHint,
                    hintStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: AppStyle.w400,
                      color: AppColors.textDisabled,
                      fontFamily: AppStyle.fontFamily,
                      fontFamilyFallback: AppStyle.fontFamilyFallback,
                      height: 1.4,
                    ),
                    filled: true,
                    fillColor: AppColors.background.withValues(alpha: 0.40),
                    contentPadding: const EdgeInsets.all(12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.20),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
              ),
              8.width,
              _SquareIconButton(
                icon: AppIcons.mic,
                tooltip: AppConstant.wait2RecordVideoMemory,
                onTap: onRecordTap,
              ),
            ],
          ),
          4.height,
          Align(
            alignment: Alignment.centerRight,
            child: AppConstant.wait2WordCount(wordCount).toText(
              color: AppColors.textSecondary.withValues(alpha: 0.70),
              fontSize: 10,
              fontWeight: AppStyle.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    // Base44: full-width row, border-[#D9A52A]/40, check text-white/20
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppColors.primaryMuted.withValues(alpha: 0.40),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.check_rounded,
            size: 12,
            color: AppColors.textPrimary.withValues(alpha: 0.20),
          ),
          6.width,
          Expanded(
            child: label.toText(
              color: AppColors.textSecondary,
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

class _ReferenceThumbs extends StatelessWidget {
  const _ReferenceThumbs();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final image in _Wait2DemoMedia.referenceImages)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: CachedNetworkImage(
                imageUrl: image.url,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                placeholder: (_, _) => Container(
                  width: 64,
                  height: 64,
                  color: AppColors.background,
                ),
                errorWidget: (_, _, _) => Container(
                  width: 64,
                  height: 64,
                  color: AppColors.background,
                  alignment: Alignment.center,
                  child: const Icon(
                    AppIcons.photoLibrary,
                    color: AppColors.textTertiary,
                    size: 18,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.dashed = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final child = Material(
      color: AppColors.clear,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(
          foregroundPainter: dashed
              ? _DashedBorderPainter(
                  color: AppColors.primaryMuted.withValues(alpha: 0.50),
                  radius: 12,
                  strokeWidth: 1.2,
                  dashWidth: 3,
                  dashGap: 3,
                )
              : null,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: dashed
                  ? null
                  : Border.all(
                      color: AppColors.primary.withValues(alpha: 0.40),
                    ),
            ),
            child: Icon(icon, color: AppColors.primaryMuted, size: 16),
          ),
        ),
      ),
    );
    if (tooltip == null) return child;
    return Tooltip(message: tooltip!, child: child);
  }
}

class _GoldNavArrow extends StatelessWidget {
  const _GoldNavArrow({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.clear,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.primaryMuted, width: 1.4),
          ),
          child: Icon(icon, color: AppColors.primaryMuted, size: 22),
        ),
      ),
    );
  }
}

class _Wait2PreviewCard extends StatelessWidget {
  const _Wait2PreviewCard({
    required this.videoUrls,
    required this.pageIndex,
    required this.pageController,
    required this.onPageChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onMoreTap,
  });

  final List<String> videoUrls;
  final int pageIndex;
  final PageController pageController;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onMoreTap;

  @override
  Widget build(BuildContext context) {
    final pageCount = videoUrls.length;
    final showArrows = pageCount > 1;
    final showLeft = showArrows && pageIndex > 0;
    final showRight = showArrows && pageIndex < pageCount - 1;

    // Base44: rounded-3xl border border-[#C59435]/20 bg-card
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.20)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clip top corners so the black video plane doesn't square off the card.
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(23)),
            child: ColoredBox(
              color: AppColors.background,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 416),
                    child: AspectRatio(
                      aspectRatio: 9 / 16,
                      child: pageCount == 0
                          ? const ColoredBox(color: AppColors.background)
                          : PageView.builder(
                              controller: pageController,
                              itemCount: pageCount,
                              onPageChanged: onPageChanged,
                              itemBuilder: (context, index) {
                                return AiTestVideoPlayer(
                                  url: videoUrls[index],
                                  aspectRatio: 9 / 16,
                                  fit: BoxFit.contain,
                                  backgroundColor: AppColors.background,
                                  borderRadius: BorderRadius.zero,
                                  showBorder: false,
                                  onMoreTap: onMoreTap,
                                );
                              },
                            ),
                    ),
                  ),
                  if (pageCount > 0)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.background.withValues(alpha: 0.70),
                          borderRadius: BorderRadius.circular(
                            AppStyle.radiusPill,
                          ),
                        ),
                        child: '${pageIndex + 1} of $pageCount'.toText(
                          color: const Color(0xFFF7F5EF),
                          fontSize: 10,
                          fontWeight: AppStyle.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  if (showLeft)
                    Positioned(
                      left: 8,
                      child: _GoldNavArrow(
                        icon: Icons.chevron_left_rounded,
                        onTap: onPrevious,
                      ),
                    ),
                  if (showRight)
                    Positioned(
                      right: 8,
                      child: _GoldNavArrow(
                        icon: Icons.chevron_right_rounded,
                        onTap: onNext,
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: 'IT'.toText(
                        color: AppColors.primary,
                        fontSize: 14,
                        fontWeight: AppStyle.w800,
                      ),
                    ),
                    12.width,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppConstant.wait2SampleTitle.toText(
                            color: AppColors.textPrimary,
                            fontSize: 18,
                            fontWeight: AppStyle.w800,
                            maxLine: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          2.height,
                          AppConstant.connectionsTabWait2Fumble.toText(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: AppStyle.w600,
                            letterSpacing: 1.4,
                            maxLine: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        AppConstant.wait2SampleDate.toText(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: AppStyle.w500,
                        ),
                        AppConstant.wait2SampleTime.toText(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: AppStyle.w500,
                        ),
                      ],
                    ),
                  ],
                ),
                10.height,
                Row(
                  children: [
                    const Icon(
                      AppIcons.location,
                      size: 14,
                      color: AppColors.primaryMuted,
                    ),
                    6.width,
                    Expanded(
                      child: AppConstant.wait2SampleLocation.toText(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: AppStyle.w500,
                        maxLine: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                8.height,
                AppConstant.wait2SampleCaption.toText(
                  color: AppColors.textPrimary.withValues(alpha: 0.90),
                  fontSize: 14,
                  fontWeight: AppStyle.w400,
                  maxLine: 3,
                  lineHeight: 1.45,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetVideosCard extends StatelessWidget {
  const _PresetVideosCard({required this.onPresetTap});

  final ValueChanged<_PresetScene> onPresetTap;

  @override
  Widget build(BuildContext context) {
    // Base44: rounded-3xl border border-dashed border-[#C59435]/40 p-5
    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(
        color: AppColors.primary.withValues(alpha: 0.40),
        radius: 24,
        strokeWidth: 1.2,
        dashWidth: 4,
        dashGap: 4,
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppConstant.wait2PresetVideosTitle.toText(
              color: AppColors.primary,
              fontSize: 12,
              fontWeight: AppStyle.w700,
              letterSpacing: 1.4,
            ),
            8.height,
            AppConstant.wait2PresetVideosHint.toText(
              color: AppColors.textSecondary,
              fontSize: 14,
              fontWeight: AppStyle.w400,
              lineHeight: 1.4,
              maxLine: 4,
            ),
            16.height,
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _Wait2DemoMedia.presets.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.86,
              ),
              itemBuilder: (context, index) {
                final preset = _Wait2DemoMedia.presets[index];
                return _PresetSceneCard(
                  preset: preset,
                  onTap: () => onPresetTap(preset),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetSceneCard extends StatelessWidget {
  const _PresetSceneCard({required this.preset, required this.onTap});

  final _PresetScene preset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.textPrimary.withValues(alpha: 0.10),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(15),
                  ),
                  child: CachedNetworkImage(
                    imageUrl: preset.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, _) =>
                        const ColoredBox(color: AppColors.surfaceElevated),
                    errorWidget: (_, _, _) => const ColoredBox(
                      color: AppColors.surfaceElevated,
                      child: Center(
                        child: Icon(
                          AppIcons.videocam,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: preset.title.toText(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                        fontWeight: AppStyle.w700,
                        letterSpacing: 0.4,
                        maxLine: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    6.width,
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1FAE5),
                        borderRadius: BorderRadius.circular(
                          AppStyle.radiusPill,
                        ),
                      ),
                      child: preset.tag.toText(
                        color: const Color(0xFF065F46),
                        fontSize: 9,
                        fontWeight: AppStyle.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillSegmentedControl<T> extends StatelessWidget {
  const _PillSegmentedControl({
    required this.leftValue,
    required this.rightValue,
    required this.leftLabel,
    required this.rightLabel,
    required this.selected,
    required this.onChanged,
    this.compact = false,
  });

  final T leftValue;
  final T rightValue;
  final String leftLabel;
  final String rightLabel;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Base44: grid grid-cols-2 gap-1 rounded-full border border-[#C59435]/20 p-1
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.20)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _PillSegment(
              label: leftLabel,
              selected: selected == leftValue,
              compact: compact,
              onTap: () => onChanged(leftValue),
            ),
          ),
          4.width,
          Expanded(
            child: _PillSegment(
              label: rightLabel,
              selected: selected == rightValue,
              compact: compact,
              onTap: () => onChanged(rightValue),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillSegment extends StatelessWidget {
  const _PillSegment({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryMuted : AppColors.clear,
      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 8 : 8),
          child: label.toText(
            color: selected ? AppColors.onPrimary : AppColors.textDisabled,
            fontSize: 11,
            fontWeight: AppStyle.w700,
            letterSpacing: 0.8,
            textAlign: TextAlign.center,
            maxLine: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

class _OutlinedActionButton extends StatelessWidget {
  const _OutlinedActionButton({
    required this.label,
    required this.icon,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: AppColors.clear,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppStyle.radiusPill),
              border: Border.all(
                color: AppColors.primaryMuted.withValues(alpha: 0.50),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: AppColors.primaryMuted),
                8.width,
                label.toText(
                  color: AppColors.primaryMuted,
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

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
    required this.dashWidth,
    required this.dashGap,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double dashWidth;
  final double dashGap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final rrect = RRect.fromRectAndRadius(
      Offset(strokeWidth / 2, strokeWidth / 2) &
          Size(size.width - strokeWidth, size.height - strokeWidth),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.radius != radius ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dashWidth != dashWidth ||
        oldDelegate.dashGap != dashGap;
  }
}

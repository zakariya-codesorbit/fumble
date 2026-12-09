import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/wait2_preset.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/ai_coins_badge.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/profile_actions.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';
import 'package:fumble/view/widgets/layout/profile_avatar.dart';
import 'package:fumble/view/widgets/media/ai_test_video_player.dart';

class Wait2PresetDetailArgs {
  const Wait2PresetDetailArgs({required this.presetId});

  final String presetId;
}

class _ThreadComment {
  const _ThreadComment({
    required this.name,
    required this.dateLabel,
    required this.body,
    this.photoUrl,
  });

  final String name;
  final String dateLabel;
  final String body;
  final String? photoUrl;
}

/// Wait 2 Fumble preset detail — Base44 `/wait/:id`.
class Wait2PresetDetailScreen extends ConsumerStatefulWidget {
  const Wait2PresetDetailScreen({super.key, required this.presetId});

  final String presetId;

  @override
  ConsumerState<Wait2PresetDetailScreen> createState() =>
      _Wait2PresetDetailScreenState();
}

class _Wait2PresetDetailScreenState
    extends ConsumerState<Wait2PresetDetailScreen> {
  final _commentController = TextEditingController();
  late final List<_ThreadComment> _comments;

  @override
  void initState() {
    super.initState();
    _comments = List<_ThreadComment>.from(
      _demoCommentsFor(widget.presetId),
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _comingSoon() => showAppToast(AppConstant.aiComingSoon);

  void _postComment() {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    final me = ref.read(currentUserProfileProvider).valueOrNull;
    setState(() {
      _comments.insert(
        0,
        _ThreadComment(
          name: me?.name.trim().isNotEmpty == true
              ? me!.name
              : (me?.firstName.trim().isNotEmpty == true
                    ? me!.firstName
                    : 'You'),
          dateLabel: 'Just now',
          body: text,
          photoUrl: me?.photoUrl,
        ),
      );
      _commentController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final preset =
        Wait2Presets.byId(widget.presetId) ?? Wait2Presets.all.first;
    final aiCoins =
        ref.watch(currentUserProfileProvider).valueOrNull?.aiCoins ?? 0;

    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        appBar: AppAppBar(
          title: preset.title,
          showBack: true,
          onBack: pop,
          headingBelowActions: true,
          titleFontSize: 20,
          titleFontWeight: AppStyle.w700,
          actions: [
            AiCoinsBadge(
              count: aiCoins,
              onTap: ProfileActions.showAiImageComingSoon,
            ),
          ],
        ),
        body: Stack(
          children: [
            // Base44: h-64 faded hero
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 256,
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 0.30,
                      child: CachedNetworkImage(
                        imageUrl: preset.imageUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) =>
                            const ColoredBox(color: AppColors.background),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.background.withValues(alpha: 0.35),
                            AppColors.background.withValues(alpha: 0.70),
                            AppColors.background,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                const SizedBox(height: 12),
                // Base44: mt-3 text-sm muted subtitle
                preset.subtitle.toText(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: AppStyle.w400,
                  lineHeight: 1.4,
                ),
                const SizedBox(height: 4),
                AppConstant.wait2PresetDetailHint.toText(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: AppStyle.w400,
                ),
                // Same horizontal edges as THE THREAD (ListView padding 20)
                const SizedBox(height: 28),
                Column(
                  children: [
                    _GenerateVideoButton(onTap: _comingSoon),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primaryMuted.withValues(
                            alpha: 0.30,
                          ),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: AiTestVideoPlayer(
                        url: preset.videoUrl,
                        posterImageUrl: preset.imageUrl,
                        aspectRatio: AppConstant.wait2AspectRatio,
                        fit: BoxFit.contain,
                        backgroundColor: AppColors.background,
                        borderRadius: BorderRadius.circular(15),
                        showBorder: false,
                        autoPlay: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ShareWithFumbleButton(onTap: _comingSoon),
                  ],
                ),
                const SizedBox(height: 32),
                _ThreadCard(
                  comments: _comments,
                  controller: _commentController,
                  onPost: _postComment,
                ),
                const SizedBox(height: 24),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

List<_ThreadComment> _demoCommentsFor(String presetId) {
  switch (presetId) {
    case 'defiant-boxer':
      return const [
        _ThreadComment(
          name: 'Anmol Singh',
          dateLabel: '26 Nov',
          body: 'Yup. Third round I figured him out',
          photoUrl:
              'https://media.base44.com/images/public/6a789d07ec305ded14034c10/8aaee793a_generated_image.png',
        ),
        _ThreadComment(
          name: 'David Kim',
          dateLabel: '26 Nov',
          body: 'Whoa. Thats you Anmol?! Haha',
          photoUrl:
              'https://base44.app/api/apps/6a789d07ec305ded14034c10/files/mp/public/6a789d07ec305ded14034c10/06fcb3b50_david-kim.png',
        ),
      ];
    case 'puppy-attack':
      return const [
        _ThreadComment(
          name: 'Sarah Johnson',
          dateLabel: '24 Nov',
          body: 'This is the cutest thing I’ve ever seen',
        ),
        _ThreadComment(
          name: 'Jason Williams',
          dateLabel: '24 Nov',
          body: 'I want to be buried in puppies too',
        ),
      ];
    case 'lone-cowboy':
      return const [
        _ThreadComment(
          name: 'Marcus Lee',
          dateLabel: '22 Nov',
          body: 'Ride off into the sunset energy',
        ),
      ];
    case 'flamengo-dancer':
      return const [
        _ThreadComment(
          name: 'Shirley Friedman',
          dateLabel: '20 Nov',
          body: 'The feathers! The drums! Incredible.',
        ),
      ];
    default:
      return const [];
  }
}

class _GenerateVideoButton extends StatelessWidget {
  const _GenerateVideoButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Base44: solid #D9A52A + clapperboard + GENERATE VIDEO
    const labelColor = Color(0xFF000000);
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: AppColors.primaryMuted,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppStyle.radiusPill),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.movie_creation_outlined,
                  size: 16,
                  color: labelColor,
                ),
                8.width,
                AppConstant.generateVideo.toText(
                  color: labelColor,
                  fontSize: 12,
                  fontWeight: AppStyle.w700,
                  letterSpacing: 1.44,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareWithFumbleButton extends StatelessWidget {
  const _ShareWithFumbleButton({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(AppStyle.radiusPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppStyle.radiusPill),
            border: Border.all(
              color: AppColors.primaryMuted.withValues(alpha: 0.50),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                AppIcons.share,
                size: 16,
                color: AppColors.primaryMuted,
              ),
              8.width,
              AppConstant.shareWithAFumble.toText(
                color: AppColors.primaryMuted,
                fontSize: 12,
                fontWeight: AppStyle.w700,
                letterSpacing: 1.44,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThreadCard extends StatelessWidget {
  const _ThreadCard({
    required this.comments,
    required this.controller,
    required this.onPost,
  });

  final List<_ThreadComment> comments;
  final TextEditingController controller;
  final VoidCallback onPost;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppConstant.playgroundTheThread.toText(
            color: AppColors.primary,
            fontSize: 12,
            fontWeight: AppStyle.w700,
            letterSpacing: 1.68,
          ),
          const SizedBox(height: 4),
          AppConstant.playgroundThreadHint.toText(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: AppStyle.w400,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 2,
                  maxLines: 4,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontFamily: AppStyle.fontFamily,
                  ),
                  cursorColor: AppColors.primaryMuted,
                  decoration: InputDecoration(
                    hintText: AppConstant.playgroundCommentHint,
                    hintStyle: TextStyle(
                      color: AppColors.textDisabled,
                      fontSize: 14,
                      fontFamily: AppStyle.fontFamily,
                    ),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.30),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppColors.primaryMuted,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final enabled = value.text.trim().isNotEmpty;
                  return Material(
                    color: enabled
                        ? AppColors.primaryMuted
                        : AppColors.primaryMuted.withValues(alpha: 0.40),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: enabled ? onPost : null,
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Icon(
                            Icons.send_outlined,
                            color: Color(0xFF000000),
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (comments.isEmpty)
            AppConstant.playgroundNoComments.toText(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: AppStyle.w500,
            )
          else
            for (var i = 0; i < comments.length; i++) ...[
              if (i > 0) const SizedBox(height: 16),
              _ThreadCommentTile(comment: comments[i]),
            ],
        ],
      ),
    );
  }
}

class _ThreadCommentTile extends StatelessWidget {
  const _ThreadCommentTile({required this.comment});

  final _ThreadComment comment;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProfileAvatar(
          photoUrl: comment.photoUrl,
          name: comment.name,
          size: 36,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: comment.name.toText(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: AppStyle.w700,
                      maxLine: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  comment.dateLabel.toText(
                    color: const Color(0xFF808080),
                    fontSize: 11,
                    fontWeight: AppStyle.w400,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              comment.body.toText(
                color: AppColors.textPrimary.withValues(alpha: 0.85),
                fontSize: 14,
                fontWeight: AppStyle.w400,
                lineHeight: 1.35,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

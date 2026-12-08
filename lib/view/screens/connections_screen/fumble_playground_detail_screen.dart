import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/connection.dart';
import 'package:fumble/data/models/playground_adventure.dart';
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

class FumblePlaygroundDetailArgs {
  const FumblePlaygroundDetailArgs({required this.adventureId});

  final String adventureId;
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

class FumblePlaygroundDetailScreen extends ConsumerStatefulWidget {
  const FumblePlaygroundDetailScreen({super.key, required this.adventureId});

  final String adventureId;

  @override
  ConsumerState<FumblePlaygroundDetailScreen> createState() =>
      _FumblePlaygroundDetailScreenState();
}

class _FumblePlaygroundDetailScreenState
    extends ConsumerState<FumblePlaygroundDetailScreen> {
  String? _selectedPeerUid;
  final _commentController = TextEditingController();
  late final List<_ThreadComment> _comments;

  @override
  void initState() {
    super.initState();
    _comments = List<_ThreadComment>.from(
      _demoCommentsFor(widget.adventureId),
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
    final adventure =
        PlaygroundAdventures.byId(widget.adventureId) ??
        PlaygroundAdventures.all.first;
    final connections =
        ref.watch(connectionsProvider).valueOrNull ?? const <Connection>[];
    final aiCoins =
        ref.watch(currentUserProfileProvider).valueOrNull?.aiCoins ?? 0;
    Connection? selected;
    for (final c in connections) {
      if (c.peerUid == _selectedPeerUid) {
        selected = c;
        break;
      }
    }
    final canGenerate = selected != null;
    final selectedLabel =
        selected == null ? AppConstant.pickAFumbleAbove : selected.name;

    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        appBar: AppAppBar(
          title: adventure.title,
          showBack: true,
          onBack: pop,
          headingBelowActions: true,
          titleFontSize: 18,
          titleFontWeight: AppStyle.w800,
          actions: [
            AiCoinsBadge(
              count: aiCoins,
              onTap: ProfileActions.showAiImageComingSoon,
            ),
          ],
        ),
        body: Stack(
          children: [
            // Base44: faded adventure art behind the picker.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 220,
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 0.30,
                      child: CachedNetworkImage(
                        imageUrl: adventure.imageUrl,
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
              padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 28.h),
              children: [
                AppConstant.whoAreYouFumblingWith.toText(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: AppStyle.w700,
                  letterSpacing: 1.4,
                  textAlign: TextAlign.start,
                ),
                14.height,
                _FumblePickerGrid(
                  connections: connections,
                  selectedPeerUid: _selectedPeerUid,
                  onSelect: (peerUid) =>
                      setState(() => _selectedPeerUid = peerUid),
                ),
                28.height,
                Center(
                  child: _SelectedFumbleAvatar(connection: selected),
                ),
                10.height,
                selectedLabel.toText(
                  color: AppColors.textPrimary,
                  fontSize: 17,
                  fontWeight: AppStyle.w700,
                  textAlign: TextAlign.center,
                ),
                18.height,
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: canGenerate ? _comingSoon : null,
                            style: ElevatedButton.styleFrom(
                              elevation: 0,
                              backgroundColor: AppColors.primaryMuted,
                              disabledBackgroundColor: AppColors.primaryMuted
                                  .withValues(alpha: 0.40),
                              foregroundColor: AppColors.onPrimary,
                              disabledForegroundColor: AppColors.onPrimary
                                  .withValues(alpha: 0.55),
                              minimumSize: Size(0, 46.h),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: EdgeInsets.symmetric(
                                horizontal: 28.w,
                                vertical: 14.h,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppStyle.radiusPill,
                                ),
                              ),
                            ),
                            child: AppConstant.generateAdventure.toText(
                              color: AppColors.onPrimary,
                              fontSize: 12,
                              fontWeight: AppStyle.w700,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        12.height,
                        // Base44: rounded-2xl border border-[#D9A52A]/30
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.primaryMuted.withValues(
                                alpha: 0.30,
                              ),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: AiTestVideoPlayer(
                            url: adventure.videoUrl,
                            posterImageUrl: adventure.imageUrl,
                            aspectRatio: 3 / 4,
                            fit: BoxFit.contain,
                            backgroundColor: AppColors.background,
                            borderRadius: BorderRadius.circular(15),
                            showBorder: false,
                          ),
                        ),
                        12.height,
                        _ShareWithFumbleButton(onTap: _comingSoon),
                      ],
                    ),
                  ),
                ),
                24.height,
                _ThreadCard(
                  comments: _comments,
                  controller: _commentController,
                  onPost: _postComment,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

List<_ThreadComment> _demoCommentsFor(String adventureId) {
  if (adventureId != 'moon_landing') return const [];
  return const [
    _ThreadComment(
      name: 'Anmol Singh',
      dateLabel: '28 Nov',
      body: 'Yup. The Eagles have landed! Haha.',
    ),
    _ThreadComment(
      name: 'Jason Williams',
      dateLabel: '28 Nov',
      body: 'Oh. we landed on the moon!? haha',
    ),
  ];
}

class _FumblePickerGrid extends StatelessWidget {
  const _FumblePickerGrid({
    required this.connections,
    required this.selectedPeerUid,
    required this.onSelect,
  });

  final List<Connection> connections;
  final String? selectedPeerUid;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    if (connections.isEmpty) {
      return AppConstant.pickAFumbleAbove.toText(
        color: AppColors.textSecondary,
        fontSize: 13,
        fontWeight: AppStyle.w500,
        textAlign: TextAlign.center,
      );
    }

    // Base44: grid grid-cols-3 gap-3
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: connections.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12.w,
        mainAxisSpacing: 12.h,
        childAspectRatio: 0.82,
      ),
      itemBuilder: (context, index) {
        final connection = connections[index];
        final selected = connection.peerUid == selectedPeerUid;
        return _FumblePickCard(
          name: connection.name,
          photoUrl: connection.photoUrl,
          selected: selected,
          onTap: () => onSelect(connection.peerUid),
        );
      },
    );
  }
}

class _FumblePickCard extends StatelessWidget {
  const _FumblePickCard({
    required this.name,
    this.photoUrl,
    this.selected = false,
    this.onTap,
  });

  final String name;
  final String? photoUrl;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Base44 selected: border-[#D9A52A] bg-[#D9A52A]/10
    // idle: border-white/10
    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: EdgeInsets.fromLTRB(8.w, 12.h, 8.w, 10.h),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primaryMuted.withValues(alpha: 0.10)
                : AppColors.clear,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppColors.primaryMuted
                  : AppColors.textPrimary.withValues(alpha: 0.10),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            children: [
              if ((photoUrl ?? '').trim().isEmpty)
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primary.withValues(alpha: 0.15),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    AppIcons.person,
                    color: AppColors.primary,
                    size: 28,
                  ),
                )
              else
                ProfileAvatar(photoUrl: photoUrl, name: name, size: 64),
              8.height,
              Expanded(
                child: name.toText(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: AppStyle.w600,
                  textAlign: TextAlign.center,
                  maxLine: 2,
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

class _SelectedFumbleAvatar extends StatelessWidget {
  const _SelectedFumbleAvatar({this.connection});

  final Connection? connection;

  @override
  Widget build(BuildContext context) {
    const size = 96.0;
    final hasPhoto = (connection?.photoUrl ?? '').trim().isNotEmpty;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withValues(alpha: 0.15),
        border: Border.all(
          color: connection == null
              ? AppColors.primary.withValues(alpha: 0.45)
              : AppColors.primaryMuted,
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: connection == null || !hasPhoto
          ? const Icon(
              AppIcons.person,
              color: AppColors.primary,
              size: 40,
            )
          : ProfileAvatar(
              photoUrl: connection!.photoUrl,
              name: connection!.name,
              size: size - 4,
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
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppStyle.radiusPill),
            border: Border.all(
              color: AppColors.primaryMuted.withValues(alpha: 0.50),
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                AppIcons.share,
                size: 18,
                color: AppColors.primaryMuted,
              ),
              8.width,
              AppConstant.shareWithAFumble.toText(
                color: AppColors.primaryMuted,
                fontSize: 12,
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
    // Base44: rounded-2xl border border-[#C59435]/25 bg-card p-4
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
            letterSpacing: 1.4,
          ),
          4.height,
          AppConstant.playgroundThreadHint.toText(
            color: AppColors.textSecondary,
            fontSize: 12,
            fontWeight: AppStyle.w400,
          ),
          12.height,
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
                    hintStyle: const TextStyle(
                      color: AppColors.textDisabled,
                      fontSize: 14,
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
              8.width,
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
                        child: Icon(
                          AppIcons.send,
                          color: AppColors.onPrimary,
                          size: 18,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          16.height,
          if (comments.isEmpty)
            AppConstant.playgroundNoComments.toText(
              color: AppColors.textSecondary,
              fontSize: 13,
              fontWeight: AppStyle.w500,
            )
          else
            for (var i = 0; i < comments.length; i++) ...[
              if (i > 0) 14.height,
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
        10.width,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: comment.name.toText(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: AppStyle.w700,
                      maxLine: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  comment.dateLabel.toText(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: AppStyle.w500,
                  ),
                ],
              ),
              2.height,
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

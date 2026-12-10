import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/user_block.dart';
import 'package:fumble/data/repositories/moderation_repository.dart';
import 'package:fumble/services/network/network_guard.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/app_error_state.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';
import 'package:fumble/view/widgets/layout/profile_avatar.dart';

class BlockedUsersScreen extends ConsumerStatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  ConsumerState<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends ConsumerState<BlockedUsersScreen> {
  static const _pageSize = 20;
  static const _shimmerCount = 6;

  final _scrollController = ScrollController();
  var _visibleCount = _pageSize;
  var _lastTotal = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels < position.maxScrollExtent - 240) return;
    if (_visibleCount >= _lastTotal) return;
    setState(() {
      _visibleCount = (_visibleCount + _pageSize).clamp(0, _lastTotal);
    });
  }

  Future<void> _unblock(UserBlock block) async {
    if (!await NetworkGuard.ensureOnline()) return;
    try {
      await ref.read(moderationRepositoryProvider).unblockUser(block.blockedUid);
      showAppToast(AppConstant.userUnblocked);
    } on ModerationException catch (e) {
      showAppToast(e.message, isError: true);
    } catch (_) {
      showAppToast(AppConstant.unblockUserFailed, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blockedAsync = ref.watch(blockedUsersProvider);

    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        appBar: const AppAppBar(
          title: AppConstant.blockedUsers,
          showBack: true,
        ),
        body: blockedAsync.when(
          loading: () => _BlockedUsersShimmerList(count: _shimmerCount),
          error: (_, _) => AppErrorState(
            onRetry: () => ref.invalidate(blockedUsersProvider),
          ),
          data: (blocks) {
            if (blocks.isEmpty) {
              return Padding(
                padding: EdgeInsets.all(28.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppConstant.blockedUsersEmpty.toText(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: AppStyle.w600,
                      textAlign: TextAlign.center,
                    ),
                    10.height,
                    AppConstant.blockedUsersEmptyBody.toText(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: AppStyle.w500,
                      textAlign: TextAlign.center,
                      maxLine: 3,
                    ),
                  ],
                ),
              );
            }

            _lastTotal = blocks.length;
            if (_visibleCount > blocks.length) {
              _visibleCount = blocks.length;
            }
            final pageCount = _visibleCount.clamp(0, blocks.length);
            final hasMore = pageCount < blocks.length;
            final itemCount = pageCount + (hasMore ? 1 : 0);

            return ListView.separated(
              controller: _scrollController,
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
              itemCount: itemCount,
              separatorBuilder: (_, _) => 8.height,
              itemBuilder: (context, index) {
                if (index >= pageCount) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    if (_visibleCount >= _lastTotal) return;
                    setState(() {
                      _visibleCount = (_visibleCount + _pageSize).clamp(
                        0,
                        _lastTotal,
                      );
                    });
                  });
                  return const _BlockedUserShimmerTile();
                }

                final block = blocks[index];
                final title = (block.blockedName?.isNotEmpty == true)
                    ? block.blockedName!
                    : (block.blockedEmail?.isNotEmpty == true)
                        ? block.blockedEmail!
                        : block.blockedUid;

                return _BlockedUserTile(
                  title: title,
                  photoUrl: block.photoUrl,
                  onUnblock: () => _unblock(block),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _BlockedUserTile extends StatelessWidget {
  const _BlockedUserTile({
    required this.title,
    required this.onUnblock,
    this.photoUrl,
  });

  final String title;
  final String? photoUrl;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          ProfileAvatar(
            photoUrl: photoUrl,
            name: title,
            size: 44,
          ),
          12.width,
          Expanded(
            child: title.toText(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: AppStyle.w600,
              maxLine: 1,
            ),
          ),
          8.width,
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onUnblock,
              borderRadius: BorderRadius.circular(20),
              child: Ink(
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.45),
                  ),
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: 14.w,
                  vertical: 8.h,
                ),
                child: AppConstant.unblockUser.toText(
                  color: AppColors.primary,
                  fontSize: 13,
                  fontWeight: AppStyle.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlockedUsersShimmerList extends StatelessWidget {
  const _BlockedUsersShimmerList({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
      itemCount: count,
      separatorBuilder: (_, _) => 8.height,
      itemBuilder: (_, _) => const _BlockedUserShimmerTile(),
    );
  }
}

class _BlockedUserShimmerTile extends StatelessWidget {
  const _BlockedUserShimmerTile();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceElevated,
      highlightColor: AppColors.textDisabled.withValues(alpha: 0.35),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                shape: BoxShape.circle,
              ),
            ),
            12.width,
            Expanded(
              child: Container(
                height: 14,
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            12.width,
            Container(
              width: 72,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

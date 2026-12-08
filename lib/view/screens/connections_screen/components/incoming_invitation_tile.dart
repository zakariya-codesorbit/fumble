import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/half_fumble.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/connections_screen/components/connection_ai_memory_banner.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/layout/profile_avatar.dart';

/// Inbound invitation shown to User B on the Half Fumble tab.
class IncomingInvitationTile extends StatelessWidget {
  const IncomingInvitationTile({
    super.key,
    required this.invitation,
    this.onTap,
    this.onAccept,
    this.onCancel,
    this.isBusy = false,
    this.aiImageUrl,
  });

  final HalfFumbleInvitation invitation;
  final VoidCallback? onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onCancel;
  final bool isBusy;
  final String? aiImageUrl;

  String _quotedNote(String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return '';
    if ((trimmed.startsWith('“') && trimmed.endsWith('”')) ||
        (trimmed.startsWith('"') && trimmed.endsWith('"'))) {
      return trimmed;
    }
    return '“$trimmed”';
  }

  @override
  Widget build(BuildContext context) {
    final moment = invitation.meetingDate ?? invitation.createdAt;
    final date = DateFormat('d MMMM yyyy').format(moment);
    final time = DateFormat('H:mm').format(moment);
    final place = invitation.meetingLocation?.trim() ?? '';
    final firstName = invitation.inviterName.trim().split(RegExp(r'\s+')).first;
    final status = AppConstant
        .wantToFumbleYou(
          firstName.isEmpty ? invitation.inviterName : firstName,
        )
        .toUpperCase();
    final note = invitation.personalNote?.trim() ?? '';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.20),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConnectionAiMemoryBanner(
            imageUrl: aiImageUrl,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(23),
            ),
          ),
          Material(
            color: AppColors.clear,
            child: InkWell(
              onTap: isBusy ? null : onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ProfileAvatar(
                          photoUrl: invitation.inviterPhotoUrl,
                          name: invitation.inviterName,
                          size: 44,
                        ),
                        12.width,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              invitation.inviterName.toText(
                                fontSize: 16,
                                fontWeight: AppStyle.w600,
                                maxLine: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              4.height,
                              status.toText(
                                fontSize: 11,
                                fontWeight: AppStyle.w600,
                                color: AppColors.primary,
                                letterSpacing: 0.8,
                                maxLine: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        8.width,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            date.toText(
                              fontSize: 12,
                              fontWeight: AppStyle.w500,
                              color: AppColors.textTertiary,
                            ),
                            2.height,
                            time.toText(
                              fontSize: 12,
                              fontWeight: AppStyle.w500,
                              color: AppColors.textTertiary,
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (place.isNotEmpty) ...[
                      12.height,
                      Row(
                        children: [
                          const Icon(
                            AppIcons.location,
                            size: 14,
                            color: AppColors.primaryMuted,
                          ),
                          6.width,
                          Expanded(
                            child: place.toText(
                              fontSize: 12,
                              fontWeight: AppStyle.w500,
                              color: AppColors.textSecondary,
                              maxLine: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (note.isNotEmpty) ...[
                      8.height,
                      _quotedNote(note).toText(
                        fontSize: 14,
                        fontWeight: AppStyle.w400,
                        color: AppColors.textPrimary.withValues(alpha: 0.90),
                        maxLine: 3,
                        overflow: TextOverflow.ellipsis,
                        lineHeight: 1.45,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isBusy ? null : onAccept,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      disabledForegroundColor:
                          AppColors.primary.withValues(alpha: 0.4),
                      side: BorderSide(
                        color: AppColors.primaryMuted.withValues(alpha: 0.50),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: AppConstant.acceptFumble.toText(
                      fontSize: 12,
                      fontWeight: AppStyle.w600,
                      color: isBusy
                          ? AppColors.primary.withValues(alpha: 0.4)
                          : AppColors.primary,
                    ),
                  ),
                ),
                8.width,
                Expanded(
                  child: OutlinedButton(
                    onPressed: isBusy ? null : onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      disabledForegroundColor:
                          AppColors.error.withValues(alpha: 0.4),
                      side: BorderSide(
                        color: AppColors.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: AppConstant.cancel.toText(
                      fontSize: 12,
                      fontWeight: AppStyle.w600,
                      color: isBusy
                          ? AppColors.error.withValues(alpha: 0.4)
                          : AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

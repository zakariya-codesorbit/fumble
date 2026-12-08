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
import 'package:fumble/view/widgets/inputs/phone_country_field.dart';
import 'package:fumble/view/widgets/layout/profile_avatar.dart';

class HalfFumbleTile extends StatelessWidget {
  const HalfFumbleTile({
    super.key,
    required this.halfFumble,
    this.onTap,
    this.aiImageUrl,
  });

  final HalfFumble halfFumble;
  final VoidCallback? onTap;
  final String? aiImageUrl;

  String get _statusText {
    switch (halfFumble.status) {
      case HalfFumbleStatus.declined:
        return 'Declined';
      case HalfFumbleStatus.expired:
        return 'Expired';
      case HalfFumbleStatus.revoked:
        return 'Cancelled';
      case HalfFumbleStatus.fumbled:
        return AppConstant.connectionsTabFumbled;
      case HalfFumbleStatus.pendingAcceptance:
      case HalfFumbleStatus.invitationSent:
      case HalfFumbleStatus.halfFumble:
        return AppConstant.halfFumbled(halfFumble.firstName);
    }
  }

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
    final moment = halfFumble.meetingDate ?? halfFumble.createdAt;
    final date = DateFormat('d MMMM yyyy').format(moment);
    final time = DateFormat('H:mm').format(moment);
    final place = halfFumble.meetingLocation?.trim() ?? '';
    final note = halfFumble.personalNote?.trim() ?? '';
    final status = _statusText.toUpperCase();
    final phoneDisplay = PhoneCountryField.formatDisplay(halfFumble.phone);

    return Material(
      color: AppColors.clear,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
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
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ProfileAvatar(
                          photoUrl: halfFumble.photoUrl,
                          name: halfFumble.name,
                          size: 44,
                        ),
                        12.width,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              halfFumble.name.toText(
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
                    if (phoneDisplay.isNotEmpty) ...[
                      12.height,
                      phoneDisplay.toText(
                        fontSize: 14,
                        fontWeight: AppStyle.w600,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.2,
                        maxLine: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    if (place.isNotEmpty) ...[
                      6.height,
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
            ],
          ),
        ),
      ),
    );
  }
}

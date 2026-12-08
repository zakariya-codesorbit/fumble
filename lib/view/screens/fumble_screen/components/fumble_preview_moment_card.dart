import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shimmer/shimmer.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/services/location/fumble_location_service.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/extention/widget_extension.dart';
import 'package:fumble/view/widgets/maps/fumble_moment_map.dart';

/// Date / time / location card for the fumble preview ("THE MOMENT").
class FumblePreviewMomentCard extends StatelessWidget {
  const FumblePreviewMomentCard({
    super.key,
    required this.dateLabel,
    required this.timeLabel,
    required this.locationLabel,
    this.locationPlaceholder = false,
    this.onLocationTap,
    this.onDateTap,
    this.mapLocation,
    this.mapQuery,
    this.locationEditAsText = false,
    this.showDateEditIcon = true,
    this.isLoading = false,
  });

  final String dateLabel;
  final String timeLabel;
  final String locationLabel;
  final bool locationPlaceholder;
  final VoidCallback? onLocationTap;
  final VoidCallback? onDateTap;

  /// When set, shows an OSM map pin under the location row.
  final FumbleLocation? mapLocation;

  /// Address fallback for Open in Maps when [mapLocation] is null (Base44).
  final String? mapQuery;

  /// Base44 Half/Fumbled moment uses gold "EDIT" text instead of a pencil.
  final bool locationEditAsText;

  /// When false, date stays tappable but no pencil icon is shown.
  final bool showDateEditIcon;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isLoading) ...[
            const _MomentShimmerBox(width: 96, height: 12, radius: 6),
            12.height,
            const _MomentShimmerBox(width: 160, height: 20, radius: 8),
            8.height,
            const _MomentShimmerBox(width: 72, height: 14, radius: 6),
            14.height,
            const Divider(height: 1, thickness: 1, color: AppColors.border),
            14.height,
            const Row(
              children: [
                _MomentShimmerBox(width: 18, height: 18, radius: 4),
                SizedBox(width: 8),
                Expanded(
                  child: _MomentShimmerBox(
                    width: double.infinity,
                    height: 14,
                    radius: 6,
                  ),
                ),
              ],
            ),
            14.height,
            const _MomentShimmerBox(
              width: double.infinity,
              height: 168,
              radius: 12,
            ),
          ] else ...[
            AppConstant.theMomentLabel.toText(
              // Base44: text-xs font-semibold uppercase tracking-[.2em]
              color: AppColors.primary,
              fontSize: 12,
              fontWeight: AppStyle.w600,
              letterSpacing: 2.4,
            ),
            2.height,
            Builder(
              builder: (context) {
                final dateRow = Row(
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: dateLabel.toText(
                              fontSize: 16,
                              fontWeight: AppStyle.w600,
                              color: AppColors.textPrimary,
                              maxLine: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (onDateTap != null && showDateEditIcon) ...[
                            8.width,
                            SvgPicture.asset(
                              AppIcons.iconEdit,
                              width: 16,
                              height: 16,
                              colorFilter: const ColorFilter.mode(
                                AppColors.textTertiary,
                                BlendMode.srcIn,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
                final editDate = onDateTap;
                if (editDate == null) return dateRow;
                return dateRow.onPress(editDate);
              },
            ),
            4.height,
            timeLabel.toText(
              fontSize: 14,
              fontWeight: AppStyle.w500,
              color: AppColors.textSecondary,
            ),
            10.height,
            const Divider(height: 1, thickness: 1, color: AppColors.border),
            14.height,
            Row(
              children: [
                Icon(AppIcons.location, size: 18, color: AppColors.primary),
                8.width,
                Expanded(
                  child: locationLabel.toText(
                    fontSize: 14,
                    fontWeight: AppStyle.w500,
                    color: locationPlaceholder
                        ? AppColors.textDisabled
                        : AppColors.textSecondary,
                    maxLine: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onLocationTap != null) ...[
                  8.width,
                  if (locationEditAsText)
                    AppConstant.editLabel.toText(
                      color: AppColors.primaryMuted,
                      fontSize: 11,
                      fontWeight: AppStyle.w700,
                      letterSpacing: 0.8,
                    )
                  else
                    SvgPicture.asset(
                      AppIcons.iconEdit,
                      width: 16,
                      height: 16,
                      colorFilter: const ColorFilter.mode(
                        AppColors.textTertiary,
                        BlendMode.srcIn,
                      ),
                    ),
                ],
              ],
            ).onPress(onLocationTap ?? () {}),
            if (mapLocation != null) ...[
              10.height,
              FumbleMomentMap(location: mapLocation!),
            ] else if ((mapQuery?.trim().isNotEmpty ?? false) &&
                !locationPlaceholder) ...[
              10.height,
              _OpenInMapsByQuery(query: mapQuery!.trim()),
            ],
          ],
        ],
      ),
    );
  }
}

class _OpenInMapsByQuery extends StatelessWidget {
  const _OpenInMapsByQuery({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppStyle.radiusMd),
        border: Border.all(
          color: AppColors.textPrimary.withValues(alpha: 0.10),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: AppConstant.openInMaps.toText(
              color: AppColors.primaryMuted,
              fontSize: 12,
              fontWeight: AppStyle.w600,
            ),
          ),
          Icon(
            Icons.open_in_new,
            size: 14,
            color: AppColors.primaryMuted,
          ),
        ],
      )
          .onPress(() => FumbleMomentMap.openQuery(query))
          .paddingSymmetric(horizontal: 16, vertical: 10),
    );
  }
}

class _MomentShimmerBox extends StatelessWidget {
  const _MomentShimmerBox({
    required this.width,
    required this.height,
    required this.radius,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceElevated,
      highlightColor: AppColors.textDisabled.withValues(alpha: 0.35),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

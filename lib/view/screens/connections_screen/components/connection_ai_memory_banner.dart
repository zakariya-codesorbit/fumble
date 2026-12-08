import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// AI Memory banner on connection list cards — 16:9 to match generated images.
class ConnectionAiMemoryBanner extends StatelessWidget {
  const ConnectionAiMemoryBanner({
    super.key,
    this.imageUrl,
    this.aspectRatio = 16 / 9,
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(14)),
  });

  final String? imageUrl;
  final double aspectRatio;
  final BorderRadius borderRadius;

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
        errorWidget: (_, _, _) => ColoredBox(
          color: AppColors.surfaceElevated,
          child: Center(
            child: Icon(
              AppIcons.autoAwesome,
              color: AppColors.primary,
              size: 28,
            ),
          ),
        ),
      );
    } else {
      media = ColoredBox(
        color: AppColors.surfaceElevated,
        child: Center(
          child: Icon(
            AppIcons.autoAwesome,
            color: AppColors.primary,
            size: 28,
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            media,
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.onPrimary.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(AppStyle.radiusPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      AppIcons.autoAwesome,
                      size: 12,
                      color: AppColors.primary,
                    ),
                    6.width,
                    AppConstant.aiMemoryLabel.toText(
                      color: AppColors.primary,
                      fontSize: 10,
                      fontWeight: AppStyle.w700,
                      letterSpacing: 1.1,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

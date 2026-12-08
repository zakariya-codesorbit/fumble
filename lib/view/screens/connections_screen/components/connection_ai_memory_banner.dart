import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// AI Memory banner on connection list cards — 16:9 to match generated images.
///
/// When [imageUrl] is empty, shows the Base44 empty state (sparkle +
/// "A MOMENT TO REMEMBER").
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
        placeholder: (_, _) => const _AiMemoryEmptyPlaceholder(),
        errorWidget: (_, _, _) => const _AiMemoryEmptyPlaceholder(),
      );
    } else {
      media = const _AiMemoryEmptyPlaceholder();
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            media,
            const Positioned(
              top: 12,
              left: 12,
              child: _AiMemoryPill(),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiMemoryPill extends StatelessWidget {
  const _AiMemoryPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
    );
  }
}

class _AiMemoryEmptyPlaceholder extends StatelessWidget {
  const _AiMemoryEmptyPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        // Base44 empty AI Memory plane — near-black, not elevated card mute.
        gradient: RadialGradient(
          center: Alignment(0, -0.15),
          radius: 0.95,
          colors: [
            Color(0xFF14110D),
            AppColors.background,
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              AppIcons.autoAwesome,
              color: AppColors.primary,
              size: 40,
            ),
            12.height,
            AppConstant.aiMomentToRemember.toText(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: AppStyle.w600,
              letterSpacing: 1.4,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

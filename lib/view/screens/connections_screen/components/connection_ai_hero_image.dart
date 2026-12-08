import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';

/// Landscape AI Memory hero — Base44 uses aspect-[16/10] + rounded-3xl gold border.
class ConnectionAiHeroImage extends StatelessWidget {
  const ConnectionAiHeroImage({
    super.key,
    this.imageUrl,
    this.aspectRatio = 16 / 10,
    this.onTap,
  });

  final String? imageUrl;

  /// Base44 contact detail hero is `aspect-[16/10]`.
  final double aspectRatio;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim() ?? '';
    final hasNetwork = url.isNotEmpty;

    Widget child;
    if (hasNetwork) {
      child = CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        width: double.infinity,
        height: double.infinity,
        placeholder: (_, _) => const _AiImagePlaceholder(),
        errorWidget: (_, _, _) => const _AiImagePlaceholder(),
      );
    } else {
      child = const _AiImagePlaceholder();
    }

    return Material(
      color: AppColors.clear,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.primaryMuted.withValues(alpha: 0.20),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _AiImagePlaceholder extends StatelessWidget {
  const _AiImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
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

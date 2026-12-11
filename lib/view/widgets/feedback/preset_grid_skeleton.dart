import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'package:fumble/core/theme/colors.dart';

/// Shimmering placeholder for a two-column preset grid while the first page of
/// a Firebase-driven catalog loads. Sized to match the real cards so the layout
/// does not jump when the data arrives. Non-scrolling: place it inside a parent
/// scroll view.
class PresetGridSkeleton extends StatelessWidget {
  const PresetGridSkeleton({
    super.key,
    required this.semanticsLabel,
    this.itemCount = 6,
    this.childAspectRatio = 0.72,
    this.spacing = 12,
    this.padding = EdgeInsets.zero,
  });

  final String semanticsLabel;
  final int itemCount;
  final double childAspectRatio;
  final double spacing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Shimmer.fromColors(
          baseColor: AppColors.surfaceElevated,
          highlightColor: AppColors.textDisabled.withValues(alpha: 0.35),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: padding,
            itemCount: itemCount,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              childAspectRatio: childAspectRatio,
            ),
            itemBuilder: (_, _) => DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fills the preset image area while a Storage photo is downloading.
class PresetImageShimmer extends StatelessWidget {
  const PresetImageShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceElevated,
      highlightColor: AppColors.textDisabled.withValues(alpha: 0.35),
      child: const ColoredBox(color: AppColors.surfaceElevated),
    );
  }
}

/// Stand-in for a preset detail screen while its Firestore document loads.
class PresetDetailSkeleton extends StatelessWidget {
  const PresetDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading preset',
      liveRegion: true,
      child: ExcludeSemantics(
        child: Shimmer.fromColors(
          baseColor: AppColors.surfaceElevated,
          highlightColor: AppColors.textDisabled.withValues(alpha: 0.35),
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            physics: const NeverScrollableScrollPhysics(),
            children: const [
              SizedBox(height: 16),
              _PresetBone(width: 168, height: 14),
              SizedBox(height: 10),
              _PresetBone(width: 240, height: 12),
              SizedBox(height: 28),
              _PresetBone(height: 280, radius: 16),
              SizedBox(height: 16),
              _PresetBone(height: 48, radius: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _PresetBone extends StatelessWidget {
  const _PresetBone({this.width, required this.height, this.radius = 6});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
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

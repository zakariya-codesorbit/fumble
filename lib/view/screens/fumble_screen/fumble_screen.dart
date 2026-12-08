import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/data/models/user_profile.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_actions.dart';
import 'package:fumble/view/screens/fumble_screen/present_identity_screen.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/ai_coins_badge.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/extention/widget_extension.dart';
import 'package:fumble/view/widgets/feedback/app_loader.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';
import 'package:fumble/view/widgets/qr/fumble_aura.dart';
import 'package:fumble/view/widgets/qr/fumble_qr_code.dart';

/// Home — animated share QR. Tap opens the scanner; double-tap presents identity.
class FumbleScreen extends ConsumerStatefulWidget {
  const FumbleScreen({super.key});

  @override
  ConsumerState<FumbleScreen> createState() => _FumbleScreenState();
}

class _FumbleScreenState extends ConsumerState<FumbleScreen> {
  UserProfile? _cached;
  var _cacheLoaded = false;
  var _locationBootstrapped = false;
  var _presentingIdentity = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCache());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_bootstrapLocation());
    });
  }

  Future<void> _loadCache() async {
    final profile = await FumbleActions.loadCachedProfile(ref);
    if (!mounted) return;
    setState(() {
      _cacheLoaded = true;
      _cached = profile;
    });
  }

  Future<void> _bootstrapLocation() async {
    if (!mounted || _locationBootstrapped) return;
    _locationBootstrapped = true;
    await FumbleActions.publishLocation(
      context: context,
      ref: ref,
      promptIfDenied: true,
    );
  }

  void _openPresentIdentity() {
    if (!_presentingIdentity) setState(() => _presentingIdentity = true);
  }

  void _closePresentIdentity() {
    if (_presentingIdentity) setState(() => _presentingIdentity = false);
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(currentUserProfileProvider).valueOrNull;
    final shareOverride = ref.watch(shareVisibilityProvider);

    ref.listen(currentUserProfileProvider, (_, next) {
      final profile = next.valueOrNull;
      if (profile == null || !mounted) return;
      if (ref.read(authServiceProvider).currentUser?.uid != profile.uid) {
        return;
      }
      setState(() => _cached = profile);
      final override = ref.read(shareVisibilityProvider);
      if (override != null &&
          profile.sharePhone == override.sharePhone &&
          profile.shareEmail == override.shareEmail &&
          profile.shareWhatsApp == override.shareWhatsApp) {
        ref.read(shareVisibilityProvider.notifier).state = null;
      }
      unawaited(
        FumbleActions.ensurePublicCreatedAt(ref: ref, profile: profile),
      );
    });

    var profile = live ?? _cached;
    if (profile != null && shareOverride != null) {
      profile = profile.copyWith(
        sharePhone: shareOverride.sharePhone,
        shareEmail: shareOverride.shareEmail,
        shareWhatsApp: shareOverride.shareWhatsApp,
      );
    }
    final payload = FumbleActions.qrPayload(profile);
    final code = profile?.fumbleCode.trim() ?? '';
    final aiCoins = profile?.aiCoins ?? 0;
    final qrKey = profile == null
        ? null
        : ValueKey('qr_${profile.uid}_${profile.name}');

    // Base44: Present identity stays inside the Fumble tab (header + bottom nav).
    if (_presentingIdentity) {
      return BaseScreenWidget(
        builder: (context) => ScaffoldContent(
          appBar: AppAppBar(
            title: AppConstant.brand,
            brandTitle: true,
            actions: [AiCoinsBadge(count: aiCoins)],
          ),
          body: PresentIdentityBody(
            payload: payload,
            code: code,
            loading: !_cacheLoaded && live == null,
            onReadTheirFumble: () => FumbleActions.openScanner(ref),
            onDone: _closePresentIdentity,
          ),
        ),
      );
    }

    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final topGap = constraints.maxHeight < 640 ? 16.0 : 48.0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: topGap),
                  AppConstant.readyTo.toText(
                    fontSize: 42,
                    fontWeight: AppStyle.w400,
                    lineHeight: 1.2,
                  ),
                  AppConstant.fumbleQuestion.toText(
                    color: AppColors.primary,
                    fontSize: 42,
                    fontWeight: AppStyle.w400,
                    lineHeight: 1.2,
                  ),
                  16.height,
                  AppConstant.tapTheQr.toText(
                    fontSize: 18,
                    color: AppColors.textSecondary,
                  ),
                  2.height,
                  AppConstant.readyToScan.toText(
                    fontSize: 18,
                    color: AppColors.textSecondary,
                  ),
                  Expanded(
                    child: payload == null
                        ? Center(
                            child: !_cacheLoaded && live == null
                                ? const AppLoader()
                                : AppConstant.completeProfile.toText(
                                    color: AppColors.textSecondary,
                                    fontSize: 14,
                                    textAlign: TextAlign.center,
                                  ),
                          )
                        : LayoutBuilder(
                            builder: (context, qrConstraints) {
                              final size = math
                                  .min(
                                    qrConstraints.maxWidth * 1.05,
                                    qrConstraints.maxHeight * 0.92,
                                  )
                                  .clamp(180.0, 520.0)
                                  .toDouble();
                              return Center(
                                child: FumbleAura(
                                  size: size,
                                  phase: FumbleAuraPhase.sharing,
                                  onTap: () => FumbleActions.openScanner(ref),
                                  onDoubleTap: _openPresentIdentity,
                                  child: FumbleQrCode(
                                    key: qrKey,
                                    data: payload,
                                    size: size * 0.68,
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ).paddingSymmetric(horizontal: 28.w);
            },
          ),
        ),
      ),
    );
  }
}

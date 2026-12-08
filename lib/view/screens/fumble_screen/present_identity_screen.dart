import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/user_profile.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_actions.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/ai_coins_badge.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/feedback/app_loader.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';

/// Base44 Present identity — brand chrome + QR card + Read / Done.
///
/// Prefer [PresentIdentityBody] inside the Fumble tab so bottom nav stays visible.
class PresentIdentityScreen extends ConsumerStatefulWidget {
  const PresentIdentityScreen({super.key});

  @override
  ConsumerState<PresentIdentityScreen> createState() =>
      _PresentIdentityScreenState();
}

class _PresentIdentityScreenState extends ConsumerState<PresentIdentityScreen> {
  UserProfile? _cached;
  var _cacheLoaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCache());
  }

  Future<void> _loadCache() async {
    final profile = await FumbleActions.loadCachedProfile(ref);
    if (!mounted) return;
    setState(() {
      _cacheLoaded = true;
      _cached = profile;
    });
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(currentUserProfileProvider).valueOrNull;
    final profile = live ?? _cached;
    final payload = FumbleActions.qrPayload(profile);
    final code = profile?.fumbleCode.trim() ?? '';
    final aiCoins = profile?.aiCoins ?? 0;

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
          onDone: pop,
        ),
      ),
    );
  }
}

/// In-tab Present identity — pixel-matched to Base44 section styles.
class PresentIdentityBody extends StatelessWidget {
  const PresentIdentityBody({
    super.key,
    required this.payload,
    required this.code,
    required this.onReadTheirFumble,
    required this.onDone,
    this.loading = false,
  });

  final String? payload;
  final String code;
  final VoidCallback onReadTheirFumble;
  final VoidCallback onDone;
  final bool loading;

  // Base44 tokens (live computed).
  static const _gold = Color(0xFFD9A52A);
  static const _heading = Color(0xFFF7F5EF);
  static const _muted = Color(0xFF9A9A9A);
  static const _done = Color(0xFF808080);

  @override
  Widget build(BuildContext context) {
    if (payload == null || code.isEmpty) {
      return Center(
        child: loading
            ? const AppLoader()
            : Text(
                AppConstant.completeProfile,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontFamily: AppStyle.fontFamily,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                ),
              ),
      );
    }

    // Base44: section px-8 pb-8 pt-6 → 24 / 32 / 32
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        children: [
          // text-xs font-semibold uppercase tracking-[.3em] text-[#D9A52A]
          Text(
            AppConstant.yourFumble,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _gold,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 3.6,
              height: 16 / 12,
              fontFamily: AppStyle.fontFamily,
              fontFamilyFallback: AppStyle.fontFamilyFallback,
            ),
          ),
          // mt-3
          const SizedBox(height: 14),
          // text-3xl font-semibold tracking-tight text-[#F7F5EF]
          Text(
            AppConstant.presentYourIdentity,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _heading,
              fontSize: 34,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.75,
              height: 36 / 30,
              fontFamily: AppStyle.fontFamily,
              fontFamilyFallback: AppStyle.fontFamilyFallback,
            ),
          ),
          // mt-3
          const SizedBox(height: 13),
          // max-w-xs text-sm leading-relaxed text-[#9A9A9A]
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              AppConstant.showThisToPerson,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _muted,
                fontSize: 14,
                fontWeight: FontWeight.w400,
                height: 22.75 / 14,
                fontFamily: AppStyle.fontFamily,
                fontFamilyFallback: AppStyle.fontFamilyFallback,
              ),
            ),
          ),
          // mt-8 before card
          const SizedBox(height: 32),
          _IdentityQrCard(payload: payload!, code: code),
          // mt-8 before actions
          const SizedBox(height: 32),
          // flex flex-col items-center gap-4
          Column(
            children: [
              _ReadTheirFumbleButton(onPressed: onReadTheirFumble),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: onDone,
                behavior: HitTestBehavior.opaque,
                child: Text(
                  AppConstant.done,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _done,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 20 / 14,
                    fontFamily: AppStyle.fontFamily,
                    fontFamilyFallback: AppStyle.fontFamilyFallback,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _IdentityQrCard extends StatelessWidget {
  const _IdentityQrCard({required this.payload, required this.code});

  final String payload;
  final String code;

  static const _cardFill = Color(0xFF0E0E0E);
  static const _codeColor = Color(0xFF9A9A9A);
  static const _gold = Color(0xFFD9A52A);

  @override
  Widget build(BuildContext context) {
    // max-w-[300px] rounded-[2rem] border border-[#D9A52A]/30 bg-[#0E0E0E] p-6
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _cardFill,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: _gold.withValues(alpha: 0.30)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // overflow-hidden rounded-2xl bg-white — QR fills plate
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: ColoredBox(
                    color: Colors.white,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: PrettyQrView.data(
                        data: payload,
                        errorCorrectLevel: QrErrorCorrectLevel.M,
                        decoration: const PrettyQrDecoration(
                          background: Colors.white,
                          shape: PrettyQrSmoothSymbol(
                            color: _gold,
                            roundFactor: 0,
                          ),
                          // quickchart margin=2
                          quietZone: PrettyQrQuietZone.modules(2),
                        ),
                      ),
                    ),
                  ),
                ),
                // mt-5
                const SizedBox(height: 20),
                // font-mono text-xs tracking-[.2em] text-[#9A9A9A]
                Text(
                  code,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _codeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 2.4,
                    height: 16 / 12,
                    fontFamily: 'Courier',
                    fontFamilyFallback: const [
                      'Courier New',
                      'monospace',
                      ...AppStyle.fontFamilyFallback,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReadTheirFumbleButton extends StatelessWidget {
  const _ReadTheirFumbleButton({this.onPressed});

  final VoidCallback? onPressed;

  static const _gold = Color(0xFFD9A52A);

  @override
  Widget build(BuildContext context) {
    // rounded-full bg-[#D9A52A] px-8 py-3 text-sm font-semibold text-black
    // gap-2, icon h-4 w-4 → 16
    return Material(
      color: _gold,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.qr_code_2_rounded,
                size: 16,
                color: Colors.black,
              ),
              const SizedBox(width: 8),
              Text(
                AppConstant.readTheirFumble,
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 20 / 14,
                  fontFamily: AppStyle.fontFamily,
                  fontFamilyFallback: AppStyle.fontFamilyFallback,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/view/screens/connections_screen/connection_detail_screen.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_actions.dart';
import 'package:fumble/view/screens/my_fumble_screen/components/ai_coins_badge.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/buttons/primary_button.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/app_loader.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';

/// Post-scan entry — once the connection is saved locally, shows the same
/// Full Fumble detail screen (Record / AI Image / AI Video + more menu).
class FumblePreviewScreen extends ConsumerStatefulWidget {
  const FumblePreviewScreen({super.key});

  @override
  ConsumerState<FumblePreviewScreen> createState() =>
      _FumblePreviewScreenState();
}

class _FumblePreviewScreenState extends ConsumerState<FumblePreviewScreen> {
  var _contactsOfferStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(FumblePreviewActions.loadDetails(ref));
      _maybeOfferAddToContacts();
    });
  }

  void _maybeOfferAddToContacts() {
    if (_contactsOfferStarted || !mounted) return;
    final saved = ref.read(fumbleNotifierProvider).connectionSaved;
    if (!saved) return;
    _contactsOfferStarted = true;
    unawaited(
      FumblePreviewActions.offerAddToDeviceContacts(
        context: context,
        ref: ref,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fumble = ref.watch(fumbleNotifierProvider);
    final preview = fumble.preview;
    final aiCoins =
        ref.watch(currentUserProfileProvider).valueOrNull?.aiCoins ?? 0;

    ref.listen(fumbleNotifierProvider, (previous, next) {
      final connected =
          !(previous?.connectionSaved ?? false) && next.connectionSaved;
      if (connected) {
        ref.refreshConnectionsLists();
        _maybeOfferAddToContacts();
      }
    });

    if (preview == null) {
      return BaseScreenWidget(
        builder: (context) => ScaffoldContent(
          appBar: AppAppBar(
            title: AppConstant.brand,
            brandTitle: true,
            showBack: true,
            onBack: () => FumblePreviewActions.cancel(ref),
          ),
          body: Center(
            child: PrimaryButton(
              buttonName: AppConstant.done,
              onPressed: () => FumblePreviewActions.cancel(ref),
            ),
          ),
        ),
      );
    }

    final peerUid = preview.peerUid.trim();
    final connectionsAsync = ref.watch(connectionsProvider);
    final connectionReady = fumble.connectionSaved &&
        peerUid.isNotEmpty &&
        connectionsAsync.maybeWhen(
          data: (list) => list.any((c) => c.peerUid == peerUid),
          orElse: () => false,
        );

    if (connectionReady) {
      return ConnectionDetailScreen(
        peerUid: peerUid,
        fromScanPreview: true,
      );
    }

    // Still connecting / syncing local card — same chrome as detail.
    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        appBar: AppAppBar(
          title: AppConstant.brand,
          brandTitle: true,
          showBack: true,
          onBack: () => FumblePreviewActions.cancel(ref),
          actions: [AiCoinsBadge(count: aiCoins)],
        ),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLoader(),
              const SizedBox(height: 16),
              AppConstant.loading.toText(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

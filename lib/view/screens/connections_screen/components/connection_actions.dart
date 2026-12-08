import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:fumble/core/navigation/app_routes.dart';
import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/connection.dart';
import 'package:fumble/services/contacts/device_contact_service.dart';
import 'package:fumble/services/network/connection_manager.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/connections_screen/add_someone_screen.dart';
import 'package:fumble/view/screens/connections_screen/components/moderation_actions.dart';
import 'package:fumble/view/screens/setting_screen/components/setting_actions.dart';
import 'package:fumble/view/widgets/dialogs/app_bottom_sheet.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';

/// List-level connection actions (open detail, remove, block, report).
abstract final class ConnectionActions {
  ConnectionActions._();

  static void openDetail(String peerUid) {
    push(AppRoutes.connectionDetail, arguments: peerUid);
  }

  static void openHalfFumbleDetail(String halfFumbleId) {
    push(AppRoutes.halfFumbleDetail, arguments: halfFumbleId);
  }

  /// Pick a device contact, then open Add Someone with fields prefilled.
  static Future<void> importPhoneContact(BuildContext context) async {
    const contacts = DeviceContactService();
    final permission = await contacts.ensurePermission(
      type: PermissionType.read,
    );
    if (!context.mounted) return;

    if (permission == ContactPermissionResult.permanentlyDenied) {
      await SettingActions.showConfirmSheet(
        context: context,
        title: AppConstant.contactsPermissionTitle,
        description: AppConstant.importContactsPermissionDesc,
        primaryCta: AppConstant.openSettings,
        destructive: false,
        onPrimaryTap: openAppSettings,
      );
      return;
    }
    if (permission != ContactPermissionResult.granted) {
      showAppToast(AppConstant.importContactsPermissionDesc, isError: true);
      return;
    }

    try {
      final picked = await contacts.pickContact();
      if (!context.mounted || picked == null) return;

      await push(
        AppRoutes.addSomeone,
        arguments: AddSomeoneArgs(
          name: picked.name,
          email: picked.email,
          phone: picked.phone,
          whatsApp: picked.phone,
        ),
      );
    } catch (e) {
      debugPrint('[Connections] import phone contact failed: $e');
      if (!context.mounted) return;
      showAppToast(AppConstant.somethingWrong, isError: true);
    }
  }

  /// Report / Block / Remove options for a connection profile.
  static Future<void> showActionsSheet({
    required BuildContext context,
    required WidgetRef ref,
    required Connection connection,
    bool popDetailOnSuccess = true,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      title: AppConstant.moreOptions,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ConnectionActionRow(
              icon: AppIcons.report,
              label: AppConstant.reportUser,
              onTap: () {
                Navigator.of(sheetContext).maybePop();
                ModerationActions.showReportSheet(
                  context: context,
                  ref: ref,
                  connection: connection,
                );
              },
            ),
            _ConnectionActionRow(
              icon: AppIcons.block,
              label: AppConstant.blockUser,
              onTap: () {
                Navigator.of(sheetContext).maybePop();
                ModerationActions.confirmBlock(
                  context: context,
                  ref: ref,
                  connection: connection,
                  popDetailOnSuccess: popDetailOnSuccess,
                );
              },
            ),
            _ConnectionActionRow(
              icon: AppIcons.deleteOutline,
              label: AppConstant.removeConnection,
              foreground: AppColors.error,
              onTap: () {
                Navigator.of(sheetContext).maybePop();
                confirmRemove(
                  context: context,
                  ref: ref,
                  connection: connection,
                  popOnSuccess: popDetailOnSuccess,
                );
              },
            ),
            8.height,
          ],
        );
      },
    );
  }

  static Future<void> confirmRemove({
    required BuildContext context,
    required WidgetRef ref,
    required Connection connection,
    bool popOnSuccess = false,
  }) {
    return SettingActions.showConfirmSheet(
      context: context,
      title: AppConstant.removeConnection,
      description: AppConstant.removeConnectionConfirm(connection.firstName),
      primaryCta: AppConstant.delete,
      destructive: true,
      onPrimaryTap: () => remove(
        ref: ref,
        connection: connection,
        popOnSuccess: popOnSuccess,
      ),
    );
  }

  static Future<void> confirmBlock({
    required BuildContext context,
    required WidgetRef ref,
    required Connection connection,
  }) {
    return ModerationActions.confirmBlock(
      context: context,
      ref: ref,
      connection: connection,
    );
  }

  static Future<void> report({
    required BuildContext context,
    required WidgetRef ref,
    required Connection connection,
  }) {
    return ModerationActions.showReportSheet(
      context: context,
      ref: ref,
      connection: connection,
    );
  }

  static Future<void> remove({
    required WidgetRef ref,
    required Connection connection,
    bool popOnSuccess = false,
  }) async {
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (uid == null) return;
    final wasOffline = !ConnectionManager().isConnected;
    try {
      await ref.read(connectionRepositoryProvider).removeConnectionForBoth(
            ownerUid: uid,
            peerUid: connection.peerUid,
          );
      showAppToast(
        wasOffline
            ? AppConstant.connectionRemovedOffline
            : AppConstant.connectionRemoved,
      );
      if (popOnSuccess) pop();
    } catch (e) {
      showAppToast(AppConstant.removeConnectionFailed, isError: true);
    }
  }
}

class _ConnectionActionRow extends StatelessWidget {
  const _ConnectionActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.foreground = AppColors.textPrimary,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.clear,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 14.h),
          child: Row(
            children: [
              Icon(icon, color: foreground, size: 22),
              14.width,
              Expanded(
                child: label.toText(
                  color: foreground,
                  fontSize: 16,
                  fontWeight: AppStyle.w500,
                ),
              ),
              Icon(
                AppIcons.chevronRight,
                color: foreground == AppColors.error
                    ? AppColors.error.withValues(alpha: 0.7)
                    : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/connection.dart';
import 'package:fumble/data/models/user_report.dart';
import 'package:fumble/data/repositories/moderation_repository.dart';
import 'package:fumble/services/network/connection_manager.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/setting_screen/components/setting_actions.dart';
import 'package:fumble/view/widgets/buttons/primary_button.dart';
import 'package:fumble/view/widgets/buttons/secondary_button.dart';
import 'package:fumble/view/widgets/dialogs/app_bottom_sheet.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';

/// Block / Report flows for connection profiles.
abstract final class ModerationActions {
  ModerationActions._();

  static Future<void> confirmBlock({
    required BuildContext context,
    required WidgetRef ref,
    required Connection connection,
    bool popDetailOnSuccess = false,
  }) {
    return SettingActions.showConfirmSheet(
      context: context,
      title: AppConstant.blockUser,
      description: AppConstant.blockUserConfirm(connection.firstName),
      primaryCta: AppConstant.blockUserCta,
      destructive: true,
      onPrimaryTap: () => block(
        ref: ref,
        connection: connection,
        popDetailOnSuccess: popDetailOnSuccess,
      ),
    );
  }

  static Future<void> block({
    required WidgetRef ref,
    required Connection connection,
    bool popDetailOnSuccess = false,
  }) async {
    if (!ConnectionManager().isConnected) {
      showAppToast(AppConstant.blockUserFailed, isError: true);
      return;
    }
    try {
      await ref.read(moderationRepositoryProvider).blockUser(
            peerUid: connection.peerUid,
            peerEmail: connection.email,
            peerName: connection.name,
            photoUrl: connection.photoUrl,
          );
      ref.invalidate(blockedUsersProvider);
      ref.refreshConnectionsLists();
      showAppToast(AppConstant.userBlocked);
      if (popDetailOnSuccess) pop();
    } on ModerationException catch (e) {
      showAppToast(e.message, isError: true);
    } catch (_) {
      showAppToast(AppConstant.blockUserFailed, isError: true);
    }
  }

  static Future<void> showReportSheet({
    required BuildContext context,
    required WidgetRef ref,
    required Connection connection,
  }) {
    return showAppBottomSheet<void>(
      context: context,
      title: AppConstant.reportUserTitle,
      builder: (sheetContext) {
        return _ReportSheetBody(
          connection: connection,
          onSubmitted: () {
            Navigator.of(sheetContext).maybePop();
          },
        );
      },
    );
  }
}

class _ReportSheetBody extends ConsumerStatefulWidget {
  const _ReportSheetBody({
    required this.connection,
    required this.onSubmitted,
  });

  final Connection connection;
  final VoidCallback onSubmitted;

  @override
  ConsumerState<_ReportSheetBody> createState() => _ReportSheetBodyState();
}

class _ReportSheetBodyState extends ConsumerState<_ReportSheetBody> {
  ReportReason? _reason;
  final _description = TextEditingController();
  var _submitting = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null) {
      showAppToast(AppConstant.reportReasonRequired, isError: true);
      return;
    }
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final note = widget.connection.note?.trim();
      await ref.read(moderationRepositoryProvider).submitReport(
            reportedUid: widget.connection.peerUid,
            reason: reason,
            description: _description.text,
            contentRef: {
              'type': 'connection',
              'peerUid': widget.connection.peerUid,
              if (note != null && note.isNotEmpty) 'noteSnippet': note.length > 120
                  ? '${note.substring(0, 120)}…'
                  : note,
              if (widget.connection.photoUrl != null)
                'photoUrl': widget.connection.photoUrl,
            },
          );
      showAppToast(AppConstant.reportSubmitted);
      widget.onSubmitted();
    } on ModerationException catch (e) {
      showAppToast(e.message, isError: true);
    } catch (_) {
      showAppToast(AppConstant.reportFailed, isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: 8.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppConstant.reportUserSubtitle.toText(
            color: AppColors.textSecondary,
            fontSize: 13,
            fontWeight: AppStyle.w500,
            maxLine: 4,
          ),
          16.height,
          ...ReportReason.values.map((reason) {
            final selected = _reason == reason;
            return InkWell(
              onTap: _submitting
                  ? null
                  : () => setState(() => _reason = reason),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 10.h),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: selected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      size: 22,
                    ),
                    12.width,
                    Expanded(
                      child: reason.label.toText(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: AppStyle.w500,
                        maxLine: 2,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          12.height,
          TextField(
            controller: _description,
            enabled: !_submitting,
            maxLines: 3,
            maxLength: 500,
            textInputAction: TextInputAction.done,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: AppStyle.w500,
            ),
            cursorColor: AppColors.primary,
            decoration: InputDecoration(
              hintText: AppConstant.reportDescriptionHint,
              hintStyle: TextStyle(
                color: AppColors.textDisabled,
                fontSize: 13,
                fontWeight: AppStyle.w500,
              ),
              filled: true,
              fillColor: AppColors.inputFill,
              counterStyle: TextStyle(
                color: AppColors.textDisabled,
                fontSize: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary),
              ),
            ),
          ),
          16.height,
          PrimaryButton(
            buttonName: AppConstant.reportSubmit,
            isLoading: _submitting,
            onPressed: _submitting ? null : _submit,
          ),
          10.height,
          SecondaryButton(
            buttonName: AppConstant.cancel,
            buttonColor: AppColors.textPrimary.withValues(alpha: 0.06),
            borderColor: AppColors.textPrimary.withValues(alpha: 0.06),
            buttonTextColor: AppColors.textPrimary,
            fontWeight: AppStyle.w600,
            onPressed:
                _submitting ? null : () => Navigator.of(context).maybePop(),
          ),
          8.height,
        ],
      ),
    );
  }
}

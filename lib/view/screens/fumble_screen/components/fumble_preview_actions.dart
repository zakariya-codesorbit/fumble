import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:fumble/data/models/fumble_preview.dart';
import 'package:fumble/data/repositories/fumble_code_repository.dart';
import 'package:fumble/services/contacts/device_contact_service.dart';
import 'package:fumble/services/location/fumble_location_service.dart';
import 'package:fumble/services/network/connection_manager.dart';
import 'package:fumble/services/speech/voice_memory_service.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/view/screens/setting_screen/components/setting_actions.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';

abstract final class FumblePreviewActions {
  FumblePreviewActions._();

  static Future<void> call(String? phone) async {
    final value = phone?.trim();
    if (value == null || value.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: value);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  static Future<void> text(String? phone) async {
    final value = phone?.trim();
    if (value == null || value.isEmpty) return;
    final uri = Uri(scheme: 'sms', path: value);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  static Future<void> whatsApp(String? phone) async {
    final digits = phone?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digits.isEmpty) return;
    final uri = Uri.parse('https://wa.me/$digits');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  static Future<void> loadDetails(WidgetRef ref) {
    return ref.read(fumbleNotifierProvider.notifier).loadPreviewDetails();
  }

  static void cancel(WidgetRef ref) {
    ref.read(fumbleNotifierProvider.notifier).cancel();
  }

  static Future<void> saveNoteAndFinish({
    required WidgetRef ref,
    required String note,
    String? fumblePlace,
  }) {
    return ref.read(fumbleNotifierProvider.notifier).saveNoteAndFinish(
          note: note,
          fumblePlace: fumblePlace,
        );
  }

  /// Toggles voice listening. Returns whether listening is active after the call.
  static Future<bool> toggleVoiceMemory({
    required BuildContext context,
    required WidgetRef ref,
    required TextEditingController noteController,
    required VoidCallback onChanged,
  }) async {
    final voice = ref.read(voiceMemoryServiceProvider);

    if (voice.isListening) {
      await voice.stop();
      onChanged();
      return false;
    }

    final result = await voice.start(
      currentNote: noteController.text,
      onTranscript: (text) {
        noteController.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
        onChanged();
      },
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          onChanged();
        }
      },
      onError: (_) => onChanged(),
    );

    if (!result.isOk) {
      if (result.failure == VoiceMemoryFailure.microphoneDenied ||
          result.failure == VoiceMemoryFailure.speechDenied) {
        if (context.mounted) {
          final isMic =
              result.failure == VoiceMemoryFailure.microphoneDenied;
          await SettingActions.showConfirmSheet(
            context: context,
            title: isMic
                ? AppConstant.micPermissionTitle
                : AppConstant.speechPermissionTitle,
            description: result.message,
            primaryCta: AppConstant.openSettings,
            destructive: false,
            onPrimaryTap: openAppSettings,
          );
        }
      } else {
        showAppToast(result.message, isError: true);
      }
      onChanged();
      return false;
    }

    onChanged();
    return true;
  }

  static Future<void> stopVoiceMemory(WidgetRef ref) async {
    await ref.read(voiceMemoryServiceProvider).stop();
  }

  /// After a successful Fumble, offer to save name (+ phone if shared).
  ///
  /// Waits briefly for online enrichment so phone can appear before the prompt.
  static Future<void> offerAddToDeviceContacts({
    required BuildContext context,
    required WidgetRef ref,
  }) async {
    var preview = await _waitForContactablePreview(ref);
    if (!context.mounted || preview == null) return;

    final name = preview.name.trim();
    if (name.isEmpty) return;

    final contactPreview = preview;
    final hasPhone = contactPreview.hasPhone;
    final display =
        contactPreview.firstName.isNotEmpty ? contactPreview.firstName : name;

    await SettingActions.showConfirmSheet(
      context: context,
      title: AppConstant.addToContactsTitle(display),
      description: hasPhone
          ? AppConstant.addToContactsWithPhoneDesc
          : AppConstant.addToContactsNameOnlyDesc,
      primaryCta: AppConstant.addToContactsCta,
      destructive: false,
      onPrimaryTap: () {
        unawaited(
          _saveDeviceContact(
            context: context,
            preview: contactPreview,
          ),
        );
      },
    );
  }

  static Future<FumblePreview?> _waitForContactablePreview(
    WidgetRef ref,
  ) async {
    final initial = ref.read(fumbleNotifierProvider);
    if (!initial.connectionSaved) return null;
    var preview = initial.preview;
    if (preview == null || !preview.isResolved) return null;

    final peerUid = preview.peerUid;
    if (ConnectionManager().isConnected &&
        !preview.enriched &&
        initial.isLoadingPreview) {
      final deadline = DateTime.now().add(const Duration(seconds: 4));
      while (DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final state = ref.read(fumbleNotifierProvider);
        if (state.preview?.peerUid != peerUid || !state.connectionSaved) {
          return null;
        }
        preview = state.preview;
        if (preview == null) return null;
        if (preview.enriched || !state.isLoadingPreview) break;
      }
    }

    final latest = ref.read(fumbleNotifierProvider);
    if (!latest.connectionSaved) return null;
    if (latest.preview?.peerUid != peerUid) return null;
    return latest.preview;
  }

  static Future<void> _saveDeviceContact({
    required BuildContext context,
    required FumblePreview preview,
  }) async {
    const contacts = DeviceContactService();
    final permission = await contacts.ensurePermission();
    if (!context.mounted) return;

    if (permission == ContactPermissionResult.permanentlyDenied) {
      await SettingActions.showConfirmSheet(
        context: context,
        title: AppConstant.contactsPermissionTitle,
        description: AppConstant.contactsPermissionDesc,
        primaryCta: AppConstant.openSettings,
        destructive: false,
        onPrimaryTap: openAppSettings,
      );
      return;
    }
    if (permission != ContactPermissionResult.granted) {
      showAppToast(AppConstant.contactsPermissionDesc, isError: true);
      return;
    }

    try {
      await contacts.saveFumbleContact(
        name: preview.name,
        phone: preview.phone,
        email: preview.email,
      );
      if (!context.mounted) return;
      showAppToast(AppConstant.addToContactsSuccess);
    } catch (e, st) {
      debugPrint('[DeviceContact] save failed: $e\n$st');
      if (!context.mounted) return;
      showAppToast(AppConstant.addToContactsFailed, isError: true);
    }
  }

  /// Meeting place for the preview location field + map pin.
  /// 1) Scanner GPS → geocode
  /// 2) Else peer published coords → geocode (same place saved to Firebase)
  ///
  /// Pass [peerUid] / [codes] before any `await` so [WidgetRef] is not used
  /// after dispose.
  static Future<({String? label, FumbleLocation? location})>
      resolveMeetingPlaceForPreview({
    required String peerUid,
    required FumbleCodeRepository codes,
  }) async {
    final ownCoords = await FumbleLocationService.currentLocation();
    if (ownCoords != null) {
      final label = await FumbleLocationService.placeLabel(ownCoords);
      final trimmed = label?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        debugPrint('[FumblePreview] meeting place from OWN GPS: $trimmed');
        return (label: trimmed, location: ownCoords);
      }
      debugPrint('[FumblePreview] own GPS ok but geocode empty — still pin map');
      return (label: null, location: ownCoords);
    }

    if (!ConnectionManager().isConnected) {
      debugPrint('[FumblePreview] offline — no peer location fallback');
      return (label: null, location: null);
    }
    final uid = peerUid.trim();
    if (uid.isEmpty) {
      debugPrint('[FumblePreview] peerUid empty — no peer location fallback');
      return (label: null, location: null);
    }

    try {
      final card = await codes.loadPublicProfile(uid);
      if (card == null) {
        debugPrint('[FumblePreview] peer profile null for $uid');
        return (label: null, location: null);
      }

      final peerCoords = card.fumbleLocation;
      if (peerCoords != null) {
        final label = await FumbleLocationService.placeLabel(peerCoords);
        final trimmed = label?.trim();
        if (trimmed != null && trimmed.isNotEmpty) {
          debugPrint('[FumblePreview] meeting place from PEER GPS: $trimmed');
          return (label: trimmed, location: peerCoords);
        }
        debugPrint('[FumblePreview] peer GPS ok but geocode empty — still pin map');
        return (label: null, location: peerCoords);
      } else {
        debugPrint('[FumblePreview] peer has no fumbleLocation');
      }

      final published = card.fumblePlace?.trim();
      if (published != null && published.isNotEmpty) {
        debugPrint('[FumblePreview] meeting place from peer fumblePlace: $published');
        return (label: published, location: null);
      }
      debugPrint('[FumblePreview] peer has no fumblePlace either');
    } catch (e) {
      debugPrint('[FumblePreview] peer location load failed → $e');
    }
    return (label: null, location: null);
  }
}

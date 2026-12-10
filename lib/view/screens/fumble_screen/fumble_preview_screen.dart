import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/services/location/fumble_location_service.dart';
import 'package:fumble/services/network/connection_manager.dart';
import 'package:fumble/services/speech/voice_memory_service.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_actions.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_memory_note.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_moment_card.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_record_memory.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_remember_prompt.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/buttons/primary_button.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/inputs/phone_country_field.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';
import 'package:fumble/view/widgets/profile/profile_card.dart';

class FumblePreviewScreen extends ConsumerStatefulWidget {
  const FumblePreviewScreen({super.key});

  @override
  ConsumerState<FumblePreviewScreen> createState() =>
      _FumblePreviewScreenState();
}

class _FumblePreviewScreenState extends ConsumerState<FumblePreviewScreen> {
  final _note = TextEditingController();
  final _location = TextEditingController();
  final _momentAt = DateTime.now();
  StreamSubscription<bool>? _connectivitySub;
  VoiceMemoryService? _voice;
  var _placeRequestId = 0;
  var _online = ConnectionManager().isConnected;
  var _hasNote = false;
  var _editingLocation = false;
  var _locationSeeded = false;
  var _listening = false;
  var _voiceStarting = false;
  var _contactsOfferStarted = false;
  FumbleLocation? _mapLocation;
  /// Baseline after scanner GPS auto-fill — Done enables when user edits.
  var _baselineLocation = '';

  bool get _locationDirty {
    final current = _location.text.trim();
    if (current.isEmpty || current == AppConstant.enterFumbleLocation) {
      return _baselineLocation.isNotEmpty;
    }
    return current != _baselineLocation;
  }

  bool get _canDone => _hasNote || _locationDirty;

  @override
  void initState() {
    super.initState();
    _voice = ref.read(voiceMemoryServiceProvider);
    _note.addListener(_onNoteChanged);
    _location.addListener(_onLocationChanged);
    _connectivitySub = ConnectionManager().connectionStream.listen((online) {
      if (!mounted) return;
      setState(() => _online = online);
      if (online) unawaited(FumblePreviewActions.loadDetails(ref));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(FumblePreviewActions.loadDetails(ref));
      unawaited(_resolveMeetingPlace());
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

  Future<void> _resolveMeetingPlace() async {
    if (_locationSeeded || !mounted) return;
    final requestId = ++_placeRequestId;
    final peerUid =
        ref.read(fumbleNotifierProvider).preview?.peerUid.trim() ?? '';
    final codes = ref.read(fumbleCodeRepositoryProvider);

    // Scanner GPS first; if off, geocode peer coords (same as Firebase save).
    final resolved = await FumblePreviewActions.resolveMeetingPlaceForPreview(
      peerUid: peerUid,
      codes: codes,
    );

    if (!mounted || requestId != _placeRequestId) return;
    final place = resolved.label?.trim();
    setState(() {
      if (place != null && place.isNotEmpty) {
        _location.text = place;
        _baselineLocation = place;
      }
      _mapLocation = resolved.location;
      _locationSeeded = true;
    });
  }

  void _onNoteChanged() {
    if (!mounted) return;
    final hasNote = _note.text.trim().isNotEmpty;
    if (hasNote == _hasNote) return;
    setState(() => _hasNote = hasNote);
  }

  void _onLocationChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _placeRequestId++;
    _connectivitySub?.cancel();
    _note.removeListener(_onNoteChanged);
    _location.removeListener(_onLocationChanged);
    unawaited(_voice?.stop());
    _note.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceMemory() async {
    final voice = _voice;
    if (voice == null || _voiceStarting) return;
    if (voice.isListening) {
      setState(() => _listening = false);
      await voice.stop();
      if (!mounted) return;
      setState(() => _listening = voice.isListening);
      return;
    }
    setState(() => _voiceStarting = true);
    final listening = await FumblePreviewActions.toggleVoiceMemory(
      context: context,
      ref: ref,
      noteController: _note,
      onChanged: () {
        if (!mounted) return;
        setState(() {
          _listening = voice.isListening;
          _hasNote = _note.text.trim().isNotEmpty;
          if (!voice.isListening) _voiceStarting = false;
        });
      },
    );
    if (!mounted) return;
    setState(() {
      _listening = listening;
      _voiceStarting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final fumble = ref.watch(fumbleNotifierProvider);
    final preview = fumble.preview;

    if (preview == null) {
      return BaseScreenWidget(
        builder: (context) => ScaffoldContent(
          body: Center(
            child: PrimaryButton(
              buttonName: AppConstant.done,
              onPressed: () => FumblePreviewActions.cancel(ref),
            ),
          ),
        ),
      );
    }

    ref.listen(fumbleNotifierProvider, (previous, next) {
      final peerChanged =
          previous?.preview?.peerUid != next.preview?.peerUid;
      final enriched = !(previous?.preview?.enriched ?? false) &&
          (next.preview?.enriched ?? false);
      final connected =
          !(previous?.connectionSaved ?? false) && next.connectionSaved;

      if (!_locationSeeded && (peerChanged || enriched || connected)) {
        unawaited(_resolveMeetingPlace());
      }

      // After connection succeeds, offer saving name (+ phone if shared).
      if (connected) _maybeOfferAddToContacts();
    });

    final showDetails = _online && preview.enriched;
    final showShimmer = _online && fumble.isLoadingPreview && !preview.enriched;
    final displayName = preview.firstName.isNotEmpty
        ? preview.firstName
        : preview.name;
    final dateLabel = DateFormat('d MMMM yyyy').format(_momentAt);
    final timeLabel = DateFormat('HH:mm').format(_momentAt);
    final hasLocation = _location.text.trim().isNotEmpty;
    final locationLabel = hasLocation
        ? _location.text.trim()
        : AppConstant.enterFumbleLocation;

    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        appBar: AppAppBar(
          title: AppConstant.brand,
          brandTitle: true,
          showBack: true,
          onBack: fumble.isSavingNote
              ? null
              : () => FumblePreviewActions.cancel(ref),
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    ProfileCardHeader(
                      name: preview.name,
                      eyebrow: AppConstant.youFumbled(
                        displayName,
                      ).toUpperCase(),
                      photoUrl: showDetails ? preview.photoUrl : null,
                      bio: showDetails ? preview.bio : null,
                      phone: showDetails
                          ? PhoneCountryField.formatDisplay(preview.phone)
                          : null,
                      hideBioWhenEmpty: true,
                      showEmail: false,
                      showContact: showDetails || showShimmer,
                      showActions: showDetails || showShimmer,
                      avatarLoading: showShimmer,
                      contactLoading: showShimmer,
                      emptyPhoneLabel: 'No phone number',
                      topSpacing: 8,
                      onCall: () => FumblePreviewActions.call(preview.phone),
                      onText: () => FumblePreviewActions.text(preview.phone),
                      onWhatsApp: () =>
                          FumblePreviewActions.whatsApp(preview.whatsApp),
                    ),
                    24.height,
                    if (_editingLocation)
                      _LocationEditor(
                        controller: _location,
                        enabled: !fumble.isSavingNote,
                        onDone: () => setState(() => _editingLocation = false),
                      )
                    else
                      FumblePreviewMomentCard(
                        dateLabel: dateLabel,
                        timeLabel: timeLabel,
                        locationLabel: locationLabel,
                        locationPlaceholder: !hasLocation,
                        mapLocation: _mapLocation,
                        onLocationTap: fumble.isSavingNote
                            ? null
                            : () => setState(() => _editingLocation = true),
                      ),
                    16.height,
                    FumblePreviewRememberPrompt(
                      message: AppConstant.youFumbledJustNow(displayName),
                    ),
                    16.height,
                    FumblePreviewRecordMemory(
                      isListening: _listening,
                      isStarting: _voiceStarting,
                      onTap: fumble.isSavingNote || _voiceStarting
                          ? null
                          : _toggleVoiceMemory,
                    ),
                    16.height,
                    FumblePreviewMemoryNote(
                      controller: _note,
                      enabled: !fumble.isSavingNote &&
                          !_listening &&
                          !_voiceStarting,
                    ),
                    40.height,
                  ],
                ),
              ),
            ),
            if (_canDone || _listening || _voiceStarting)
              Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 24.h),
                child: PrimaryButton(
                  buttonName: _listening || _voiceStarting
                      ? AppConstant.readingItMemory
                      : AppConstant.done,
                  onPressed: fumble.isSavingNote ||
                          _listening ||
                          _voiceStarting
                      ? null
                      : () => FumblePreviewActions.saveNoteAndFinish(
                          ref: ref,
                          note: _note.text,
                          fumblePlace: _location.text,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LocationEditor extends StatelessWidget {
  const _LocationEditor({
    required this.controller,
    required this.enabled,
    required this.onDone,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1.2),
      ),
      child: TextField(
        controller: controller,
        enabled: enabled,
        autofocus: true,
        cursorColor: AppColors.primary,
        onSubmitted: (_) => onDone(),
        onTapOutside: (_) => onDone(),
        style: TextStyle(
          fontSize: 14,
          color: AppColors.textSecondary,
          fontFamily: AppStyle.fontFamily,
          fontFamilyFallback: AppStyle.fontFamilyFallback,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          hintText: AppConstant.enterFumbleLocation,
          hintStyle: TextStyle(
            fontSize: 14,
            color: AppColors.textDisabled,
            fontFamily: AppStyle.fontFamily,
            fontFamilyFallback: AppStyle.fontFamilyFallback,
          ),
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

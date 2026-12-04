import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/data/models/connection.dart';
import 'package:fumble/services/network/connection_manager.dart';
import 'package:fumble/services/speech/voice_memory_service.dart';
import 'package:fumble/state/providers/app_providers.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/view/screens/connections_screen/components/connection_actions.dart';
import 'package:fumble/view/screens/connections_screen/components/connection_detail_actions.dart';
import 'package:fumble/view/screens/connections_screen/components/moderation_actions.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_actions.dart';
import 'package:fumble/view/screens/setting_screen/components/setting_actions.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_memory_note.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_moment_card.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_record_memory.dart';
import 'package:fumble/view/screens/fumble_screen/components/fumble_preview_remember_prompt.dart';
import 'package:fumble/view/widgets/base/base_screen_widget.dart';
import 'package:fumble/view/widgets/buttons/primary_button.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/app_error_state.dart';
import 'package:fumble/view/widgets/feedback/app_loader.dart';
import 'package:fumble/view/widgets/layout/app_app_bar.dart';
import 'package:fumble/view/widgets/profile/profile_card.dart';

class ConnectionDetailScreen extends ConsumerStatefulWidget {
  const ConnectionDetailScreen({super.key, required this.peerUid});

  final String peerUid;

  @override
  ConsumerState<ConnectionDetailScreen> createState() =>
      _ConnectionDetailScreenState();
}

class _ConnectionDetailScreenState
    extends ConsumerState<ConnectionDetailScreen> {
  final _note = TextEditingController();
  final _location = TextEditingController();
  StreamSubscription<bool>? _connectivitySub;
  VoiceMemoryService? _voice;
  var _extrasRequestId = 0;
  var _initializedNote = false;
  var _locationSeeded = false;
  var _seedingControllers = false;
  var _saving = false;
  var _editingLocation = false;
  var _listening = false;

  @override
  void initState() {
    super.initState();
    _voice = ref.read(voiceMemoryServiceProvider);
    _note.addListener(_onNoteEdited);
    _connectivitySub = ConnectionManager().connectionStream.listen((online) {
      if (!mounted || !online) return;
      unawaited(_loadPublicExtras());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadPublicExtras());
    });
  }

  @override
  void dispose() {
    _extrasRequestId++;
    _connectivitySub?.cancel();
    _note.removeListener(_onNoteEdited);
    unawaited(_voice?.stop());
    _note.dispose();
    _location.dispose();
    super.dispose();
  }

  void _onNoteEdited() {
    // Avoid setState while controllers are seeded from build().
    if (!mounted || _seedingControllers) return;
    setState(() {});
  }

  Future<void> _toggleVoiceMemory() async {
    final voice = _voice;
    if (voice == null) return;
    final listening = await FumblePreviewActions.toggleVoiceMemory(
      context: context,
      ref: ref,
      noteController: _note,
      onChanged: () {
        if (!mounted) return;
        setState(() => _listening = voice.isListening);
      },
    );
    if (!mounted) return;
    setState(() => _listening = listening);
  }

  Future<void> _loadPublicExtras() async {
    if (!mounted) return;
    final requestId = ++_extrasRequestId;
    final extras = await ConnectionDetailActions.loadPublicExtras(
      ref: ref,
      peerUid: widget.peerUid,
    );
    if (!mounted || requestId != _extrasRequestId) return;
    if (extras == null || _locationSeeded) return;
    final place = extras.location?.trim() ?? '';
    if (place.isEmpty) return;
    setState(() {
      _location.text = place;
      _locationSeeded = true;
    });
  }

  void _ensureSeeded(Connection connection) {
    _seedingControllers = true;
    try {
      if (!_initializedNote) {
        _note.text = connection.note?.trim() ?? '';
        _initializedNote = true;
      }
      if (_locationSeeded) return;
      // Meeting place only — not profile city (`connection.location`).
      final place = connection.fumblePlace?.trim() ?? '';
      if (place.isEmpty) return;
      _location.text = place;
      _locationSeeded = true;
    } finally {
      _seedingControllers = false;
    }
  }

  Future<void> _onSaveNote(Connection connection) async {
    if (_saving) return;
    setState(() => _saving = true);
    final ok = await ConnectionDetailActions.saveNoteAndPop(
      ref: ref,
      connection: connection,
      note: _note.text,
      fumblePlace: _location.text,
    );
    if (!mounted) return;
    if (!ok) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final connectionsAsync = ref.watch(connectionsProvider);

    return BaseScreenWidget(
      builder: (context) => ScaffoldContent(
        appBar: AppAppBar(
          title: AppConstant.brand,
          brandTitle: true,
          showBack: true,
          onBack: _saving ? null : pop,
          actions: [
            connectionsAsync.maybeWhen(
              data: (connections) {
                Connection? match;
                for (final c in connections) {
                  if (c.peerUid == widget.peerUid) {
                    match = c;
                    break;
                  }
                }
                if (match == null) return const SizedBox.shrink();
                final connection = match;
                return PopupMenuButton<String>(
                  icon: const Icon(AppIcons.more, color: AppColors.softGray),
                  color: AppColors.surfaceElevated,
                  onSelected: (value) {
                    switch (value) {
                      case 'report':
                        ModerationActions.showReportSheet(
                          context: context,
                          ref: ref,
                          connection: connection,
                        );
                      case 'block':
                        ModerationActions.confirmBlock(
                          context: context,
                          ref: ref,
                          connection: connection,
                          popDetailOnSuccess: true,
                        );
                      case 'remove':
                        SettingActions.showConfirmSheet(
                          context: context,
                          title: AppConstant.removeConnection,
                          description: AppConstant.removeConnectionConfirm(
                            connection.firstName,
                          ),
                          primaryCta: AppConstant.delete,
                          destructive: true,
                          onPrimaryTap: () => ConnectionActions.remove(
                            ref: ref,
                            connection: connection,
                            popOnSuccess: true,
                          ),
                        );
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'report',
                      child: AppConstant.reportUser.toText(
                        color: AppColors.white,
                        fontSize: 14,
                        fontWeight: AppStyle.w500,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'block',
                      child: AppConstant.blockUser.toText(
                        color: AppColors.white,
                        fontSize: 14,
                        fontWeight: AppStyle.w500,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'remove',
                      child: AppConstant.removeConnection.toText(
                        color: AppColors.error,
                        fontSize: 14,
                        fontWeight: AppStyle.w500,
                      ),
                    ),
                  ],
                );
              },
              orElse: () => const SizedBox.shrink(),
            ),
          ],
        ),
        body: connectionsAsync.when(
          loading: () => const AppLoader(),
          error: (e, _) =>
              AppErrorState(onRetry: () => ref.invalidate(connectionsProvider)),
          data: (connections) {
            Connection? match;
            for (final c in connections) {
              if (c.peerUid == widget.peerUid) {
                match = c;
                break;
              }
            }
            if (match == null) {
              return Center(
                child: AppConstant.connectionsEmptyTitle.toText(
                  fontSize: 14,
                  color: AppColors.softGray,
                ),
              );
            }
            final connection = match;
            _ensureSeeded(connection);

            final noteDirty =
                _note.text.trim() != (connection.note?.trim() ?? '');
            final savedPlace = connection.fumblePlace?.trim() ?? '';
            final currentPlace = _location.text.trim();
            final placeDirty =
                currentPlace != savedPlace &&
                currentPlace != AppConstant.enterFumbleLocation;
            final dirty = noteDirty || placeDirty;
            final displayName = connection.firstName.isNotEmpty
                ? connection.firstName
                : connection.name;
            final ownerUid =
                ref.read(authServiceProvider).currentUser?.uid ?? '';
            final youInitiated = connection.youInitiated(ownerUid);
            final fumbleLabel = youInitiated
                ? AppConstant.youFumbled(displayName)
                : AppConstant.fumbledYou(displayName);
            final noteEmpty = _note.text.trim().isEmpty;
            final rememberMessage = noteEmpty
                ? (youInitiated
                      ? AppConstant.rememberMomentEmptyYouInitiated(displayName)
                      : AppConstant.rememberMomentEmptyTheyInitiated(
                          displayName,
                        ))
                : (youInitiated
                      ? AppConstant.sharedMemoryYouInitiated(displayName)
                      : AppConstant.sharedMemoryTheyInitiated(displayName));
            final dateLabel = DateFormat('d MMMM yyyy')
                .format(connection.fumbledAt);
            final timeLabel = DateFormat('HH:mm').format(connection.fumbledAt);
            final hasLocation = _location.text.trim().isNotEmpty;
            final locationLabel = hasLocation
                ? _location.text.trim()
                : AppConstant.enterFumbleLocation;

            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        ProfileCardHeader(
                          name: connection.name,
                          eyebrow: fumbleLabel.toUpperCase(),
                          photoUrl: connection.photoUrl,
                          bio: connection.bio,
                          phone: connection.visiblePhone,
                          hideBioWhenEmpty: true,
                          showEmail: false,
                          emptyPhoneLabel: 'No phone number',
                          topSpacing: 8,
                          onCall: () => ConnectionDetailActions.call(
                            connection.visiblePhone,
                          ),
                          onText: () => ConnectionDetailActions.text(
                            connection.visiblePhone,
                          ),
                          onWhatsApp: () => ConnectionDetailActions.whatsApp(
                            connection.visibleWhatsApp,
                          ),
                        ),
                        24.height,
                        if (_editingLocation)
                          _LocationEditor(
                            controller: _location,
                            enabled: !_saving,
                            onDone: () =>
                                setState(() => _editingLocation = false),
                          )
                        else
                          FumblePreviewMomentCard(
                            dateLabel: dateLabel,
                            timeLabel: timeLabel,
                            locationLabel: locationLabel,
                            locationPlaceholder: !hasLocation,
                            mapLocation: connection.fumbleLocation,
                            onLocationTap: _saving
                                ? null
                                : () => setState(() => _editingLocation = true),
                          ),
                        16.height,
                        FumblePreviewRememberPrompt(message: rememberMessage),
                        16.height,
                        FumblePreviewRecordMemory(
                          isListening: _listening,
                          onTap: _saving ? null : _toggleVoiceMemory,
                        ),
                        16.height,
                        FumblePreviewMemoryNote(
                          controller: _note,
                          enabled: !_saving && !_listening,
                        ),
                        40.height,
                      ],
                    ),
                  ),
                ),
                if (dirty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(24, 8, 24, 24.h),
                    child: PrimaryButton(
                      buttonName: AppConstant.done,
                      onPressed: _saving ? null : () => _onSaveNote(connection),
                    ),
                  ),
              ],
            );
          },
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
        color: AppColors.navBar,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: controller,
        enabled: enabled,
        autofocus: true,
        cursorColor: AppColors.gold,
        onSubmitted: (_) => onDone(),
        onTapOutside: (_) => onDone(),
        style: TextStyle(
          fontSize: 14,
          color: AppColors.softGray,
          fontFamily: AppStyle.fontFamily,
          fontFamilyFallback: AppStyle.fontFamilyFallback,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          hintText: AppConstant.enterFumbleLocation,
          hintStyle: TextStyle(
            fontSize: 14,
            color: AppColors.softGrayDim,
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

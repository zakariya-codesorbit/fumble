import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:fumble/core/navigation/app_routes.dart';
import 'package:fumble/core/navigation/router_navigator.dart';
import 'package:fumble/state/notifiers/fumble_notifier.dart';

class ScannerState {
  const ScannerState({
    this.checkingPermission = true,
    this.permissionDenied = false,
  });

  final bool checkingPermission;
  final bool permissionDenied;

  ScannerState copyWith({
    bool? checkingPermission,
    bool? permissionDenied,
  }) {
    return ScannerState(
      checkingPermission: checkingPermission ?? this.checkingPermission,
      permissionDenied: permissionDenied ?? this.permissionDenied,
    );
  }
}

class ScannerNotifier extends AutoDisposeNotifier<ScannerState> {
  MobileScannerController? _controller;

  MobileScannerController get controller => _controller!;

  @override
  ScannerState build() {
    _controller = MobileScannerController(
      // Analyze every frame for the first hit; ignore repeats until value changes.
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
      formats: const [BarcodeFormat.qrCode],
    );
    ref.onDispose(() {
      _controller?.dispose();
      _controller = null;
    });
    Future.microtask(requestCameraPermission);
    return const ScannerState();
  }

  Future<void> requestCameraPermission() async {
    state = state.copyWith(checkingPermission: true);
    final status = await Permission.camera.request();
    _applyStatus(status);
  }

  /// Recheck after the user returns from Settings. Does not show the system prompt again.
  Future<void> refreshCameraPermission() async {
    if (!state.permissionDenied && !state.checkingPermission) return;
    final status = await Permission.camera.status;
    _applyStatus(status);
  }

  void _applyStatus(PermissionStatus status) {
    state = ScannerState(
      checkingPermission: false,
      permissionDenied: !status.isGranted,
    );
  }

  Future<bool> openSettings() => openAppSettings();

  Future<void> onDetect(BarcodeCapture capture) async {
    if (state.checkingPermission || state.permissionDenied) return;
    if (capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null) return;

    await controller.stop();
    final success =
        await ref.read(fumbleNotifierProvider.notifier).resolveScan(raw);
    if (success) {
      // New scan sets preview → detail/preview flow. Already-connected
      // navigates to connection detail inside resolveScan.
      final preview = ref.read(fumbleNotifierProvider).preview;
      if (preview != null) {
        replace(AppRoutes.fumblePreview);
      }
      return;
    }
    await controller.start();
  }
}

final scannerNotifierProvider =
    NotifierProvider.autoDispose<ScannerNotifier, ScannerState>(
  ScannerNotifier.new,
);

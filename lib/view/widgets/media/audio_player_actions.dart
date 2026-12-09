import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/dialogs/app_bottom_sheet.dart';
import 'package:fumble/view/widgets/dialogs/download_progress_dialog.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/feedback/custom_snackbar.dart';
import 'package:fumble/view/widgets/media/video_player_actions.dart';

/// Download + playback speed for voice-template audio.
abstract final class AudioPlayerActions {
  AudioPlayerActions._();

  static Future<void> showOptions({
    required BuildContext context,
    required AudioPlayer player,
    String? remoteUrl,
    File? localFile,
  }) {
    final hasRemote = (remoteUrl?.trim().isNotEmpty ?? false);
    final hasLocal = localFile != null && localFile.existsSync();

    return showAppBottomSheet<void>(
      context: context,
      title: AppConstant.voiceOptions,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _OptionRow(
              icon: Icons.download_rounded,
              label: AppConstant.wait2Download,
              enabled: hasRemote || hasLocal,
              onTap: () async {
                await Navigator.of(sheetContext).maybePop();
                if (!context.mounted) return;
                if (hasLocal) {
                  await shareLocal(file: localFile);
                } else if (hasRemote) {
                  await download(url: remoteUrl!.trim());
                }
              },
            ),
            _OptionRow(
              icon: Icons.slow_motion_video_rounded,
              label: AppConstant.wait2PlaybackSpeed,
              onTap: () async {
                await Navigator.of(sheetContext).maybePop();
                if (!context.mounted) return;
                await showPlaybackSpeedSheet(
                  context: context,
                  player: player,
                );
              },
            ),
          ],
        );
      },
    );
  }

  static Future<void> shareLocal({required File file}) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'audio/mp4')],
          text: AppConstant.wait2DownloadShareText,
        ),
      );
    } catch (_) {
      showAppToast(AppConstant.voiceDownloadFailed, isError: true);
    }
  }

  static Future<void> download({required String url}) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      showAppToast(AppConstant.voiceDownloadFailed, isError: true);
      return;
    }

    final progress = await showDownloadProgressDialog(
      message: AppConstant.voiceDownloading,
    );
    HttpClient? client;
    try {
      final uri = Uri.parse(trimmed);
      client = HttpClient();
      final request = await client.getUrl(uri);
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('HTTP ${response.statusCode}');
      }

      final contentLength = response.contentLength;
      final hasTotal = contentLength > 0;
      progress.value = DownloadProgress(
        received: 0,
        total: hasTotal ? contentLength : null,
        indeterminate: !hasTotal,
      );

      final ext = trimmed.contains('.mp3') ? 'mp3' : 'm4a';
      final file = File(
        '${Directory.systemTemp.path}/fumble_voice_'
        '${DateTime.now().millisecondsSinceEpoch}.$ext',
      );
      final sink = file.openWrite();
      var received = 0;
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        progress.value = DownloadProgress(
          received: received,
          total: hasTotal ? contentLength : null,
          indeterminate: !hasTotal,
        );
      }
      await sink.close();
      hideDownloadProgressDialog();
      await Future<void>.delayed(const Duration(milliseconds: 16));
      progress.dispose();

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: AppConstant.wait2DownloadShareText,
        ),
      );
    } catch (_) {
      hideDownloadProgressDialog();
      await Future<void>.delayed(const Duration(milliseconds: 16));
      progress.dispose();
      showAppToast(AppConstant.voiceDownloadFailed, isError: true);
    } finally {
      client?.close(force: true);
    }
  }

  static Future<void> showPlaybackSpeedSheet({
    required BuildContext context,
    required AudioPlayer player,
  }) {
    final current = player.speed;
    return showAppBottomSheet<void>(
      context: context,
      title: AppConstant.wait2PlaybackSpeed,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final speed in VideoPlayerActions.speeds)
              _OptionRow(
                icon: speed == current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                label: speed == 1.0
                    ? AppConstant.wait2SpeedNormal
                    : '${speed}x',
                onTap: () async {
                  await player.setSpeed(speed);
                  if (sheetContext.mounted) {
                    await Navigator.of(sheetContext).maybePop();
                  }
                  showAppToast(
                    AppConstant.wait2SpeedSet(
                      speed == 1.0 ? AppConstant.wait2SpeedNormal : '${speed}x',
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? AppColors.textPrimary : AppColors.textDisabled;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            14.width,
            label.toText(
              color: color,
              fontSize: 15,
              fontWeight: AppStyle.w500,
            ),
          ],
        ),
      ),
    );
  }
}

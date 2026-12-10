import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
import 'package:fumble/utils/constant.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/media/video_player_actions.dart';

/// AI Video Memory player. Only plays a real generated video URL when present.
class AiTestVideoPlayer extends StatefulWidget {
  const AiTestVideoPlayer({
    super.key,
    this.url,
    this.posterImageUrl,
    this.aspectRatio = 3 / 4,
    this.fillsParent = false,
    this.fit = BoxFit.cover,
    this.backgroundColor,
    this.borderRadius,
    this.showBorder = true,
    this.autoPlay = false,
    this.onMoreTap,
    this.showMoreOptions = true,
  });

  final String? url;
  final String? posterImageUrl;

  /// Portrait frame by default (3:4), matching AI video memory design.
  final double aspectRatio;

  /// When true, expand to parent (e.g. Wait 2 Base44 full-width max-height
  /// preview) instead of locking to [aspectRatio].
  final bool fillsParent;

  /// Use [BoxFit.contain] to center portrait video with letterboxing.
  final BoxFit fit;
  final Color? backgroundColor;
  final BorderRadius? borderRadius;
  final bool showBorder;

  /// Start playback once the stream is ready (muted off — user can mute).
  final bool autoPlay;

  /// Optional override for the ⋮ menu. When null, built-in Download /
  /// Playback speed / PiP actions are used.
  final VoidCallback? onMoreTap;
  final bool showMoreOptions;

  @override
  State<AiTestVideoPlayer> createState() => _AiTestVideoPlayerState();
}

class _AiTestVideoPlayerState extends State<AiTestVideoPlayer> {
  static const _initTimeout = Duration(seconds: 25);
  static const _uiThrottle = Duration(milliseconds: 200);

  VideoPlayerController? _controller;
  var _ready = false;
  var _failed = false;
  var _buffering = false;
  var _initializing = false;

  Duration _lastReportedPosition = Duration.zero;
  var _lastPlaying = false;
  DateTime _lastUiUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  String get _url => widget.url?.trim() ?? '';
  bool get _hasUrl => _url.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(covariant AiTestVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _disposeController();
      _ready = false;
      _failed = false;
      _buffering = false;
      _init();
    }
  }

  Future<void> _init() async {
    if (!_hasUrl) return;

    setState(() {
      _initializing = true;
      _failed = false;
      _ready = false;
      _buffering = true;
    });

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(_url),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    controller.addListener(_onTick);

    try {
      await controller.setLooping(true);
      await controller.initialize().timeout(_initTimeout);
      if (!mounted || _controller != controller) return;

      // Nudge first frame so the surface isn't blank while paused.
      await controller.seekTo(Duration.zero);
      if (!mounted || _controller != controller) return;

      setState(() {
        _ready = true;
        _failed = false;
        _initializing = false;
        _buffering = controller.value.isBuffering;
      });

      if (widget.autoPlay) {
        unawaited(controller.play());
      }
    } on TimeoutException {
      if (!mounted || _controller != controller) return;
      _disposeController();
      setState(() {
        _failed = true;
        _ready = false;
        _initializing = false;
        _buffering = false;
      });
    } catch (_) {
      if (!mounted || _controller != controller) return;
      _disposeController();
      setState(() {
        _failed = true;
        _ready = false;
        _initializing = false;
        _buffering = false;
      });
    }
  }

  Future<void> _retry() async {
    _disposeController();
    await _init();
  }

  void _onTick() {
    final controller = _controller;
    if (!mounted || controller == null) return;

    final value = controller.value;
    if (value.hasError) {
      setState(() {
        _failed = true;
        _ready = false;
        _initializing = false;
        _buffering = false;
      });
      return;
    }

    final buffering = value.isBuffering;
    final playing = value.isPlaying;
    final now = DateTime.now();
    final positionDelta =
        (value.position - _lastReportedPosition).inMilliseconds.abs();
    final flagChanged =
        buffering != _buffering || playing != _lastPlaying;
    final positionChanged = positionDelta >= 250;

    if (!flagChanged && !positionChanged) return;
    if (!flagChanged && now.difference(_lastUiUpdate) < _uiThrottle) return;

    _lastPlaying = playing;
    _lastReportedPosition = value.position;
    _lastUiUpdate = now;

    setState(() {
      _buffering = buffering;
    });
  }

  void _disposeController() {
    final controller = _controller;
    _controller = null;
    controller?.removeListener(_onTick);
    controller?.dispose();
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _togglePlay() {
    final controller = _controller;
    if (!_ready || controller == null) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      unawaited(controller.play());
    }
  }

  void _toggleMute() {
    final controller = _controller;
    if (controller == null) return;
    final muted = controller.value.volume == 0;
    controller.setVolume(muted ? 1 : 0);
  }

  Future<void> _handleMoreTap() async {
    if (widget.onMoreTap != null) {
      widget.onMoreTap!();
      return;
    }
    if (!_hasUrl) return;
    await VideoPlayerActions.showOptions(
      context: context,
      controller: _controller,
      videoUrl: _url,
    );
  }

  Future<void> _openFullscreen() async {
    final controller = _controller;
    if (!_ready || controller == null) return;

    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        barrierColor: AppColors.background,
        pageBuilder: (_, _, _) => _AiFullscreenVideoPage(
          controller: controller,
          videoUrl: _url,
          posterImageUrl: widget.posterImageUrl,
          onMoreTap: widget.onMoreTap,
          showMoreOptions: widget.showMoreOptions,
        ),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final moreTap =
        _hasUrl && widget.showMoreOptions ? _handleMoreTap : null;
    final surface = _VideoSurface(
      controller: _controller,
      ready: _ready,
      failed: _failed,
      buffering: _buffering || _initializing,
      hasVideoUrl: _hasUrl,
      posterImageUrl: widget.posterImageUrl,
      fit: widget.fit,
      backgroundColor: widget.backgroundColor ?? AppColors.background,
      borderRadius: widget.borderRadius ?? BorderRadius.circular(14),
      showBorder: widget.showBorder,
      onPlayTap: _ready ? _togglePlay : null,
      onMuteTap: _ready ? _toggleMute : null,
      onFullscreenTap: _ready ? _openFullscreen : null,
      onMoreTap: _ready ? moreTap : null,
      onRetry: _failed ? _retry : null,
      fullscreenIcon: Icons.fullscreen_rounded,
    );
    if (widget.fillsParent) {
      return SizedBox.expand(child: surface);
    }
    return AspectRatio(
      aspectRatio: widget.aspectRatio,
      child: surface,
    );
  }
}

class _AiFullscreenVideoPage extends StatefulWidget {
  const _AiFullscreenVideoPage({
    required this.controller,
    required this.videoUrl,
    this.posterImageUrl,
    this.onMoreTap,
    this.showMoreOptions = true,
  });

  final VideoPlayerController controller;
  final String videoUrl;
  final String? posterImageUrl;
  final VoidCallback? onMoreTap;
  final bool showMoreOptions;

  @override
  State<_AiFullscreenVideoPage> createState() => _AiFullscreenVideoPageState();
}

class _AiFullscreenVideoPageState extends State<_AiFullscreenVideoPage> {
  static const _uiThrottle = Duration(milliseconds: 200);

  var _buffering = false;
  Duration _lastReportedPosition = Duration.zero;
  var _lastPlaying = false;
  DateTime _lastUiUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _buffering = widget.controller.value.isBuffering;
    widget.controller.addListener(_onTick);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _onTick() {
    if (!mounted) return;
    final value = widget.controller.value;
    final buffering = value.isBuffering;
    final playing = value.isPlaying;
    final now = DateTime.now();
    final positionDelta =
        (value.position - _lastReportedPosition).inMilliseconds.abs();
    final flagChanged =
        buffering != _buffering || playing != _lastPlaying;
    final positionChanged = positionDelta >= 250;

    if (!flagChanged && !positionChanged) return;
    if (!flagChanged && now.difference(_lastUiUpdate) < _uiThrottle) return;

    _lastPlaying = playing;
    _lastReportedPosition = value.position;
    _lastUiUpdate = now;
    setState(() => _buffering = buffering);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTick);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _togglePlay() {
    final controller = widget.controller;
    if (!controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      unawaited(controller.play());
    }
  }

  void _toggleMute() {
    final muted = widget.controller.value.volume == 0;
    widget.controller.setVolume(muted ? 1 : 0);
  }

  Future<void> _handleMoreTap() async {
    if (widget.onMoreTap != null) {
      widget.onMoreTap!();
      return;
    }
    await VideoPlayerActions.showOptions(
      context: context,
      controller: widget.controller,
      videoUrl: widget.videoUrl,
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.controller.value;
    final size = value.isInitialized ? value.size : Size.zero;
    final videoAspect = size.width > 0 && size.height > 0
        ? size.width / size.height
        : 9 / 16;
    final moreTap = widget.showMoreOptions ? _handleMoreTap : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: videoAspect,
                child: _VideoSurface(
                  controller: widget.controller,
                  ready: value.isInitialized,
                  failed: value.hasError,
                  buffering: _buffering || !value.isInitialized,
                  hasVideoUrl: true,
                  posterImageUrl: widget.posterImageUrl,
                  fit: BoxFit.contain,
                  backgroundColor: AppColors.background,
                  borderRadius: BorderRadius.zero,
                  showBorder: false,
                  onPlayTap: _togglePlay,
                  onMuteTap: _toggleMute,
                  onFullscreenTap: () => Navigator.of(context).pop(),
                  onMoreTap: moreTap,
                  fullscreenIcon: Icons.fullscreen_exit_rounded,
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppColors.textPrimary,
                  size: 28,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoSurface extends StatelessWidget {
  const _VideoSurface({
    required this.controller,
    required this.ready,
    required this.failed,
    required this.buffering,
    required this.hasVideoUrl,
    required this.fullscreenIcon,
    required this.fit,
    required this.backgroundColor,
    this.onPlayTap,
    this.onMuteTap,
    this.onFullscreenTap,
    this.onMoreTap,
    this.onRetry,
    this.posterImageUrl,
    this.borderRadius = BorderRadius.zero,
    this.showBorder = false,
  });

  final VideoPlayerController? controller;
  final bool ready;
  final bool failed;
  final bool buffering;
  final bool hasVideoUrl;
  final String? posterImageUrl;
  final BoxFit fit;
  final Color backgroundColor;
  final BorderRadius borderRadius;
  final bool showBorder;
  final VoidCallback? onPlayTap;
  final VoidCallback? onMuteTap;
  final VoidCallback? onFullscreenTap;
  final VoidCallback? onMoreTap;
  final VoidCallback? onRetry;
  final IconData fullscreenIcon;

  static String _formatDuration(Duration d) {
    final total = d.inSeconds;
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  double _progressOf(Duration part, Duration total) {
    if (total.inMilliseconds <= 0) return 0;
    return (part.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final value = controller?.value;
    final duration = value?.duration ?? Duration.zero;
    final position = value?.position ?? Duration.zero;
    final progress = _progressOf(position, duration);
    final bufferedEnd = (value?.buffered.isNotEmpty ?? false)
        ? value!.buffered.last.end
        : Duration.zero;
    final bufferedProgress = _progressOf(bufferedEnd, duration);
    final poster = posterImageUrl?.trim() ?? '';
    final isPlaying = value?.isPlaying ?? false;
    final showCenterPlay = ready && !failed && !isPlaying && !buffering;

    Widget solidBackdrop() => ColoredBox(color: backgroundColor);

    Widget posterLayer({bool showEmptyIcon = true}) {
      if (poster.isNotEmpty) {
        return CachedNetworkImage(
          imageUrl: poster,
          fit: BoxFit.cover,
          placeholder: (_, _) => solidBackdrop(),
          errorWidget: (_, _, _) => solidBackdrop(),
        );
      }
      if (!showEmptyIcon) return solidBackdrop();
      return ColoredBox(
        color: backgroundColor,
        child: const Center(
          child: Icon(
            AppIcons.videocam,
            color: AppColors.primary,
            size: 32,
          ),
        ),
      );
    }

    Widget loadingOverlay({required String label, required bool opaque}) {
      return ColoredBox(
        color: opaque
            ? backgroundColor
            : AppColors.background.withValues(alpha: 0.35),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.primary,
                ),
              ),
              10.height,
              label.toText(
                color: AppColors.textPrimary.withValues(alpha: 0.90),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ],
          ),
        ),
      );
    }

    // First-load / empty: never stack a camera glyph under a spinner.
    final initializing = hasVideoUrl && !ready && !failed;
    final showInitLoader = initializing || (buffering && !ready);

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius,
        border: showBorder
            ? Border.all(color: AppColors.border, width: 1.2)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: !hasVideoUrl
          ? posterLayer()
          : failed
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    posterLayer(),
                    ColoredBox(
                      color: AppColors.background.withValues(alpha: 0.55),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.textPrimary,
                              size: 32,
                            ),
                            8.height,
                            AppConstant.videoLoadFailed.toText(
                              color: AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              textAlign: TextAlign.center,
                            ),
                            if (onRetry != null) ...[
                              12.height,
                              TextButton(
                                onPressed: onRetry,
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                ),
                                child: AppConstant.retry.toText(
                                  color: AppColors.primary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    if (ready && value != null && value.isInitialized)
                      FittedBox(
                        fit: fit,
                        child: SizedBox(
                          width: value.size.width,
                          height: value.size.height,
                          child: VideoPlayer(controller!),
                        ),
                      )
                    else
                      // No camera icon under the first-load spinner.
                      posterLayer(showEmptyIcon: !showInitLoader),
                    if (buffering || initializing)
                      loadingOverlay(
                        label: ready
                            ? AppConstant.videoBuffering
                            : AppConstant.loading,
                        opaque: !ready,
                      ),
                    if (showCenterPlay)
                      Center(
                        child: GestureDetector(
                          onTap: onPlayTap,
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.background.withValues(
                                alpha: 0.55,
                              ),
                              border: Border.all(
                                color: AppColors.primary.withValues(
                                  alpha: 0.55,
                                ),
                              ),
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: AppColors.textPrimary,
                              size: 34,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        height: 64,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.clear,
                              AppColors.background.withValues(alpha: 0.78),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              GestureDetector(
                                onTap: onPlayTap,
                                child: Icon(
                                  isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: onPlayTap == null
                                      ? AppColors.textPrimary.withValues(
                                          alpha: 0.35,
                                        )
                                      : AppColors.textPrimary,
                                  size: 28,
                                ),
                              ),
                              8.width,
                              '${_formatDuration(position)} / ${_formatDuration(duration)}'
                                  .toText(
                                color: AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: onMuteTap,
                                child: Icon(
                                  (value?.volume ?? 1) == 0
                                      ? Icons.volume_off_outlined
                                      : Icons.volume_up_outlined,
                                  color: onMuteTap == null
                                      ? AppColors.textPrimary.withValues(
                                          alpha: 0.35,
                                        )
                                      : AppColors.textPrimary,
                                  size: 20,
                                ),
                              ),
                              14.width,
                              GestureDetector(
                                onTap: onFullscreenTap,
                                child: Icon(
                                  fullscreenIcon,
                                  color: onFullscreenTap == null
                                      ? AppColors.textPrimary.withValues(
                                          alpha: 0.35,
                                        )
                                      : AppColors.textPrimary,
                                  size: 22,
                                ),
                              ),
                              if (onMoreTap != null) ...[
                                10.width,
                                GestureDetector(
                                  onTap: onMoreTap,
                                  child: const Icon(
                                    Icons.more_vert_rounded,
                                    color: AppColors.textPrimary,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          8.height,
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: SizedBox(
                              height: 2.5,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  LinearProgressIndicator(
                                    value: bufferedProgress,
                                    minHeight: 2.5,
                                    backgroundColor: AppColors.textPrimary
                                        .withValues(alpha: 0.18),
                                    color: AppColors.textPrimary
                                        .withValues(alpha: 0.35),
                                  ),
                                  LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 2.5,
                                    backgroundColor: AppColors.clear,
                                    color: AppColors.textPrimary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

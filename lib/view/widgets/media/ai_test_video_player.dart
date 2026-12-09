import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import 'package:fumble/core/theme/colors.dart';
import 'package:fumble/utils/app_assets.dart';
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

  /// Optional override for the ⋮ menu. When null, built-in Download /
  /// Playback speed / PiP actions are used.
  final VoidCallback? onMoreTap;
  final bool showMoreOptions;

  @override
  State<AiTestVideoPlayer> createState() => _AiTestVideoPlayerState();
}

class _AiTestVideoPlayerState extends State<AiTestVideoPlayer> {
  VideoPlayerController? _controller;
  var _ready = false;
  var _failed = false;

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
      _init();
    }
  }

  Future<void> _init() async {
    if (!_hasUrl) return;

    final controller = VideoPlayerController.networkUrl(Uri.parse(_url));
    _controller = controller;
    controller.addListener(_onTick);
    try {
      await controller.setLooping(true);
      await controller.initialize();
      if (!mounted || _controller != controller) return;
      setState(() {
        _ready = true;
        _failed = false;
      });
    } catch (_) {
      if (!mounted || _controller != controller) return;
      setState(() => _failed = true);
    }
  }

  void _onTick() {
    if (mounted) setState(() {});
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
      controller.play();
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
      hasVideoUrl: _hasUrl,
      posterImageUrl: widget.posterImageUrl,
      fit: widget.fit,
      backgroundColor: widget.backgroundColor ?? AppColors.background,
      borderRadius: widget.borderRadius ?? BorderRadius.circular(14),
      showBorder: widget.showBorder,
      onPlayTap: _hasUrl ? _togglePlay : null,
      onMuteTap: _hasUrl ? _toggleMute : null,
      onFullscreenTap: _hasUrl ? _openFullscreen : null,
      onMoreTap: moreTap,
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
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTick);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _onTick() {
    if (mounted) setState(() {});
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
      controller.play();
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
                  failed: false,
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
    required this.hasVideoUrl,
    required this.fullscreenIcon,
    required this.fit,
    required this.backgroundColor,
    this.onPlayTap,
    this.onMuteTap,
    this.onFullscreenTap,
    this.onMoreTap,
    this.posterImageUrl,
    this.borderRadius = BorderRadius.zero,
    this.showBorder = false,
  });

  final VideoPlayerController? controller;
  final bool ready;
  final bool failed;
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
  final IconData fullscreenIcon;

  static String _formatDuration(Duration d) {
    final total = d.inSeconds;
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final value = controller?.value;
    final progress = (!ready ||
            value == null ||
            value.duration.inMilliseconds == 0)
        ? 0.0
        : value.position.inMilliseconds / value.duration.inMilliseconds;
    final poster = posterImageUrl?.trim() ?? '';
    final position = value?.position ?? Duration.zero;
    final duration = value?.duration ?? Duration.zero;

    Widget posterLayer() {
      if (poster.isNotEmpty) {
        return CachedNetworkImage(
          imageUrl: poster,
          fit: BoxFit.cover,
          placeholder: (_, _) => ColoredBox(color: backgroundColor),
          errorWidget: (_, _, _) => ColoredBox(
            color: backgroundColor,
            child: const Center(
              child: Icon(
                AppIcons.autoAwesome,
                color: AppColors.primary,
                size: 32,
              ),
            ),
          ),
        );
      }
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
                const Center(
                  child: Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.textPrimary,
                    size: 32,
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
                  posterLayer(),
                if (!ready)
                  const Center(
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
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
                              (value?.isPlaying ?? false)
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: AppColors.textPrimary,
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
                              color: AppColors.textPrimary,
                              size: 20,
                            ),
                          ),
                          14.width,
                          GestureDetector(
                            onTap: onFullscreenTap,
                            child: Icon(
                              fullscreenIcon,
                              color: AppColors.textPrimary,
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
                        child: LinearProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          minHeight: 2.5,
                          backgroundColor:
                              AppColors.textPrimary.withValues(alpha: 0.25),
                          color: AppColors.textPrimary,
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

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'package:fumble/services/speech/voice_template_service.dart';
import 'package:fumble/utils/style.dart';
import 'package:fumble/view/widgets/extention/int_extension.dart';
import 'package:fumble/view/widgets/extention/string_extension.dart';
import 'package:fumble/view/widgets/media/audio_player_actions.dart';

/// Base44-style light audio bar for voice template review / preview.
class VoiceAudioPlayer extends StatefulWidget {
  const VoiceAudioPlayer({
    super.key,
    required this.service,
    this.localFile,
    this.remoteUrl,
  });

  final VoiceTemplateService service;
  final File? localFile;
  final String? remoteUrl;

  @override
  State<VoiceAudioPlayer> createState() => _VoiceAudioPlayerState();
}

class _VoiceAudioPlayerState extends State<VoiceAudioPlayer> {
  static const _barFill = Color(0xFFF7F5EF);
  static const _ink = Color(0xFF1A1814);
  static const _timeColor = Color(0xFF6B6560);
  static const _track = Color(0xFFD8D2C8);

  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;

  var _playing = false;
  var _muted = false;
  var _position = Duration.zero;
  var _duration = Duration.zero;
  var _seeking = false;
  var _bootstrapId = 0;
  String? _loadedKey;

  @override
  void initState() {
    super.initState();
    _bind();
    unawaited(_bootstrap());
  }

  @override
  void didUpdateWidget(covariant VoiceAudioPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final fileChanged = oldWidget.localFile?.path != widget.localFile?.path;
    final urlChanged = oldWidget.remoteUrl != widget.remoteUrl;
    if (fileChanged || urlChanged) {
      unawaited(_bootstrap());
    }
  }

  String? get _sourceKey {
    final file = widget.localFile;
    if (file != null) return 'file:${file.path}';
    final url = widget.remoteUrl?.trim() ?? '';
    if (url.isNotEmpty) return 'url:$url';
    return null;
  }

  Future<void> _bootstrap() async {
    final key = _sourceKey;
    if (key == null) return;
    if (key == _loadedKey && widget.service.duration != null) {
      if (!mounted) return;
      setState(() {
        _duration = widget.service.duration ?? Duration.zero;
        _position = widget.service.position;
        _playing = widget.service.isPlaying;
        _muted = widget.service.isMuted;
      });
      return;
    }

    final id = ++_bootstrapId;
    try {
      Duration? duration;
      final file = widget.localFile;
      final url = widget.remoteUrl?.trim() ?? '';
      if (file != null) {
        duration = await widget.service.loadFile(file);
      } else if (url.isNotEmpty) {
        duration = await widget.service.loadUrl(url);
      }
      if (!mounted || id != _bootstrapId) return;
      _loadedKey = key;
      setState(() {
        _duration = duration ?? widget.service.duration ?? Duration.zero;
        _position = widget.service.position;
        _playing = widget.service.isPlaying;
        _muted = widget.service.isMuted;
      });
    } catch (e) {
      // Load races / interruptions are handled in the service.
      debugPrint('[VoiceAudioPlayer] bootstrap: $e');
    }
  }

  void _bind() {
    _stateSub = widget.service.playerStateStream.listen((state) async {
      if (!mounted) return;
      if (state.processingState == ProcessingState.completed) {
        await widget.service.pause();
        await widget.service.seek(Duration.zero);
        if (!mounted) return;
        setState(() {
          _playing = false;
          _position = Duration.zero;
        });
        return;
      }
      setState(() => _playing = state.playing);
    });
    _positionSub = widget.service.positionStream.listen((pos) {
      if (!mounted || _seeking) return;
      setState(() => _position = pos);
    });
    _durationSub = widget.service.durationStream.listen((dur) {
      if (!mounted || dur == null) return;
      setState(() => _duration = dur);
    });
  }

  @override
  void dispose() {
    _bootstrapId++;
    unawaited(_stateSub?.cancel());
    unawaited(_positionSub?.cancel());
    unawaited(_durationSub?.cancel());
    super.dispose();
  }

  String _fmt(Duration d) {
    final total = d.inSeconds.clamp(0, 9999);
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _togglePlay() async {
    // Ensure source is loaded before first play.
    if (widget.service.duration == null ||
        (widget.service.duration?.inMilliseconds ?? 0) <= 0) {
      await _bootstrap();
    }
    await widget.service.togglePlay();
  }

  Future<void> _toggleMute() async {
    final next = !widget.service.isMuted;
    await widget.service.setMuted(next);
    if (mounted) setState(() => _muted = next);
  }

  Future<void> _openMore() async {
    await AudioPlayerActions.showOptions(
      context: context,
      player: widget.service.player,
      remoteUrl: widget.remoteUrl,
      localFile: widget.localFile,
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = _duration.inMilliseconds <= 0
        ? 1.0
        : _duration.inMilliseconds.toDouble();
    final value = _position.inMilliseconds.clamp(0, maxMs.toInt()).toDouble();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: _barFill,
        borderRadius: BorderRadius.circular(AppStyle.radiusPill),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _togglePlay,
            child: Icon(
              _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: _ink,
              size: 28,
            ),
          ),
          6.width,
          '${_fmt(_position)} / ${_fmt(_duration)}'.toText(
            color: _timeColor,
            fontSize: 12,
            fontWeight: AppStyle.w500,
          ),
          8.width,
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                activeTrackColor: _ink,
                inactiveTrackColor: _track,
                thumbColor: _ink,
                overlayColor: _ink.withValues(alpha: 0.12),
              ),
              child: Slider(
                min: 0,
                max: maxMs,
                value: value,
                onChangeStart: (_) => setState(() => _seeking = true),
                onChanged: (v) {
                  setState(() => _position = Duration(milliseconds: v.round()));
                },
                onChangeEnd: (v) async {
                  await widget.service.seek(Duration(milliseconds: v.round()));
                  if (mounted) setState(() => _seeking = false);
                },
              ),
            ),
          ),
          GestureDetector(
            onTap: _toggleMute,
            child: Icon(
              _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              color: _ink,
              size: 20,
            ),
          ),
          4.width,
          GestureDetector(
            onTap: _openMore,
            child: const Icon(
              Icons.more_vert_rounded,
              color: _ink,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

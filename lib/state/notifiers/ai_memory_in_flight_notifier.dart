import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Session-scoped in-flight AI Image / Video jobs keyed by peerUid.
///
/// Survives leaving Connection Detail so returning mid-generation can show
/// the loader again until the callable finishes.
class AiMemoryInFlightState {
  const AiMemoryInFlightState({
    this.imagePeerUids = const {},
    this.videoPeerUids = const {},
  });

  final Set<String> imagePeerUids;
  final Set<String> videoPeerUids;

  bool isImageGenerating(String peerUid) =>
      imagePeerUids.contains(peerUid.trim());

  bool isVideoGenerating(String peerUid) =>
      videoPeerUids.contains(peerUid.trim());

  AiMemoryInFlightState copyWith({
    Set<String>? imagePeerUids,
    Set<String>? videoPeerUids,
  }) {
    return AiMemoryInFlightState(
      imagePeerUids: imagePeerUids ?? this.imagePeerUids,
      videoPeerUids: videoPeerUids ?? this.videoPeerUids,
    );
  }
}

class AiMemoryInFlightNotifier extends Notifier<AiMemoryInFlightState> {
  @override
  AiMemoryInFlightState build() => const AiMemoryInFlightState();

  void markImage(String peerUid) {
    final key = peerUid.trim();
    if (key.isEmpty || state.imagePeerUids.contains(key)) return;
    state = state.copyWith(
      imagePeerUids: {...state.imagePeerUids, key},
    );
  }

  void clearImage(String peerUid) {
    final key = peerUid.trim();
    if (key.isEmpty || !state.imagePeerUids.contains(key)) return;
    final next = {...state.imagePeerUids}..remove(key);
    state = state.copyWith(imagePeerUids: next);
  }

  void markVideo(String peerUid) {
    final key = peerUid.trim();
    if (key.isEmpty || state.videoPeerUids.contains(key)) return;
    state = state.copyWith(
      videoPeerUids: {...state.videoPeerUids, key},
    );
  }

  void clearVideo(String peerUid) {
    final key = peerUid.trim();
    if (key.isEmpty || !state.videoPeerUids.contains(key)) return;
    final next = {...state.videoPeerUids}..remove(key);
    state = state.copyWith(videoPeerUids: next);
  }
}

final aiMemoryInFlightProvider =
    NotifierProvider<AiMemoryInFlightNotifier, AiMemoryInFlightState>(
  AiMemoryInFlightNotifier.new,
);

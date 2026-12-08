import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'package:fumble/utils/constant.dart';

/// Client for AI Video Memory Cloud Functions.
///
/// Never talks to Fal.ai directly — all generation runs on the backend.
class AiVideoMemoryService {
  AiVideoMemoryService({FirebaseFunctions? functions})
      : _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  Future<AiVideoGenerationResult> generate({
    required String peerUid,
  }) async {
    debugPrint('[AiVideoMemory] generate start peerUid=$peerUid');
    try {
      final callable = _functions.httpsCallable(
        'generateAiVideoMemory',
        options: HttpsCallableOptions(timeout: const Duration(minutes: 9)),
      );
      final result = await callable.call(<String, dynamic>{
        'peerUid': peerUid,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      debugPrint('[AiVideoMemory] generate success data=$data');
      return AiVideoGenerationResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[AiVideoMemory] generate FirebaseFunctionsException '
        'code=${e.code} message=${e.message} details=${e.details}',
      );
      throw AiVideoMemoryException(_mapError(e));
    } catch (e, st) {
      debugPrint('AiVideoMemoryService.generate failed: $e\n$st');
      throw AiVideoMemoryException(
        'Video generation failed. Please try again.',
      );
    }
  }

  Future<AiVideoGenerationResult> status({
    required String peerUid,
    required String generationId,
  }) async {
    try {
      final callable = _functions.httpsCallable('getAiVideoGenerationStatus');
      final result = await callable.call(<String, dynamic>{
        'peerUid': peerUid,
        'generationId': generationId,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return AiVideoGenerationResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      throw AiVideoMemoryException(_mapError(e));
    } catch (e, st) {
      debugPrint('AiVideoMemoryService.status failed: $e\n$st');
      throw AiVideoMemoryException('Could not load generation status.');
    }
  }

  String _mapError(FirebaseFunctionsException e) {
    final message = (e.message ?? '').trim();
    final lower = message.toLowerCase();
    if (lower.contains('no credit') ||
        lower.contains('exhausted balance') ||
        lower.contains('provider billing') ||
        lower.contains('user is locked')) {
      return AppConstant.aiVideoProviderNoCredit;
    }
    if (lower.contains('lock an ai image')) {
      return AppConstant.aiVideoNeedLockedImage;
    }
    if (lower.contains('record a memory')) {
      return AppConstant.aiVideoGenerateNeedMemory;
    }
    if (message.isNotEmpty) return message;
    return switch (e.code) {
      'unauthenticated' => 'Please sign in again.',
      'permission-denied' => 'You do not have access to this encounter.',
      'failed-precondition' => 'AI video generation is not available yet.',
      'resource-exhausted' => 'Too many requests. Try again shortly.',
      'deadline-exceeded' =>
        'Video generation is taking longer than expected. Please try again.',
      'internal' =>
        'AI video generation failed. Please try again in a moment.',
      _ => 'Something went wrong. Please try again.',
    };
  }
}

class AiVideoMemoryException implements Exception {
  AiVideoMemoryException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AiVideoGenerationResult {
  const AiVideoGenerationResult({
    required this.generationId,
    required this.status,
    this.videoUrl,
    this.storagePath,
    this.tokenCost,
    this.modelId,
    this.locked = false,
  });

  final String generationId;
  final String status;
  final String? videoUrl;
  final String? storagePath;
  final int? tokenCost;
  final String? modelId;
  final bool locked;

  bool get succeeded => status == 'succeeded';

  factory AiVideoGenerationResult.fromMap(Map<String, dynamic> data) {
    return AiVideoGenerationResult(
      generationId: data['generationId'] as String? ?? '',
      status: data['status'] as String? ?? 'failed',
      videoUrl: data['videoUrl'] as String?,
      storagePath: data['storagePath'] as String?,
      tokenCost: (data['tokenCost'] as num?)?.toInt(),
      modelId: data['modelId'] as String?,
      locked: data['locked'] == true,
    );
  }
}

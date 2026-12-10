import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'package:fumble/utils/constant.dart';

/// Client for Phase 1 AI Image Memory Cloud Functions.
///
/// Never talks to Fal.ai directly — all generation runs on the backend.
class AiImageMemoryService {
  AiImageMemoryService({FirebaseFunctions? functions})
      : _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  Future<AiImageGenerationResult> generate({
    required String peerUid,
    String? extraHint,
  }) async {
    debugPrint(
      '[AiImageMemory] generate start peerUid=$peerUid '
      'extraHintLen=${extraHint?.trim().length ?? 0}',
    );
    try {
      final callable = _functions.httpsCallable(
        'generateAiImageMemory',
        options: HttpsCallableOptions(timeout: const Duration(minutes: 5)),
      );
      final result = await callable.call(<String, dynamic>{
        'peerUid': peerUid,
        if (extraHint != null && extraHint.trim().isNotEmpty)
          'extraHint': extraHint.trim(),
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      debugPrint('[AiImageMemory] generate success data=$data');
      return AiImageGenerationResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[AiImageMemory] generate FirebaseFunctionsException '
        'code=${e.code} message=${e.message} details=${e.details}',
      );
      throw AiImageMemoryException(_mapError(e));
    } catch (e, st) {
      debugPrint('AiImageMemoryService.generate failed: $e\n$st');
      throw AiImageMemoryException('Image generation failed. Please try again.');
    }
  }

  Future<AiImageLockResult> lock({
    required String peerUid,
    required String generationId,
  }) async {
    try {
      // Prefer generateAiImageMemory(mode: lock) — that Cloud Run service already
      // accepts Firebase Auth. Dedicated lockAiImageMemory can fail with
      // UNAUTHENTICATED when Cloud Run IAM rejects the ID token.
      final callable = _functions.httpsCallable(
        'generateAiImageMemory',
        options: HttpsCallableOptions(timeout: const Duration(minutes: 1)),
      );
      final result = await callable.call(<String, dynamic>{
        'mode': 'lock',
        'peerUid': peerUid,
        'generationId': generationId,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return AiImageLockResult(
        generationId: data['generationId'] as String? ?? generationId,
        imageUrl: data['imageUrl'] as String? ?? '',
        storagePath: data['storagePath'] as String?,
        locked: data['locked'] == true,
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[AiImageMemory] lock FirebaseFunctionsException '
        'code=${e.code} message=${e.message} details=${e.details}',
      );
      throw AiImageMemoryException(_mapError(e));
    } catch (e, st) {
      debugPrint('AiImageMemoryService.lock failed: $e\n$st');
      throw AiImageMemoryException('Could not lock image. Please try again.');
    }
  }

  Future<AiImageGenerationResult> status({
    required String peerUid,
    required String generationId,
  }) async {
    try {
      final callable = _functions.httpsCallable('getAiImageGenerationStatus');
      final result = await callable.call(<String, dynamic>{
        'peerUid': peerUid,
        'generationId': generationId,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return AiImageGenerationResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      throw AiImageMemoryException(_mapError(e));
    } catch (e, st) {
      debugPrint('AiImageMemoryService.status failed: $e\n$st');
      throw AiImageMemoryException('Could not load generation status.');
    }
  }

  String _mapError(FirebaseFunctionsException e) {
    final message = (e.message ?? '').trim();
    final lower = message.toLowerCase();
    if (lower.contains('no credit') ||
        lower.contains('exhausted balance') ||
        lower.contains('provider billing') ||
        lower.contains('user is locked')) {
      return AppConstant.aiImageProviderNoCredit;
    }
    if (lower.contains('record a memory') ||
        lower.contains('need memory')) {
      return AppConstant.aiImageGenerateNeedMemory;
    }
    if (lower.contains('clear description') ||
        lower.contains('real words') ||
        lower.contains('random letters')) {
      return AppConstant.aiPromptNeedMeaningful;
    }
    if (lower.contains('rejected') ||
        lower.contains('provider') ||
        lower.contains('couldn\'t create this image') ||
        lower.contains('could not create this image')) {
      return AppConstant.aiImageUnavailable;
    }
    if (message.isNotEmpty &&
        !lower.contains('fal') &&
        !lower.contains('flux') &&
        !lower.contains('kling')) {
      return message;
    }
    return switch (e.code) {
      'unauthenticated' => AppConstant.pleaseSignInAgain,
      'permission-denied' => 'You do not have access to this encounter.',
      'failed-precondition' => AppConstant.aiImageUnavailable,
      'resource-exhausted' => 'Too many requests. Try again shortly.',
      'deadline-exceeded' => AppConstant.aiImageUnavailable,
      'internal' => AppConstant.aiImageFailedGeneric,
      _ => AppConstant.aiImageFailedGeneric,
    };
  }
}

class AiImageMemoryException implements Exception {
  AiImageMemoryException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AiImageGenerationResult {
  const AiImageGenerationResult({
    required this.generationId,
    required this.status,
    this.imageUrl,
    this.storagePath,
    this.tokenCost,
    this.modelId,
    this.locked = false,
  });

  final String generationId;
  final String status;
  final String? imageUrl;
  final String? storagePath;
  final int? tokenCost;
  final String? modelId;
  final bool locked;

  bool get succeeded => status == 'succeeded';

  factory AiImageGenerationResult.fromMap(Map<String, dynamic> data) {
    return AiImageGenerationResult(
      generationId: data['generationId'] as String? ?? '',
      status: data['status'] as String? ?? 'failed',
      imageUrl: data['imageUrl'] as String?,
      storagePath: data['storagePath'] as String?,
      tokenCost: (data['tokenCost'] as num?)?.toInt(),
      modelId: data['modelId'] as String?,
      locked: data['locked'] == true,
    );
  }
}

class AiImageLockResult {
  const AiImageLockResult({
    required this.generationId,
    required this.imageUrl,
    required this.locked,
    this.storagePath,
  });

  final String generationId;
  final String imageUrl;
  final String? storagePath;
  final bool locked;
}

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'package:fumble/services/ai/ai_image_memory_service.dart';
import 'package:fumble/utils/constant.dart';

/// Client for Make My Picture AI — stylizes the profile photo and applies it.
class MakeMyPictureAiService {
  MakeMyPictureAiService({FirebaseFunctions? functions})
      : _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  Future<AiImageGenerationResult> generate({required String prompt}) async {
    debugPrint(
      '[MakeMyPictureAi] generate start promptLen=${prompt.trim().length}',
    );
    try {
      final callable = _functions.httpsCallable(
        'generateMakeMyPictureAi',
        options: HttpsCallableOptions(timeout: const Duration(minutes: 5)),
      );
      final result = await callable.call(<String, dynamic>{
        'prompt': prompt.trim(),
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      debugPrint('[MakeMyPictureAi] generate success data=$data');
      return AiImageGenerationResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[MakeMyPictureAi] FirebaseFunctionsException '
        'code=${e.code} message=${e.message} details=${e.details}',
      );
      throw AiImageMemoryException(_mapError(e));
    } catch (e, st) {
      debugPrint('MakeMyPictureAiService.generate failed: $e\n$st');
      throw AiImageMemoryException(
        'Image generation failed. Please try again.',
      );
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
    if (lower.contains('not enough ai coins')) {
      return AppConstant.notEnoughAiCoins;
    }
    if (lower.contains('profile photo') || lower.contains('making it ai')) {
      return AppConstant.makeMyPictureNeedPhoto;
    }
    if (lower.contains('describe what should change') ||
        lower.contains('clear description') ||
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
        !lower.contains('flux')) {
      return message;
    }
    return switch (e.code) {
      'unauthenticated' => AppConstant.pleaseSignInAgain,
      'failed-precondition' => AppConstant.aiImageUnavailable,
      'resource-exhausted' => 'Too many requests. Try again shortly.',
      'internal' => AppConstant.aiImageFailedGeneric,
      _ => AppConstant.aiImageFailedGeneric,
    };
  }
}

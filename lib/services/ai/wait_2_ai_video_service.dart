import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'package:fumble/services/ai/wait_2_ai_image_service.dart';
import 'package:fumble/utils/constant.dart';

class Wait2AiVideoService {
  Wait2AiVideoService({FirebaseFunctions? functions})
      : _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  Future<Wait2GenerationResult> generate({
    required String prompt,
    required List<String> sourceMediaUrls,
  }) async {
    debugPrint(
      '[Wait2AiVideo] generate sources=${sourceMediaUrls.length} '
      'promptLen=${prompt.trim().length}',
    );
    try {
      final callable = _functions.httpsCallable(
        'generateWait2AiVideo',
        options: HttpsCallableOptions(timeout: const Duration(minutes: 9)),
      );
      final result = await callable.call(<String, dynamic>{
        'prompt': prompt,
        'sourceMediaUrls': sourceMediaUrls,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return Wait2GenerationResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[Wait2AiVideo] FirebaseFunctionsException '
        'code=${e.code} message=${e.message}',
      );
      throw Wait2AiException(_mapError(e));
    } catch (e, st) {
      debugPrint('Wait2AiVideoService.generate failed: $e\n$st');
      throw Wait2AiException(AppConstant.wait2VideoFailed);
    }
  }

  String _mapError(FirebaseFunctionsException e) {
    final message = (e.message ?? '').trim();
    final lower = message.toLowerCase();
    if (lower.contains('no credit') ||
        lower.contains('exhausted balance') ||
        lower.contains('user is locked')) {
      return AppConstant.aiVideoProviderNoCredit;
    }
    if (lower.contains('not enough ai coins')) {
      return message;
    }
    if (lower.contains('at least one photo')) {
      return AppConstant.wait2NeedGalleryPhotos;
    }
    if (lower.contains('write a short story')) {
      return AppConstant.wait2NeedPrompt;
    }
    if (lower.contains('clear description') ||
        lower.contains('real words') ||
        lower.contains('random letters')) {
      return AppConstant.aiPromptNeedMeaningful;
    }
    if (lower.contains('rejected') || lower.contains('provider')) {
      return AppConstant.aiVideoUnavailable;
    }
    if (message.isNotEmpty) return message;
    return switch (e.code) {
      'unauthenticated' => AppConstant.pleaseSignInAgain,
      'deadline-exceeded' => AppConstant.wait2VideoTimeout,
      'resource-exhausted' => 'Too many requests. Try again shortly.',
      'internal' => AppConstant.wait2VideoFailed,
      _ => AppConstant.somethingWrong,
    };
  }
}

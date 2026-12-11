import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'package:fumble/data/models/playground_adventure.dart';
import 'package:fumble/services/ai/wait_2_ai_image_service.dart';
import 'package:fumble/utils/constant.dart';

class PlaygroundAiVideoService {
  PlaygroundAiVideoService({FirebaseFunctions? functions})
      : _functions = functions ??
            FirebaseFunctions.instanceFor(region: 'us-central1');

  final FirebaseFunctions _functions;

  /// Dual-identity playground adventure video (1 charge for both stages).
  Future<Wait2GenerationResult> generate({
    required PlaygroundAdventure adventure,
    required String peerUid,
  }) async {
    final peer = peerUid.trim();
    if (peer.isEmpty) {
      throw Wait2AiException(AppConstant.playgroundNeedConnection);
    }
    final adventureId = adventure.id.trim();
    if (adventureId.isEmpty) {
      throw Wait2AiException(AppConstant.playgroundAdventureUnavailable);
    }
    debugPrint(
      '[PlaygroundAiVideo] generate adventure=$adventureId peer=$peer',
    );
    try {
      final callable = _functions.httpsCallable(
        'generatePlaygroundAiVideo',
        options: HttpsCallableOptions(timeout: const Duration(minutes: 9)),
      );
      final result = await callable.call(<String, dynamic>{
        'adventureId': adventureId,
        'peerUid': peer,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return Wait2GenerationResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        '[PlaygroundAiVideo] FirebaseFunctionsException '
        'code=${e.code} message=${e.message}',
      );
      throw Wait2AiException(_mapError(e));
    } catch (e, st) {
      debugPrint('PlaygroundAiVideoService.generate failed: $e\n$st');
      if (e is Wait2AiException) rethrow;
      throw Wait2AiException(AppConstant.playgroundVideoFailed);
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
      return AppConstant.notEnoughAiCoins;
    }
    if (lower.contains('add a profile photo') ||
        lower.contains('profile photo before generating a playground')) {
      return AppConstant.playgroundNeedProfilePhoto;
    }
    if (lower.contains('fumble needs a profile photo') ||
        (lower.contains('peer') && lower.contains('profile photo'))) {
      return AppConstant.playgroundNeedPeerPhoto;
    }
    if (lower.contains('no source image') ||
        lower.contains('has no source image')) {
      return AppConstant.playgroundNeedSourceImage;
    }
    if (lower.contains('unknown playground') ||
        lower.contains('unknown adventure')) {
      return AppConstant.playgroundAdventureUnavailable;
    }
    if (lower.contains('only generate with someone') ||
        lower.contains('do not have access') ||
        lower.contains('invalid peer')) {
      return AppConstant.playgroundNeedConnection;
    }
    if (lower.contains('personalize this adventure') ||
        lower.contains('couldn\'t personalize')) {
      return AppConstant.playgroundImageFailed;
    }
    if (lower.contains('rejected') || lower.contains('provider')) {
      return AppConstant.aiVideoUnavailable;
    }
    if (message.isNotEmpty) return message;
    return switch (e.code) {
      'unauthenticated' => AppConstant.pleaseSignInAgain,
      'deadline-exceeded' => AppConstant.playgroundVideoTimeout,
      'resource-exhausted' => 'Too many requests. Try again shortly.',
      'internal' => AppConstant.playgroundVideoFailed,
      _ => AppConstant.somethingWrong,
    };
  }
}

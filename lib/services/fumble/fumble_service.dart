import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/pending_fumble_local_store.dart';
import '../../data/models/fumble_preview.dart';
import '../../data/models/pending_fumble_op.dart';
import '../../data/models/public_fumble_profile.dart';
import '../../data/repositories/connection_repository.dart';
import '../../data/repositories/fumble_code_repository.dart';
import '../../data/repositories/moderation_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../utils/constant.dart';
import '../analytics/analytics_service.dart';
import '../crashlytics/crashlytics_service.dart';
import '../location/fumble_location_service.dart';
import '../network/connection_manager.dart';
import '../offline/offline_fumble_queue.dart';

/// Firestore-only fumble exchange (no Cloud Functions / Blaze plan required).
class FumbleService {
  FumbleService({
    required UserRepository userRepository,
    required FumbleCodeRepository fumbleCodeRepository,
    required ConnectionRepository connectionRepository,
    required ModerationRepository moderationRepository,
    FirebaseAuth? auth,
    required PendingFumbleLocalStore pendingRepo,
    OfflineFumbleQueue? queue,
    AnalyticsService? analytics,
    CrashlyticsService? crashlytics,
  }) : _users = userRepository,
       _codes = fumbleCodeRepository,
       _connections = connectionRepository,
       _moderation = moderationRepository,
       _auth = auth ?? FirebaseAuth.instance,
       _pendingRepo = pendingRepo,
       _queue = queue,
       _analytics = analytics ?? AnalyticsService.instance,
       _crashlytics = crashlytics ?? CrashlyticsService.instance;

  final UserRepository _users;
  final FumbleCodeRepository _codes;
  final ConnectionRepository _connections;
  final ModerationRepository _moderation;
  final FirebaseAuth _auth;
  final PendingFumbleLocalStore _pendingRepo;
  final OfflineFumbleQueue? _queue;
  final AnalyticsService _analytics;
  final CrashlyticsService _crashlytics;
  static const _uuid = Uuid();

  Future<FumblePreview> resolveFumble(String fumbleCode) async {
    try {
      await _analytics.logQrScanned();
      final scannerUid = _auth.currentUser?.uid;
      if (scannerUid == null) {
        throw FumbleException(
          AppConstant.authPleaseLogIn,
          code: 'unauthenticated',
        );
      }

      // Resolve uid from code first, then gate blocks before using profile fields.
      final profile = await _codes.loadPublicProfileByCode(fumbleCode);
      if (profile == null) {
        throw FumbleException(
          AppConstant.fumbleCodeNotFound,
          code: 'not-found',
        );
      }

      final peerUid = (profile['uid'] as String?)?.trim() ?? '';
      if (peerUid.isEmpty) {
        throw FumbleException(
          AppConstant.fumbleCodeNotFound,
          code: 'not-found',
        );
      }
      if (peerUid == scannerUid) {
        throw FumbleException(
          AppConstant.cannotFumbleSelf,
          code: 'failed-precondition',
        );
      }

      final blocked = await _moderation.isBlockedEitherWay(
        uidA: scannerUid,
        uidB: peerUid,
      );
      if (blocked) {
        throw FumbleException(
          AppConstant.blockedConnect,
          code: 'permission-denied',
        );
      }

      final preview = FumblePreview.fromMap(profile);

      final already = await _connections.hasRemoteConnection(
        uid: scannerUid,
        peerUid: peerUid,
      );
      if (already) {
        throw FumbleException(
          AppConstant.alreadyConnected,
          code: 'already-exists',
        );
      }

      await _analytics.logFumblePreviewViewed();
      return preview;
    } on FumbleException {
      rethrow;
    } catch (e, st) {
      await _crashlytics.recordError(e, st, reason: 'resolve_fumble_failed');
      throw FumbleException(AppConstant.unableToResolveCode);
    }
  }

  Future<void> completeFumble(FumblePreview preview) async {
    await _analytics.logFumbleConfirmed();

    if (!ConnectionManager().isConnected) {
      await _enqueue(preview.peerUid);
      return;
    }

    try {
      await _completeWithPeer(preview.peerUid);
      await _pendingRepo.removePendingFumblesBySession(preview.peerUid);
      await _analytics.logConnectionCreated();
    } on FumbleException catch (e, st) {
      await _crashlytics.recordError(e, st, reason: 'complete_fumble_failed');
      rethrow;
    } catch (e, st) {
      debugPrint('[FumbleService] complete failed, queueing: $e');
      await _crashlytics.recordError(e, st, reason: 'complete_fumble_failed');
      await _enqueue(preview.peerUid);
    }
  }

  Future<void> _completeWithPeer(String peerUid) async {
    final scannerUid = _auth.currentUser?.uid;
    if (scannerUid == null) {
      throw FumbleException(
        AppConstant.authPleaseLogIn,
        code: 'unauthenticated',
      );
    }
    if (peerUid == scannerUid) {
      throw FumbleException(
        AppConstant.cannotFumbleSelf,
        code: 'failed-precondition',
      );
    }

    final scanner = await _users.loadUserProfile(scannerUid);
    if (scanner == null) {
      throw FumbleException(AppConstant.profileMissing, code: 'not-found');
    }

    final peerCard = await _lookupPeerCard(peerUid);
    if (peerCard == null) {
      throw FumbleException(AppConstant.fumbleCodeNotFound, code: 'not-found');
    }

    final blocked = await _moderation.isBlockedEitherWay(
      uidA: scannerUid,
      uidB: peerUid,
    );
    if (blocked) {
      throw FumbleException(
        AppConstant.blockedConnect,
        code: 'permission-denied',
      );
    }

    final already = await _connections.hasRemoteConnection(
      uid: scannerUid,
      peerUid: peerUid,
    );
    if (already) return;

    final coords =
        await FumbleLocationService.currentLocation() ?? peerCard.fumbleLocation;
    String? placeLabel = peerCard.fumblePlace;
    if (coords != null && (placeLabel == null || placeLabel.trim().isEmpty)) {
      placeLabel = await FumbleLocationService.placeLabel(coords);
    }
    await _connections.saveConnectionForBoth(
      scanner: scanner,
      peer: peerCard,
      fumbleLocation: coords,
      fumblePlace: placeLabel,
      initiatedBy: scannerUid,
    );
  }

  Future<PublicFumbleProfile?> _lookupPeerCard(String peerUid) async {
    return _codes.loadPublicProfile(peerUid);
  }

  Future<String> regenerateFumbleCode() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw FumbleException(
        AppConstant.authPleaseLogIn,
        code: 'unauthenticated',
      );
    }
    return _codes.regeneratePublicFumbleCode(uid);
  }

  Future<void> _enqueue(String peerUid) async {
    final op = PendingFumbleOp(
      id: _uuid.v4(),
      sessionId: peerUid,
      createdAt: DateTime.now(),
      attemptCount: 0,
      status: PendingOpStatus.pending,
    );
    await _pendingRepo.insertPendingFumble(op);
    _queue?.kick();
  }

  /// Used by the offline queue to retry (`sessionId` stores peerUid).
  Future<void> completeRemoteForQueue(String peerUid) =>
      _completeWithPeer(peerUid);
}

class FumbleException implements Exception {
  FumbleException(this.message, {this.code});
  final String message;
  final String? code;

  @override
  String toString() => message;
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uuid/uuid.dart';

import 'package:fumble/data/models/user_block.dart';
import 'package:fumble/data/models/user_report.dart';
import 'package:fumble/data/repositories/connection_repository.dart';
import 'package:fumble/data/repositories/half_fumble_repository.dart';
import 'package:fumble/utils/constant.dart';

class ModerationException implements Exception {
  ModerationException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Block + report persistence with client gates and Firestore rules enforcement.
class ModerationRepository {
  ModerationRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    required ConnectionRepository connections,
    required HalfFumbleRepository halfFumbles,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _connections = connections,
        _halfFumbles = halfFumbles;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final ConnectionRepository _connections;
  final HalfFumbleRepository _halfFumbles;
  static const _uuid = Uuid();

  static const int _maxDescriptionLength = 500;
  static const Duration _duplicateReportWindow = Duration(hours: 24);

  CollectionReference<Map<String, dynamic>> _blocks(String uid) =>
      _db.collection('users').doc(uid).collection('blocks');

  /// Doc-id index of blocked emails for Half Fumble invitation rules.
  CollectionReference<Map<String, dynamic>> _blockedEmails(String uid) =>
      _db.collection('users').doc(uid).collection('blockedEmails');

  CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('user_reports');

  String? get _uid => _auth.currentUser?.uid;

  Stream<List<UserBlock>> watchBlocks(String uid) {
    return _blocks(uid).orderBy('createdAt', descending: true).snapshots().map(
          (snap) => snap.docs
              .map((d) => UserBlock.fromMap(d.id, d.data()))
              .toList(growable: false),
        );
  }

  Future<List<UserBlock>> listBlocks(String uid) async {
    final snap =
        await _blocks(uid).orderBy('createdAt', descending: true).get();
    return snap.docs
        .map((d) => UserBlock.fromMap(d.id, d.data()))
        .toList(growable: false);
  }

  Future<bool> isBlockedEitherWay({
    required String uidA,
    required String uidB,
  }) async {
    if (uidA.isEmpty || uidB.isEmpty || uidA == uidB) return false;
    final results = await Future.wait([
      _blocks(uidA).doc(uidB).get(),
      _blocks(uidB).doc(uidA).get(),
    ]);
    return results.any((d) => d.exists);
  }

  Future<bool> hasBlockedEmail({
    required String ownerUid,
    required String normalizedEmail,
  }) async {
    final email = normalizedEmail.trim().toLowerCase();
    if (ownerUid.isEmpty || email.isEmpty) return false;
    final doc = await _blockedEmails(ownerUid).doc(email).get();
    return doc.exists;
  }

  /// Blocks [peerUid], removes any connection, and revokes open Half Fumbles.
  Future<void> blockUser({
    required String peerUid,
    String? peerEmail,
    String? peerName,
    String? photoUrl,
  }) async {
    final uid = _uid;
    if (uid == null) {
      throw ModerationException(AppConstant.authPleaseLogIn);
    }
    if (peerUid.isEmpty || peerUid == uid) {
      throw ModerationException(AppConstant.cannotBlockSelf);
    }

    final email = peerEmail?.trim().toLowerCase();
    final hasEmail = email != null && email.isNotEmpty;
    final block = UserBlock(
      blockedUid: peerUid,
      blockedEmail: hasEmail ? email : null,
      blockedName: peerName?.trim().isNotEmpty == true ? peerName!.trim() : null,
      photoUrl: photoUrl?.trim().isNotEmpty == true ? photoUrl!.trim() : null,
      createdAt: DateTime.now(),
    );

    final batch = _db.batch();
    batch.set(_blocks(uid).doc(peerUid), block.toCreateMap());
    if (hasEmail) {
      batch.set(_blockedEmails(uid).doc(email), {
        'email': email,
        'blockedUid': peerUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();

    try {
      await _connections.removeConnectionForBoth(
        ownerUid: uid,
        peerUid: peerUid,
      );
    } catch (_) {
      // Block doc is authoritative; connection cleanup is best-effort.
    }

    try {
      await _halfFumbles.revokeOpenBetweenUsers(
        uidA: uid,
        uidB: peerUid,
        emailA: _auth.currentUser?.email,
        emailB: email,
      );
    } catch (_) {
      // Best-effort invite cleanup.
    }
  }

  Future<void> unblockUser(String peerUid) async {
    final uid = _uid;
    if (uid == null) {
      throw ModerationException(AppConstant.authPleaseLogIn);
    }
    if (peerUid.isEmpty) return;

    final existing = await _blocks(uid).doc(peerUid).get();
    final email = (existing.data()?['blockedEmail'] as String?)
        ?.trim()
        .toLowerCase();

    final batch = _db.batch();
    batch.delete(_blocks(uid).doc(peerUid));
    if (email != null && email.isNotEmpty) {
      batch.delete(_blockedEmails(uid).doc(email));
    }
    await batch.commit();
  }

  Future<UserReport> submitReport({
    required String reportedUid,
    required ReportReason reason,
    String? description,
    Map<String, dynamic>? contentRef,
  }) async {
    final uid = _uid;
    if (uid == null) {
      throw ModerationException(AppConstant.authPleaseLogIn);
    }
    if (reportedUid.isEmpty || reportedUid == uid) {
      throw ModerationException(AppConstant.cannotReportSelf);
    }

    final trimmed = description?.trim() ?? '';
    if (trimmed.length > _maxDescriptionLength) {
      throw ModerationException(AppConstant.reportDescriptionTooLong);
    }

    final since = Timestamp.fromDate(
      DateTime.now().subtract(_duplicateReportWindow),
    );
    final dup = await _reports
        .where('reporterUid', isEqualTo: uid)
        .where('reportedUid', isEqualTo: reportedUid)
        .where('reason', isEqualTo: reason.firestoreValue)
        .where('status', isEqualTo: ReportStatus.pending.firestoreValue)
        .where('createdAt', isGreaterThan: since)
        .limit(1)
        .get();
    if (dup.docs.isNotEmpty) {
      throw ModerationException(AppConstant.reportAlreadySubmitted);
    }

    final id = _uuid.v4();
    final data = <String, dynamic>{
      'reporterUid': uid,
      'reportedUid': reportedUid,
      'reason': reason.firestoreValue,
      'status': ReportStatus.pending.firestoreValue,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (trimmed.isNotEmpty) 'description': trimmed,
      if (contentRef != null && contentRef.isNotEmpty) 'contentRef': contentRef,
    };
    await _reports.doc(id).set(data);
    return UserReport(
      id: id,
      reporterUid: uid,
      reportedUid: reportedUid,
      reason: reason,
      status: ReportStatus.pending,
      description: trimmed.isEmpty ? null : trimmed,
      contentRef: contentRef,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';

/// Reasons offered when reporting a user (App Store Guideline 1.2).
enum ReportReason {
  inappropriateProfile,
  harassment,
  fakeIdentity,
  spam,
  inappropriateContent,
  other;

  String get firestoreValue => switch (this) {
        ReportReason.inappropriateProfile => 'inappropriate_profile',
        ReportReason.harassment => 'harassment',
        ReportReason.fakeIdentity => 'fake_identity',
        ReportReason.spam => 'spam',
        ReportReason.inappropriateContent => 'inappropriate_content',
        ReportReason.other => 'other',
      };

  String get label => switch (this) {
        ReportReason.inappropriateProfile => 'Inappropriate profile or photo',
        ReportReason.harassment => 'Harassment or bullying',
        ReportReason.fakeIdentity => 'Fake identity or impersonation',
        ReportReason.spam => 'Spam or unwanted invitations',
        ReportReason.inappropriateContent => 'Inappropriate shared content',
        ReportReason.other => 'Other',
      };

  static ReportReason? fromFirestore(String? value) {
    final v = (value ?? '').trim();
    for (final reason in ReportReason.values) {
      if (reason.firestoreValue == v) return reason;
    }
    return null;
  }
}

enum ReportStatus {
  pending,
  reviewed,
  actionTaken,
  dismissed;

  String get firestoreValue => switch (this) {
        ReportStatus.pending => 'pending',
        ReportStatus.reviewed => 'reviewed',
        ReportStatus.actionTaken => 'action_taken',
        ReportStatus.dismissed => 'dismissed',
      };

  static ReportStatus fromFirestore(String? value) {
    final v = (value ?? '').trim();
    for (final status in ReportStatus.values) {
      if (status.firestoreValue == v) return status;
    }
    return ReportStatus.pending;
  }
}

class UserReport {
  const UserReport({
    required this.id,
    required this.reporterUid,
    required this.reportedUid,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.description,
    this.contentRef,
    this.updatedAt,
  });

  final String id;
  final String reporterUid;
  final String reportedUid;
  final ReportReason reason;
  final ReportStatus status;
  final String? description;
  /// Optional pointer e.g. connection note / photo URL snapshot.
  final Map<String, dynamic>? contentRef;
  final DateTime createdAt;
  final DateTime? updatedAt;

  factory UserReport.fromMap(String id, Map<String, dynamic> data) {
    return UserReport(
      id: id,
      reporterUid: (data['reporterUid'] as String? ?? '').trim(),
      reportedUid: (data['reportedUid'] as String? ?? '').trim(),
      reason: ReportReason.fromFirestore(data['reason'] as String?) ??
          ReportReason.other,
      status: ReportStatus.fromFirestore(data['status'] as String?),
      description: (data['description'] as String?)?.trim(),
      contentRef: data['contentRef'] is Map
          ? Map<String, dynamic>.from(data['contentRef'] as Map)
          : null,
      createdAt: _asDateTime(data['createdAt']) ?? DateTime.now(),
      updatedAt: _asDateTime(data['updatedAt']),
    );
  }

  static DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

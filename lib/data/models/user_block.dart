import 'package:cloud_firestore/cloud_firestore.dart';

/// A user the current account has blocked.
class UserBlock {
  const UserBlock({
    required this.blockedUid,
    required this.createdAt,
    this.blockedEmail,
    this.blockedName,
    this.photoUrl,
  });

  final String blockedUid;
  final String? blockedEmail;
  final String? blockedName;
  final String? photoUrl;
  final DateTime createdAt;

  factory UserBlock.fromMap(String blockedUid, Map<String, dynamic> data) {
    return UserBlock(
      blockedUid: blockedUid,
      blockedEmail: (data['blockedEmail'] as String?)?.trim(),
      blockedName: (data['blockedName'] as String?)?.trim(),
      photoUrl: (data['photoUrl'] as String?)?.trim(),
      createdAt: _asDateTime(data['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toCreateMap() => {
        'blockedUid': blockedUid,
        if (blockedEmail != null && blockedEmail!.isNotEmpty)
          'blockedEmail': blockedEmail,
        if (blockedName != null && blockedName!.isNotEmpty)
          'blockedName': blockedName,
        if (photoUrl != null && photoUrl!.isNotEmpty) 'photoUrl': photoUrl,
        'createdAt': FieldValue.serverTimestamp(),
      };

  static DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

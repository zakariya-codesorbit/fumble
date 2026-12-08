import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fumble/services/location/fumble_location_service.dart';

enum SyncStatus {
  pending,
  syncing,
  synced,
  failed,
  /// Removed locally while offline; Firestore delete runs on next sync.
  pendingDelete,
}

class Connection {
  const Connection({
    required this.id,
    required this.peerUid,
    required this.name,
    required this.email,
    this.photoUrl,
    this.bio,
    this.location,
    this.phone,
    this.whatsApp,
    this.note,
    this.noteUpdatedAt,
    this.sharePhone = true,
    this.shareEmail = true,
    this.shareWhatsApp = true,
    this.fumbleLocation,
    this.fumblePlace,
    this.initiatedBy,
    this.aiImageUrl,
    this.aiImageStoragePath,
    this.aiImageGenerationId,
    this.aiImageLockedAt,
    this.aiVideoUrl,
    this.aiVideoStoragePath,
    this.aiVideoGenerationId,
    this.aiVideoLockedAt,
    required this.fumbledAt,
    required this.updatedAt,
    required this.syncStatus,
  });

  final String id;
  final String peerUid;
  final String name;
  final String email;
  final String? photoUrl;
  final String? bio;
  /// Peer's profile location (city / place text).
  final String? location;
  final String? phone;
  final String? whatsApp;
  /// Shared memory note for this fumble (same text on both users' cards).
  final String? note;
  /// When [note] was last changed — used for last-write-wins sync.
  final DateTime? noteUpdatedAt;
  final bool sharePhone;
  final bool shareEmail;
  final bool shareWhatsApp;
  final FumbleLocation? fumbleLocation;
  /// Human-readable place (street/city) saved with the connection.
  final String? fumblePlace;
  /// UID of who scanned / started the fumble. Same on both users' docs.
  final String? initiatedBy;

  /// Locked AI Image Memory URL (Firebase Storage). Server-written only.
  final String? aiImageUrl;
  final String? aiImageStoragePath;
  final String? aiImageGenerationId;
  final DateTime? aiImageLockedAt;

  /// Locked AI Video Memory URL (Firebase Storage). Server-written only.
  final String? aiVideoUrl;
  final String? aiVideoStoragePath;
  final String? aiVideoGenerationId;
  final DateTime? aiVideoLockedAt;

  final DateTime fumbledAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  bool get hasLockedAiImage =>
      aiImageUrl != null && aiImageUrl!.trim().isNotEmpty;

  bool get hasLockedAiVideo =>
      aiVideoUrl != null && aiVideoUrl!.trim().isNotEmpty;

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.first;
  }

  bool get hasBio => bio != null && bio!.trim().isNotEmpty;

  bool get hasPhone => phone != null && phone!.trim().isNotEmpty;

  bool get hasWhatsApp => whatsApp != null && whatsApp!.trim().isNotEmpty;

  /// Contact shown in the connections UI (respects peer share toggles).
  String get visibleEmail => shareEmail ? email.trim() : '';

  String? get visiblePhone =>
      sharePhone && hasPhone ? phone!.trim() : null;

  String? get visibleWhatsApp =>
      shareWhatsApp && hasWhatsApp ? whatsApp!.trim() : null;

  /// True when this owner started the fumble (or legacy rows with no initiator).
  bool youInitiated(String ownerUid) {
    final initiator = initiatedBy?.trim() ?? '';
    if (initiator.isEmpty) return true;
    return initiator == ownerUid;
  }

  factory Connection.fromMap(String id, Map<String, dynamic> data) {
    final fumbledAt = _asDateTime(data['fumbledAt']) ?? DateTime.now();
    return Connection(
      id: id,
      peerUid: (data['peerUid'] as String?) ?? id,
      name: (data['name'] as String?)?.trim() ?? '',
      email: (data['email'] as String?)?.trim() ?? '',
      photoUrl: data['photoUrl'] as String?,
      bio: _blankToNull(data['bio'] as String?),
      location: _blankToNull(data['location'] as String?),
      phone: _blankToNull(data['phone'] as String?),
      whatsApp: _blankToNull(data['whatsApp'] as String?),
      note: _blankToNull(data['note'] as String?),
      noteUpdatedAt: _asDateTime(data['noteUpdatedAt']),
      sharePhone: data['sharePhone'] as bool? ?? true,
      shareEmail: data['shareEmail'] as bool? ?? true,
      shareWhatsApp: data['shareWhatsApp'] as bool? ?? true,
      fumbleLocation: FumbleLocation.fromFirestore(data['fumbleLocation']),
      fumblePlace: _blankToNull(data['fumblePlace'] as String?),
      initiatedBy: _blankToNull(data['initiatedBy'] as String?),
      aiImageUrl: _blankToNull(data['aiImageUrl'] as String?),
      aiImageStoragePath: _blankToNull(data['aiImageStoragePath'] as String?),
      aiImageGenerationId: _blankToNull(data['aiImageGenerationId'] as String?),
      aiImageLockedAt: _asDateTime(data['aiImageLockedAt']),
      aiVideoUrl: _blankToNull(data['aiVideoUrl'] as String?),
      aiVideoStoragePath: _blankToNull(data['aiVideoStoragePath'] as String?),
      aiVideoGenerationId: _blankToNull(data['aiVideoGenerationId'] as String?),
      aiVideoLockedAt: _asDateTime(data['aiVideoLockedAt']),
      fumbledAt: fumbledAt,
      updatedAt: _asDateTime(data['updatedAt']) ?? fumbledAt,
      syncStatus: SyncStatus.synced,
    );
  }

  factory Connection.fromLocalRow(Map<String, Object?> row) {
    final createdAt = DateTime.fromMillisecondsSinceEpoch(
      row['created_at'] as int,
    );
    final lat = row['fumble_lat'];
    final lng = row['fumble_lng'];
    return Connection(
      id: row['peer_uid'] as String,
      peerUid: row['peer_uid'] as String,
      name: (row['name'] as String?)?.trim() ?? '',
      email: (row['email'] as String?)?.trim() ?? '',
      photoUrl: row['photo_url'] as String?,
      bio: _blankToNull(row['bio'] as String?),
      location: _blankToNull(row['location'] as String?),
      phone: _blankToNull(row['phone'] as String?),
      whatsApp: _blankToNull(row['whatsapp'] as String?),
      note: _blankToNull(row['note'] as String?),
      noteUpdatedAt: row['note_updated_at'] is int
          ? DateTime.fromMillisecondsSinceEpoch(row['note_updated_at'] as int)
          : null,
      sharePhone: _boolFromSql(row['share_phone']),
      shareEmail: _boolFromSql(row['share_email']),
      shareWhatsApp: _boolFromSql(row['share_whatsapp']),
      fumbleLocation: lat is num && lng is num
          ? FumbleLocation(
              latitude: lat.toDouble(),
              longitude: lng.toDouble(),
            )
          : null,
      fumblePlace: _blankToNull(row['fumble_place'] as String?),
      initiatedBy: _blankToNull(row['initiated_by'] as String?),
      aiImageUrl: _blankToNull(row['ai_image_url'] as String?),
      aiImageStoragePath: _blankToNull(row['ai_image_storage_path'] as String?),
      aiImageGenerationId:
          _blankToNull(row['ai_image_generation_id'] as String?),
      aiImageLockedAt: row['ai_image_locked_at'] is int
          ? DateTime.fromMillisecondsSinceEpoch(
              row['ai_image_locked_at'] as int,
            )
          : null,
      aiVideoUrl: _blankToNull(row['ai_video_url'] as String?),
      aiVideoStoragePath: _blankToNull(row['ai_video_storage_path'] as String?),
      aiVideoGenerationId:
          _blankToNull(row['ai_video_generation_id'] as String?),
      aiVideoLockedAt: row['ai_video_locked_at'] is int
          ? DateTime.fromMillisecondsSinceEpoch(
              row['ai_video_locked_at'] as int,
            )
          : null,
      fumbledAt: createdAt,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
      syncStatus: SyncStatus.values.firstWhere(
        (status) => status.name == row['sync_status'],
        orElse: () => SyncStatus.pending,
      ),
    );
  }

  Map<String, Object?> toLocalRow(String ownerUid) {
    return {
      'owner_uid': ownerUid,
      'peer_uid': peerUid,
      'name': name,
      'email': email,
      'photo_url': photoUrl,
      'bio': bio,
      'location': location,
      'phone': phone,
      'whatsapp': whatsApp,
      'note': note,
      'note_updated_at': noteUpdatedAt?.millisecondsSinceEpoch,
      'share_phone': sharePhone ? 1 : 0,
      'share_email': shareEmail ? 1 : 0,
      'share_whatsapp': shareWhatsApp ? 1 : 0,
      'fumble_lat': fumbleLocation?.latitude,
      'fumble_lng': fumbleLocation?.longitude,
      'fumble_place': fumblePlace,
      'initiated_by': initiatedBy,
      'ai_image_url': aiImageUrl,
      'ai_image_storage_path': aiImageStoragePath,
      'ai_image_generation_id': aiImageGenerationId,
      'ai_image_locked_at': aiImageLockedAt?.millisecondsSinceEpoch,
      'ai_video_url': aiVideoUrl,
      'ai_video_storage_path': aiVideoStoragePath,
      'ai_video_generation_id': aiVideoGenerationId,
      'ai_video_locked_at': aiVideoLockedAt?.millisecondsSinceEpoch,
      'created_at': fumbledAt.millisecondsSinceEpoch,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'sync_status': syncStatus.name,
    };
  }

  Connection copyWith({
    String? name,
    String? email,
    String? photoUrl,
    String? bio,
    String? location,
    bool clearLocation = false,
    String? phone,
    bool clearPhone = false,
    String? whatsApp,
    bool clearWhatsApp = false,
    String? note,
    bool clearNote = false,
    DateTime? noteUpdatedAt,
    bool clearNoteUpdatedAt = false,
    bool? sharePhone,
    bool? shareEmail,
    bool? shareWhatsApp,
    FumbleLocation? fumbleLocation,
    bool clearFumbleLocation = false,
    String? fumblePlace,
    bool clearFumblePlace = false,
    String? initiatedBy,
    bool clearInitiatedBy = false,
    String? aiImageUrl,
    bool clearAiImageUrl = false,
    String? aiImageStoragePath,
    bool clearAiImageStoragePath = false,
    String? aiImageGenerationId,
    bool clearAiImageGenerationId = false,
    DateTime? aiImageLockedAt,
    bool clearAiImageLockedAt = false,
    String? aiVideoUrl,
    bool clearAiVideoUrl = false,
    String? aiVideoStoragePath,
    bool clearAiVideoStoragePath = false,
    String? aiVideoGenerationId,
    bool clearAiVideoGenerationId = false,
    DateTime? aiVideoLockedAt,
    bool clearAiVideoLockedAt = false,
    DateTime? fumbledAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
  }) {
    return Connection(
      id: id,
      peerUid: peerUid,
      name: name ?? this.name,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      bio: bio ?? this.bio,
      location: clearLocation ? null : (location ?? this.location),
      phone: clearPhone ? null : (phone ?? this.phone),
      whatsApp: clearWhatsApp ? null : (whatsApp ?? this.whatsApp),
      note: clearNote ? null : (note ?? this.note),
      noteUpdatedAt: clearNoteUpdatedAt
          ? null
          : (noteUpdatedAt ?? this.noteUpdatedAt),
      sharePhone: sharePhone ?? this.sharePhone,
      shareEmail: shareEmail ?? this.shareEmail,
      shareWhatsApp: shareWhatsApp ?? this.shareWhatsApp,
      fumbleLocation: clearFumbleLocation
          ? null
          : (fumbleLocation ?? this.fumbleLocation),
      fumblePlace: clearFumblePlace
          ? null
          : (fumblePlace ?? this.fumblePlace),
      initiatedBy: clearInitiatedBy
          ? null
          : (initiatedBy ?? this.initiatedBy),
      aiImageUrl: clearAiImageUrl ? null : (aiImageUrl ?? this.aiImageUrl),
      aiImageStoragePath: clearAiImageStoragePath
          ? null
          : (aiImageStoragePath ?? this.aiImageStoragePath),
      aiImageGenerationId: clearAiImageGenerationId
          ? null
          : (aiImageGenerationId ?? this.aiImageGenerationId),
      aiImageLockedAt: clearAiImageLockedAt
          ? null
          : (aiImageLockedAt ?? this.aiImageLockedAt),
      aiVideoUrl: clearAiVideoUrl ? null : (aiVideoUrl ?? this.aiVideoUrl),
      aiVideoStoragePath: clearAiVideoStoragePath
          ? null
          : (aiVideoStoragePath ?? this.aiVideoStoragePath),
      aiVideoGenerationId: clearAiVideoGenerationId
          ? null
          : (aiVideoGenerationId ?? this.aiVideoGenerationId),
      aiVideoLockedAt: clearAiVideoLockedAt
          ? null
          : (aiVideoLockedAt ?? this.aiVideoLockedAt),
      fumbledAt: fumbledAt ?? this.fumbledAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  bool sameContent(Connection other) {
    return peerUid == other.peerUid &&
        name == other.name &&
        email == other.email &&
        photoUrl == other.photoUrl &&
        bio == other.bio &&
        location == other.location &&
        phone == other.phone &&
        whatsApp == other.whatsApp &&
        note == other.note &&
        noteUpdatedAt == other.noteUpdatedAt &&
        sharePhone == other.sharePhone &&
        shareEmail == other.shareEmail &&
        shareWhatsApp == other.shareWhatsApp &&
        fumbleLocation?.latitude == other.fumbleLocation?.latitude &&
        fumbleLocation?.longitude == other.fumbleLocation?.longitude &&
        fumblePlace == other.fumblePlace &&
        initiatedBy == other.initiatedBy &&
        aiImageUrl == other.aiImageUrl &&
        aiImageStoragePath == other.aiImageStoragePath &&
        aiImageGenerationId == other.aiImageGenerationId &&
        aiImageLockedAt == other.aiImageLockedAt &&
        aiVideoUrl == other.aiVideoUrl &&
        aiVideoStoragePath == other.aiVideoStoragePath &&
        aiVideoGenerationId == other.aiVideoGenerationId &&
        aiVideoLockedAt == other.aiVideoLockedAt &&
        fumbledAt == other.fumbledAt &&
        syncStatus == other.syncStatus;
  }

  static bool _boolFromSql(Object? value) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    return true;
  }

  static String? _blankToNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}

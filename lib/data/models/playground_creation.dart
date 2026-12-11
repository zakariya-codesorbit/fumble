import 'package:cloud_firestore/cloud_firestore.dart';

/// Owner's Playground adventure AI creation (dual-identity preset video).
class PlaygroundCreation {
  const PlaygroundCreation({
    required this.id,
    required this.ownerUid,
    required this.creationType,
    required this.status,
    this.peerUid,
    this.peerName,
    this.adventureId,
    this.title,
    this.outputImageUrl,
    this.outputVideoUrl,
    this.storagePath,
    this.tokenCost,
    this.modelId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String ownerUid;
  final String creationType;
  final String status;
  final String? peerUid;
  final String? peerName;
  final String? adventureId;
  final String? title;
  final String? outputImageUrl;
  final String? outputVideoUrl;
  final String? storagePath;
  final int? tokenCost;
  final String? modelId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPlaygroundVideo => creationType == 'playground_video';
  bool get succeeded => status == 'succeeded';
  bool get isRunning => status == 'pending' || status == 'running';

  factory PlaygroundCreation.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? const {};
    return PlaygroundCreation.fromMap(doc.id, data);
  }

  factory PlaygroundCreation.fromMap(String id, Map<String, dynamic> data) {
    DateTime? ts(dynamic v) {
      if (v is Timestamp) return v.toDate();
      return null;
    }

    return PlaygroundCreation(
      id: id,
      ownerUid: (data['ownerUid'] as String?)?.trim() ?? '',
      creationType: (data['creationType'] as String?)?.trim() ?? '',
      status: (data['status'] as String?)?.trim() ?? 'pending',
      peerUid: (data['peerUid'] as String?)?.trim(),
      peerName: (data['peerName'] as String?)?.trim(),
      adventureId: (data['adventureId'] as String?)?.trim(),
      title: (data['title'] as String?)?.trim(),
      outputImageUrl: (data['outputImageUrl'] as String?)?.trim(),
      outputVideoUrl: (data['outputVideoUrl'] as String?)?.trim(),
      storagePath: (data['storagePath'] as String?)?.trim(),
      tokenCost: (data['tokenCost'] as num?)?.toInt(),
      modelId: (data['modelId'] as String?)?.trim(),
      createdAt: ts(data['createdAt']),
      updatedAt: ts(data['updatedAt']),
    );
  }
}

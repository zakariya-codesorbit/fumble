import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/connection_local_store.dart';
import '../../data/db/local_prefs.dart';
import '../../data/db/pending_fumble_local_store.dart';
import '../../data/models/connection.dart';
import '../../data/models/half_fumble.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/user_block.dart';
import '../../data/models/wait2_creation.dart';
import '../../data/repositories/connection_repository.dart';
import '../../data/repositories/fumble_code_repository.dart';
import '../../data/repositories/half_fumble_repository.dart';
import '../../data/repositories/moderation_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../../services/auth/auth_service.dart';
import '../../services/fumble/fumble_service.dart';
import '../../services/half_fumble/invite_link_service.dart';
import '../../services/offline/connection_sync.dart';
import '../../services/offline/offline_fumble_queue.dart';
import '../../services/speech/voice_memory_service.dart';
import '../../services/speech/voice_template_service.dart';
import '../../services/ai/ai_image_memory_service.dart';
import '../../services/ai/ai_video_memory_service.dart';
import '../../services/ai/half_fumble_ai_image_service.dart';
import '../../services/ai/make_my_picture_ai_service.dart';
import '../../services/ai/wait_2_ai_image_service.dart';
import '../../services/ai/wait_2_ai_video_service.dart';
import '../../services/storage/profile_photo_service.dart';
import '../../services/storage/wait2_media_service.dart';

final aiImageMemoryServiceProvider = Provider<AiImageMemoryService>((ref) {
  return AiImageMemoryService();
});

final aiVideoMemoryServiceProvider = Provider<AiVideoMemoryService>((ref) {
  return AiVideoMemoryService();
});

final halfFumbleAiImageServiceProvider = Provider<HalfFumbleAiImageService>((
  ref,
) {
  return HalfFumbleAiImageService();
});

final makeMyPictureAiServiceProvider = Provider<MakeMyPictureAiService>((ref) {
  return MakeMyPictureAiService();
});

/// True while Make My Picture AI is running (survives tab switches).
final makeMyPictureInFlightProvider = StateProvider<bool>((ref) => false);

final wait2AiImageServiceProvider = Provider<Wait2AiImageService>((ref) {
  return Wait2AiImageService();
});

final wait2AiVideoServiceProvider = Provider<Wait2AiVideoService>((ref) {
  return Wait2AiVideoService();
});

final wait2MediaServiceProvider = Provider<Wait2MediaService>((ref) {
  return Wait2MediaService();
});

/// Owner's Wait 2 creations (newest first).
final wait2CreationsProvider =
    StreamProvider.autoDispose<List<Wait2Creation>>((ref) {
  final uid = ref.watch(authServiceProvider).currentUser?.uid;
  if (uid == null) {
    return Stream.value(const <Wait2Creation>[]);
  }
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('wait2Creations')
      .orderBy('createdAt', descending: true)
      .limit(24)
      .snapshots()
      .map((snap) => snap.docs.map(Wait2Creation.fromDoc).toList());
});

final voiceMemoryServiceProvider = Provider<VoiceMemoryService>((ref) {
  final service = VoiceMemoryService();
  ref.onDispose(service.dispose);
  return service;
});

final voiceTemplateServiceProvider = Provider<VoiceTemplateService>((ref) {
  final service = VoiceTemplateService();
  ref.onDispose(service.dispose);
  return service;
});

final pendingFumbleLocalStoreProvider = Provider<PendingFumbleLocalStore>((
  ref,
) {
  return PendingFumbleLocalStore();
});

final fumbleCodeRepositoryProvider = Provider<FumbleCodeRepository>((ref) {
  return FumbleCodeRepository();
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(fumbleCodes: ref.read(fumbleCodeRepositoryProvider));
});

final connectionLocalStoreProvider = Provider<ConnectionLocalStore>((ref) {
  return ConnectionLocalStore();
});

final connectionRepositoryProvider = Provider<ConnectionRepository>((ref) {
  return ConnectionRepository(
    userRepository: ref.read(userRepositoryProvider),
    fumbleCodes: ref.read(fumbleCodeRepositoryProvider),
    localStore: ref.read(connectionLocalStoreProvider),
  );
});

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(userRepository: ref.read(userRepositoryProvider));
});

final profilePhotoServiceProvider = Provider<ProfilePhotoService>((ref) {
  return ProfilePhotoService();
});

final offlineQueueProvider = Provider<OfflineFumbleQueue>((ref) {
  final queue = OfflineFumbleQueue(
    localStore: ref.read(pendingFumbleLocalStoreProvider),
  );
  ref.onDispose(queue.dispose);
  return queue;
});

final fumbleServiceProvider = Provider<FumbleService>((ref) {
  final queue = ref.read(offlineQueueProvider);
  final service = FumbleService(
    userRepository: ref.read(userRepositoryProvider),
    fumbleCodeRepository: ref.read(fumbleCodeRepositoryProvider),
    connectionRepository: ref.read(connectionRepositoryProvider),
    moderationRepository: ref.read(moderationRepositoryProvider),
    pendingRepo: ref.read(pendingFumbleLocalStoreProvider),
    queue: queue,
  );
  queue.attachFumbleService(service);
  return service;
});

final connectionSyncProvider = Provider<ConnectionSync>((ref) {
  final sync = ConnectionSync(
    repository: ref.read(connectionRepositoryProvider),
    currentUid: () => ref.read(authServiceProvider).currentUser?.uid,
    onKick: () {
      // Inbound Half Fumble invites are a one-shot Future — refresh with sync.
      ref.invalidate(incomingInvitationsProvider);
    },
  );
  ref.onDispose(sync.dispose);
  return sync;
});

void _refreshConnectionsLists({
  required String? uid,
  required ConnectionRepository connections,
  required ConnectionSync sync,
}) {
  if (uid == null || uid.isEmpty) return;
  connections.refreshConnections(uid);
  sync.kick();
}

/// Fresh Fumbled list (local emit + cloud sync) and Half Fumble inbound invites.
///
/// Riverpod 2 keeps [Ref] and [WidgetRef] as separate types, so both get helpers.
extension RefreshConnectionsListsRef on Ref {
  void refreshConnectionsLists() {
    _refreshConnectionsLists(
      uid: read(authServiceProvider).currentUser?.uid,
      connections: read(connectionRepositoryProvider),
      sync: read(connectionSyncProvider),
    );
  }
}

extension RefreshConnectionsListsWidgetRef on WidgetRef {
  void refreshConnectionsLists() {
    _refreshConnectionsLists(
      uid: read(authServiceProvider).currentUser?.uid,
      connections: read(connectionRepositoryProvider),
      sync: read(connectionSyncProvider),
    );
  }
}

/// Starts offline sync once the provider graph exists.
/// The queue object is stable, so this does not need to rebuild [FumbleService].
final appStartupProvider = Provider<void>((ref) {
  ref.read(offlineQueueProvider).start();
  ref.read(connectionSyncProvider).start();
  ref.listen(currentUserProfileProvider, (_, next) {
    final profile = next.valueOrNull;
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (profile == null || profile.uid != uid) return;
    unawaited(LocalPrefs.saveUserProfile(profile));
  });
  ref.listen(authStateProvider, (_, next) {
    if (next.valueOrNull != null) {
      ref.read(connectionSyncProvider).kick();
    }
  });
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final auth = ref.watch(authStateProvider).valueOrNull;
  if (auth == null) return Stream<UserProfile?>.value(null);
  return ref.watch(userRepositoryProvider).watchUserProfile(auth.uid);
});

/// Optimistic share flags so the Fumble QR updates before Firestore catches up.
final shareVisibilityProvider =
    StateProvider<({bool sharePhone, bool shareEmail, bool shareWhatsApp})?>(
      (ref) => null,
    );

final connectionsProvider = StreamProvider<List<Connection>>((ref) {
  final auth = ref.watch(authStateProvider).valueOrNull;
  if (auth == null) return Stream<List<Connection>>.value(const []);
  return ref.watch(connectionRepositoryProvider).watchConnections(auth.uid);
});

final halfFumbleRepositoryProvider = Provider<HalfFumbleRepository>((ref) {
  return HalfFumbleRepository();
});

final moderationRepositoryProvider = Provider<ModerationRepository>((ref) {
  return ModerationRepository(
    connections: ref.read(connectionRepositoryProvider),
    halfFumbles: ref.read(halfFumbleRepositoryProvider),
  );
});

final blockedUsersProvider = StreamProvider<List<UserBlock>>((ref) {
  final auth = ref.watch(authStateProvider).valueOrNull;
  if (auth == null) return Stream<List<UserBlock>>.value(const []);
  return ref.watch(moderationRepositoryProvider).watchBlocks(auth.uid);
});

final inviteLinkServiceProvider = Provider<InviteLinkService>((ref) {
  return InviteLinkService();
});

final halfFumblesProvider = StreamProvider<List<HalfFumble>>((ref) {
  final auth = ref.watch(authStateProvider).valueOrNull;
  if (auth == null) return Stream<List<HalfFumble>>.value(const []);
  return ref.watch(halfFumbleRepositoryProvider).watchHalfFumbles(auth.uid);
});

/// Inbound Half Fumble invitations for the signed-in user's verified email.
final incomingInvitationsProvider =
    FutureProvider.autoDispose<List<HalfFumbleInvitation>>((ref) async {
  final auth = ref.watch(authServiceProvider);
  final user = auth.currentUser;
  if (user == null) return const [];
  await auth.reloadUser();
  if (!auth.isEmailVerified) return const [];
  final email = (auth.currentUser?.email ?? '').trim();
  if (email.isEmpty) return const [];
  final invites = await ref
      .read(halfFumbleRepositoryProvider)
      .pendingInvitationsForEmail(HalfFumble.normalizeEmail(email));
  final uid = user.uid;
  final moderation = ref.read(moderationRepositoryProvider);
  final filtered = <HalfFumbleInvitation>[];
  for (final invite in invites) {
    final blocked = await moderation.isBlockedEitherWay(
      uidA: uid,
      uidB: invite.inviterUserId,
    );
    if (!blocked) filtered.add(invite);
  }
  return filtered;
});

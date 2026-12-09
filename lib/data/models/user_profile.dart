import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    required this.fumbleCode,
    this.bio,
    this.aboutMe,
    this.location,
    this.phone,
    this.whatsApp,
    this.sharePhone = true,
    this.shareEmail = true,
    this.shareWhatsApp = true,
    this.gender,
    this.aiCoins = 100,
    this.voiceCloneReady = false,
    this.voiceSampleUrl,
    this.voiceCloneId,
    this.klingVoiceId,
    this.voicePreviewUrl,
    this.createdAt,
    this.lastActiveAt,
  });

  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final String fumbleCode;
  final String? bio;
  final String? aboutMe;
  final String? location;
  final String? phone;
  final String? whatsApp;
  final bool sharePhone;
  final bool shareEmail;
  final bool shareWhatsApp;

  /// `male` | `female` when set.
  final String? gender;

  /// Tokens for AI image / dialogue generation.
  final int aiCoins;

  /// True after a successful Fal voice-clone enrollment.
  final bool voiceCloneReady;

  /// Uploaded reference sample used for cloning.
  final String? voiceSampleUrl;

  /// MiniMax / Fal custom voice id (preview TTS).
  final String? voiceCloneId;

  /// Kling create-voice id bound to Full / Wait 2 video @Element1.
  final String? klingVoiceId;

  /// AI-spoken preview of the cloned voice.
  final String? voicePreviewUrl;

  final DateTime? createdAt;
  final DateTime? lastActiveAt;

  static const String genderMale = 'male';
  static const String genderFemale = 'female';

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.first;
  }

  bool get hasPhoto => _filled(photoUrl);

  bool get hasPhone => _filled(phone);

  bool get hasWhatsApp => _filled(whatsApp);

  bool get hasBio => _filled(bio);

  bool get hasAboutMe => _filled(aboutMe);

  bool get hasLocation => _filled(location);

  bool get hasVoicePreview => _filled(voicePreviewUrl);

  bool get isOnboardingComplete => hasPhoto && hasPhone;

  /// Contact values exposed to connections / QR when sharing is on.
  String get publicEmail => shareEmail ? email.trim() : '';

  String? get publicPhone => sharePhone && _filled(phone) ? phone!.trim() : null;

  String? get publicWhatsApp =>
      shareWhatsApp && _filled(whatsApp) ? whatsApp!.trim() : null;

  static bool _filled(String? value) =>
      value != null && value.trim().isNotEmpty;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    return UserProfile(
      uid: uid,
      name: (data['name'] as String?)?.trim() ?? '',
      email: (data['email'] as String?)?.trim() ?? '',
      photoUrl: data['photoUrl'] as String?,
      fumbleCode: (data['fumbleCode'] as String?) ?? '',
      bio: (data['bio'] as String?)?.trim(),
      aboutMe: (data['aboutMe'] as String?)?.trim(),
      location: (data['location'] as String?)?.trim(),
      phone: (data['phone'] as String?)?.trim(),
      whatsApp: (data['whatsApp'] as String?)?.trim(),
      sharePhone: data['sharePhone'] as bool? ?? true,
      shareEmail: data['shareEmail'] as bool? ?? true,
      shareWhatsApp: data['shareWhatsApp'] as bool? ?? true,
      gender: _normalizeGender(data['gender'] as String?),
      // Must match server: missing field means unset (0), not a fake 100.
      // New profiles write aiCoins on create; generate seeds older accounts.
      aiCoins: (data['aiCoins'] as num?)?.toInt() ?? 0,
      voiceCloneReady: data['voiceCloneReady'] as bool? ?? false,
      voiceSampleUrl: (data['voiceSampleUrl'] as String?)?.trim(),
      voiceCloneId: (data['voiceCloneId'] as String?)?.trim(),
      klingVoiceId: (data['klingVoiceId'] as String?)?.trim(),
      voicePreviewUrl: (data['voicePreviewUrl'] as String?)?.trim(),
      createdAt: _asDateTime(data['createdAt']),
      lastActiveAt: _asDateTime(data['lastActiveAt']),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'fumbleCode': fumbleCode,
      'bio': bio,
      'aboutMe': aboutMe,
      'location': location,
      'phone': phone,
      'whatsApp': whatsApp,
      'sharePhone': sharePhone,
      'shareEmail': shareEmail,
      'shareWhatsApp': shareWhatsApp,
      'gender': gender,
      'aiCoins': aiCoins,
      'voiceCloneReady': voiceCloneReady,
      'voiceSampleUrl': voiceSampleUrl,
      'voiceCloneId': voiceCloneId,
      'klingVoiceId': klingVoiceId,
      'voicePreviewUrl': voicePreviewUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActiveAt': FieldValue.serverTimestamp(),
    };
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? photoUrl,
    String? fumbleCode,
    String? bio,
    String? aboutMe,
    String? location,
    String? phone,
    String? whatsApp,
    bool? sharePhone,
    bool? shareEmail,
    bool? shareWhatsApp,
    String? gender,
    bool clearGender = false,
    int? aiCoins,
    bool? voiceCloneReady,
    String? voiceSampleUrl,
    String? voiceCloneId,
    String? klingVoiceId,
    String? voicePreviewUrl,
    bool clearVoice = false,
    DateTime? createdAt,
    DateTime? lastActiveAt,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      fumbleCode: fumbleCode ?? this.fumbleCode,
      bio: bio ?? this.bio,
      aboutMe: aboutMe ?? this.aboutMe,
      location: location ?? this.location,
      phone: phone ?? this.phone,
      whatsApp: whatsApp ?? this.whatsApp,
      sharePhone: sharePhone ?? this.sharePhone,
      shareEmail: shareEmail ?? this.shareEmail,
      shareWhatsApp: shareWhatsApp ?? this.shareWhatsApp,
      gender: clearGender ? null : (gender ?? this.gender),
      aiCoins: aiCoins ?? this.aiCoins,
      voiceCloneReady: clearVoice ? false : (voiceCloneReady ?? this.voiceCloneReady),
      voiceSampleUrl:
          clearVoice ? null : (voiceSampleUrl ?? this.voiceSampleUrl),
      voiceCloneId: clearVoice ? null : (voiceCloneId ?? this.voiceCloneId),
      klingVoiceId: clearVoice ? null : (klingVoiceId ?? this.klingVoiceId),
      voicePreviewUrl:
          clearVoice ? null : (voicePreviewUrl ?? this.voicePreviewUrl),
      createdAt: createdAt ?? this.createdAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
    );
  }

  Map<String, dynamic> toCacheJson() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'fumbleCode': fumbleCode,
      'bio': bio,
      'aboutMe': aboutMe,
      'location': location,
      'phone': phone,
      'whatsApp': whatsApp,
      'sharePhone': sharePhone,
      'shareEmail': shareEmail,
      'shareWhatsApp': shareWhatsApp,
      'gender': gender,
      'aiCoins': aiCoins,
      'voiceCloneReady': voiceCloneReady,
      'voiceSampleUrl': voiceSampleUrl,
      'voiceCloneId': voiceCloneId,
      'klingVoiceId': klingVoiceId,
      'voicePreviewUrl': voicePreviewUrl,
      'createdAt': createdAt?.millisecondsSinceEpoch,
    };
  }

  factory UserProfile.fromCacheJson(Map<String, dynamic> json) {
    final createdAtMs = json['createdAt'];
    return UserProfile(
      uid: (json['uid'] as String?)?.trim() ?? '',
      name: (json['name'] as String?)?.trim() ?? '',
      email: (json['email'] as String?)?.trim() ?? '',
      photoUrl: json['photoUrl'] as String?,
      fumbleCode: (json['fumbleCode'] as String?) ?? '',
      bio: (json['bio'] as String?)?.trim(),
      aboutMe: (json['aboutMe'] as String?)?.trim(),
      location: (json['location'] as String?)?.trim(),
      phone: (json['phone'] as String?)?.trim(),
      whatsApp: (json['whatsApp'] as String?)?.trim(),
      sharePhone: json['sharePhone'] as bool? ?? true,
      shareEmail: json['shareEmail'] as bool? ?? true,
      shareWhatsApp: json['shareWhatsApp'] as bool? ?? true,
      gender: _normalizeGender(json['gender'] as String?),
      aiCoins: (json['aiCoins'] as num?)?.toInt() ?? 0,
      voiceCloneReady: json['voiceCloneReady'] as bool? ?? false,
      voiceSampleUrl: (json['voiceSampleUrl'] as String?)?.trim(),
      voiceCloneId: (json['voiceCloneId'] as String?)?.trim(),
      klingVoiceId: (json['klingVoiceId'] as String?)?.trim(),
      voicePreviewUrl: (json['voicePreviewUrl'] as String?)?.trim(),
      createdAt: createdAtMs is int
          ? DateTime.fromMillisecondsSinceEpoch(createdAtMs)
          : null,
    );
  }

  static String? _normalizeGender(String? value) {
    final g = value?.trim().toLowerCase();
    if (g == genderMale || g == genderFemale) return g;
    return null;
  }

  static DateTime? _asDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

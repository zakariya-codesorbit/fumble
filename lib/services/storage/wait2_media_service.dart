import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import 'package:fumble/utils/constant.dart';

/// Pick + upload Wait 2 reference / gallery stills under the owner's wait2 path.
class Wait2MediaService {
  Wait2MediaService({
    ImagePicker? picker,
    FirebaseStorage? storage,
    FirebaseAuth? auth,
  })  : _picker = picker ?? ImagePicker(),
        _storage = storage ?? FirebaseStorage.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final ImagePicker _picker;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;

  static const int maxBytes = 8 * 1024 * 1024;
  static const int maxImages = 6;

  Future<List<XFile>> pickImages({int limit = maxImages}) async {
    final files = await _picker.pickMultiImage(
      imageQuality: 90,
      limit: limit,
    );
    return files;
  }

  /// Uploads images for a pending creation; returns download URLs.
  Future<List<String>> uploadInputs({
    required String creationId,
    required List<XFile> files,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw Wait2MediaException(AppConstant.pleaseSignInAgain);
    }
    if (files.isEmpty) return const [];
    if (files.length > maxImages) {
      throw Wait2MediaException(AppConstant.wait2TooManyImages);
    }

    final urls = <String>[];
    for (var i = 0; i < files.length; i++) {
      final file = File(files[i].path);
      final size = await file.length();
      if (size <= 0 || size > maxBytes) {
        throw Wait2MediaException(AppConstant.wait2MediaTooLarge);
      }
      final name =
          '${const Uuid().v4()}_${i.toString().padLeft(2, '0')}.jpg';
      final ref = _storage
          .ref()
          .child('users')
          .child(uid)
          .child('wait2')
          .child(creationId)
          .child('inputs')
          .child(name);
      await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      urls.add(await ref.getDownloadURL());
    }
    return urls;
  }
}

class Wait2MediaException implements Exception {
  Wait2MediaException(this.message);
  final String message;

  @override
  String toString() => message;
}

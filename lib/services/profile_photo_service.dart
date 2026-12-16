import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'profile_photo_processor.dart';

class ProfilePhotoService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  final ProfilePhotoProcessor _processor;

  ProfilePhotoService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    ProfilePhotoProcessor? processor,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _processor = processor ?? const ProfilePhotoProcessor();

  static const String collectionName = 'profilePhotos';

  // Oturumdaki kullanıcının kimliğini getirir.
  String _requireCurrentUserId() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Aktif kullanıcı bulunamadı.');
    }

    return user.uid;
  }

  DocumentReference<Map<String, dynamic>> _photoReference(String userId) {
    if (userId.trim().isEmpty || userId.contains('/')) {
      throw ArgumentError('Geçersiz kullanıcı kimliği.');
    }

    return _firestore.collection(collectionName).doc(userId);
  }

  // Profil fotoğrafını gerçek zamanlı dinler.
  Stream<Uint8List?> watchProfilePhoto(
    String userId, {
    bool requireServerConfirmation = false,
  }) {
    return _photoReference(userId)
        .snapshots(includeMetadataChanges: requireServerConfirmation)
        .map<Uint8List?>((snapshot) {
          if (requireServerConfirmation &&
              (snapshot.metadata.isFromCache ||
                  snapshot.metadata.hasPendingWrites)) {
            return null;
          }

          if (!snapshot.exists) {
            return null;
          }

          final photo = snapshot.data()?['photo'];

          if (photo is! Blob ||
              photo.bytes.isEmpty ||
              photo.bytes.lengthInBytes > ProfilePhotoProcessor.maxFileSize) {
            throw const FormatException('Geçersiz profil fotoğrafı verisi.');
          }

          return photo.bytes;
        });
  }

  // Fotoğrafı sıkıştırır ve kaydeder.
  Future<void> saveProfilePhoto(Uint8List originalBytes) async {
    final userId = _requireCurrentUserId();

    if (originalBytes.isEmpty) {
      throw const FormatException('Fotoğraf dosyası boş.');
    }

    final compressedPhoto = await _processor.process(originalBytes);

    if (compressedPhoto.isEmpty ||
        compressedPhoto.lengthInBytes > ProfilePhotoProcessor.maxFileSize) {
      throw StateError('Fotoğraf izin verilen boyut sınırını aşıyor.');
    }

    if (_requireCurrentUserId() != userId) {
      throw StateError('Kullanıcı oturumu değişti.');
    }

    await _photoReference(userId).set({
      'photo': Blob(compressedPhoto),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Kullanıcının kendi profil fotoğrafını kaldırır.
  Future<void> deleteProfilePhoto() async {
    final userId = _requireCurrentUserId();

    await _photoReference(userId).delete();
  }
}

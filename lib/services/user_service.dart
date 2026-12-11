import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Kullanıcı profili oluşturma
  Future<void> createUserProfile({
    required String uid,
    required String firstName,
    required String lastName,
    required String email,
  }) async {
    await _firestore.collection('users').doc(uid).set({
      'uid': uid,
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'email': email.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Kullanıcı profilinin varlığını dinleme
  Stream<bool> watchUserProfile(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .where(
          (snapshot) =>
              !snapshot.metadata.hasPendingWrites &&
              (snapshot.exists || !snapshot.metadata.isFromCache),
        )
        .map((snapshot) => snapshot.exists);
  }

  // YENİ: Kullanıcı bilgilerini gerçek zamanlı getir.
  Stream<UserModel> watchUserDetails(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((snapshot) => UserModel.fromDocument(snapshot));
  }

  // YENİ: Kişisel bilgileri güncelle.
  // Kişisel bilgileri ve görünen isimleri güncelle.
  Future<void> updatePersonalDetails({
    required String uid,
    required String firstName,
    required String lastName,
    required int? age,
    required String occupation,
    required String bio,
  }) async {
    final trimmedFirstName = firstName.trim();
    final trimmedLastName = lastName.trim();
    final trimmedOccupation = occupation.trim();
    final trimmedBio = bio.trim();

    if (trimmedFirstName.isEmpty ||
        trimmedFirstName.length > 60 ||
        trimmedLastName.isEmpty ||
        trimmedLastName.length > 60) {
      throw ArgumentError('Geçersiz ad veya soyad.');
    }

    if (age != null && (age < 1 || age > 120)) {
      throw ArgumentError('Geçersiz yaş bilgisi.');
    }

    if (trimmedOccupation.length > 60) {
      throw ArgumentError('Meslek bilgisi çok uzun.');
    }

    if (trimmedBio.length > 250) {
      throw ArgumentError('Hakkımda bilgisi çok uzun.');
    }

    final displayName = '$trimmedFirstName $trimmedLastName';

    final userRef = _firestore.collection('users').doc(uid);

    final roommateRef = _firestore.collection('roommateProfiles').doc(uid);

    await _firestore.runTransaction((transaction) async {
      final userSnapshot = await transaction.get(userRef);

      if (!userSnapshot.exists) {
        throw StateError('Kullanıcı profili bulunamadı.');
      }

      final user = UserModel.fromDocument(userSnapshot);

      final nameChanged =
          user.firstName != trimmedFirstName ||
          user.lastName != trimmedLastName;

      // Transaction içinde önce okuma işlemleri yapılır.
      final roommateSnapshot = nameChanged
          ? await transaction.get(roommateRef)
          : null;

      // 1. Kullanıcının kişisel bilgilerini güncelle.
      transaction.update(userRef, {
        'firstName': trimmedFirstName,
        'lastName': trimmedLastName,
        'age': age ?? FieldValue.delete(),

        'occupation': trimmedOccupation.isEmpty
            ? FieldValue.delete()
            : trimmedOccupation,

        'bio': trimmedBio.isEmpty ? FieldValue.delete() : trimmedBio,

        'updatedAt': FieldValue.serverTimestamp(),
      });

      // 2. Yayınlanan eşleşme profilindeki ismi güncelle.
      if (nameChanged && roommateSnapshot?.exists == true) {
        transaction.update(roommateRef, {
          'displayName': displayName,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // 3. Kullanıcı bir eve üyeyse üye ismini güncelle.
      if (nameChanged && user.hasHouse) {
        final memberRef = _firestore
            .collection('houses')
            .doc(user.houseId!)
            .collection('members')
            .doc(uid);

        transaction.update(memberRef, {'displayName': displayName});
      }
    });
  }
}

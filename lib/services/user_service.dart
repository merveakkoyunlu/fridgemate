import 'package:cloud_firestore/cloud_firestore.dart';

class UserService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  // Kullanıcı profilini oluşturma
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

  // YENİ: Kullanıcı profilinin varlığını dinleme
  Stream<bool> watchUserProfile(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .where((snapshot) =>
           !snapshot.metadata.hasPendingWrites &&
            (snapshot.exists ||
            !snapshot.metadata.isFromCache))
                .map((snapshot) => snapshot.exists);
  }
}
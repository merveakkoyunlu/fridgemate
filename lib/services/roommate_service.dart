import '../models/roommate_profile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/lifestyle_preferences.dart';
import '../models/user_model.dart';

class RoommateService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Oturum açmış kullanıcının UID bilgisi
  String get _currentUserId {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Kullanıcı oturum açmamış.');
    }

    return user.uid;
  }

  // Kullanıcının yaşam tercihlerini getirir.
  Future<LifestylePreferences> getPreferences() async {
    final document = await _firestore
        .collection('users')
        .doc(_currentUserId)
        .get();

    final user = UserModel.fromDocument(document);

    return user.preferences;
  }

  // Yaşam tercihlerini kaydeder.
  Future<void> savePreferences(
      LifestylePreferences preferences,
      ) async {
    if (!preferences.isComplete) {
      throw ArgumentError(
        'Bütün yaşam tercihleri tamamlanmalıdır.',
      );
    }

    final uid = _currentUserId;

    final userRef = _firestore
        .collection('users')
        .doc(uid);

    final profileRef = _firestore
        .collection('roommateProfiles')
        .doc(uid);

    await _firestore.runTransaction((transaction) async {
      final profile = await transaction.get(profileRef);

      // Özel kullanıcı profilini güncelle.
      transaction.update(userRef, {
        'preferences': preferences.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Kullanıcı eşleşmeye katılmışsa
      // paylaşılabilir profilini de güncelle.
      if (profile.exists) {
        transaction.update(profileRef, {
          'preferences': preferences.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  // Kullanıcı eşleşmeye katılmış mı?
  Future<bool> isPublished() async {
    final document = await _firestore
        .collection('roommateProfiles')
        .doc(_currentUserId)
        .get();

    return document.exists;
  }

  // Kullanıcıyı eşleşme sistemine dahil eder.
  Future<void> publishProfile() async {
    final uid = _currentUserId;

    final userRef = _firestore
        .collection('users')
        .doc(uid);

    final profileRef = _firestore
        .collection('roommateProfiles')
        .doc(uid);

    await _firestore.runTransaction((transaction) async {
      final document = await transaction.get(userRef);

      final user = UserModel.fromDocument(document);

      if (!user.hasCompletePreferences) {
        throw StateError(
          'Önce yaşam tercihleri tamamlanmalıdır.',
        );
      }

      transaction.set(profileRef, {
        'uid': uid,
        'displayName': user.firstName,
        'preferences': user.preferences.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Kullanıcıyı eşleşme sisteminden çıkarır.
  Future<void> unpublishProfile() async {
    await _firestore
        .collection('roommateProfiles')
        .doc(_currentUserId)
        .delete();
  }


// Eşleşmeye açık diğer kullanıcıları getirir.
  Future<List<RoommateProfile>> getAvailableProfiles() async {
    final uid = _currentUserId;

    final snapshot = await _firestore
        .collection('roommateProfiles')
        .get(const GetOptions(source: Source.server));

    final profiles = <RoommateProfile>[];

    for (final document in snapshot.docs) {

      // Kullanıcının kendisiyle eşleşmesini engeller.
      if (document.id == uid) {
        continue;
      }

      try {
        final profile = RoommateProfile.fromMap(
          document.data(),
        );

        // Geçersiz ve eksik profilleri dahil etmez.
        if (profile.uid == document.id &&
            profile.preferences.isComplete) {
          profiles.add(profile);
        }
      } on FormatException {
        continue;
      }
    }

    return profiles;
  }

}

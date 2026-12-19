
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/lifestyle_preferences.dart';
import '../models/roommate_profile.dart';
import '../models/roommate_search_preferences.dart';

class RoommateService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Oturum açmış kullanıcının ID bilgisi
  String get _uid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Oturum açılmamış.');
    }

    return user.uid;
  }

  // Kullanıcının yaşam alışkanlıklarını getir
  Future<LifestylePreferences> getPreferences() async {
    final snapshot = await _firestore
        .collection('users')
        .doc(_uid)
        .get();

    final data = snapshot.data();

    if (data == null) {
      throw StateError('Kullanıcı profili bulunamadı.');
    }

    final rawPreferences = data['preferences'];

    if (rawPreferences is! Map<String, dynamic>) {
      return const LifestylePreferences();
    }

    return LifestylePreferences.fromMap(rawPreferences);
  }

  // YENİ: Arama tercihlerini getir
  Future<RoommateSearchPreferences?>
  getSearchPreferences() async {

    final snapshot = await _firestore
        .collection('users')
        .doc(_uid)
        .get();

    final data = snapshot.data();

    if (data == null) {
      throw StateError('Kullanıcı profili bulunamadı.');
    }

    final rawPreferences = data['searchPreferences'];

    if (rawPreferences == null) {
      return null;
    }

    return RoommateSearchPreferences.fromMap(
      Map<String, dynamic>.from(rawPreferences as Map),
    );
  }

  // Yaşam alışkanlıklarını kaydet
  Future<void> savePreferences(
      LifestylePreferences preferences,
      ) async {

    if (!preferences.isComplete) {
      throw ArgumentError('Tüm tercihler tamamlanmalıdır.');
    }

    final uid = _uid;

    final userRef =
    _firestore.collection('users').doc(uid);

    final profileRef =
    _firestore.collection('roommateProfiles').doc(uid);

    await _firestore.runTransaction((transaction) async {

      final profileSnapshot =
      await transaction.get(profileRef);

      transaction.update(userRef, {
        'preferences': preferences.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (profileSnapshot.exists) {
        transaction.update(profileRef, {
          'preferences': preferences.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  // YENİ: Konum ve bütçe tercihlerini kaydet
  Future<void> saveSearchPreferences(
      RoommateSearchPreferences preferences,
      ) async {

    final uid = _uid;

    final userRef =
    _firestore.collection('users').doc(uid);

    final profileRef =
    _firestore.collection('roommateProfiles').doc(uid);

    await _firestore.runTransaction((transaction) async {

      final profileSnapshot =
      await transaction.get(profileRef);

      // Özel kullanıcı profilini güncelle
      transaction.update(userRef, {
        'searchPreferences': preferences.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Kullanıcı eşleşmeye açıksa yayınlanan profili de güncelle
      if (profileSnapshot.exists) {
        transaction.update(profileRef, {
          'searchPreferences': preferences.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  // Kullanıcının eşleşmeye katılıp katılmadığını kontrol et
  Future<bool> isPublished() async {

    final snapshot = await _firestore
        .collection('roommateProfiles')
        .doc(_uid)
        .get();

    return snapshot.exists;
  }

  // Ev arkadaşı profilini yayınla
  Future<void> publishProfile() async {

    final uid = _uid;

    final userRef =
    _firestore.collection('users').doc(uid);

    final profileRef =
    _firestore.collection('roommateProfiles').doc(uid);

    await _firestore.runTransaction((transaction) async {

      final userSnapshot =
      await transaction.get(userRef);

      final data = userSnapshot.data();

      if (data == null) {
        throw StateError('Kullanıcı profili bulunamadı.');
      }

      final rawPreferences = data['preferences'];
      final rawSearchPreferences = data['searchPreferences'];

      if (rawPreferences is! Map<String, dynamic>) {
        throw StateError(
          'Önce yaşam alışkanlığı anketini tamamlayın.',
        );
      }

      final preferences =
      LifestylePreferences.fromMap(rawPreferences);

      if (!preferences.isComplete) {
        throw StateError(
          'Yaşam alışkanlığı tercihleri eksik.',
        );
      }

      // Arama tercihleri artık zorunlu
      if (rawSearchPreferences == null) {
        throw StateError(
          'Önce konum ve bütçe tercihlerini tamamlayın.',
        );
      }

      final searchPreferences =
      RoommateSearchPreferences.fromMap(
        Map<String, dynamic>.from(
          rawSearchPreferences as Map,
        ),
      );

      final firstName = data['firstName'];
      final lastName = data['lastName'];

      if (firstName is! String ||
          firstName.trim().isEmpty ||
          lastName is! String ||
          lastName.trim().isEmpty) {
        throw StateError('Kullanıcı adı veya soyadı bulunamadı.');
      }

      final displayName = '${firstName.trim()} ${lastName.trim()}';
      // Eşleşmeye açık profil
      transaction.set(profileRef, {
        'uid': uid,
        'displayName': displayName,
        'preferences': preferences.toMap(),
        'searchPreferences': searchPreferences.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Eşleşmeden ayrıl
  Future<void> unpublishProfile() async {

    await _firestore
        .collection('roommateProfiles')
        .doc(_uid)
        .delete();
  }

  // Eşleşmeye açık kullanıcıları getir
  Future<List<RoommateProfile>>
  getAvailableProfiles() async {

    final uid = _uid;

    final snapshot = await _firestore
        .collection('roommateProfiles')
        .get(const GetOptions(source: Source.server));

    final profiles = <RoommateProfile>[];

    for (final document in snapshot.docs) {

      // Kullanıcının kendisini listeleme
      if (document.id == uid) {
        continue;
      }

      try {
        final profile =
        RoommateProfile.fromMap(document.data());

        if (profile.uid != document.id) {
          continue;
        }

        if (!profile.preferences.isComplete) {
          continue;
        }

        // Konum ve bütçe tercihleri eksik olanları listeleme
        if (!profile.hasSearchPreferences) {
          continue;
        }

        profiles.add(profile);

      } catch (_) {
        // Geçersiz profil kayıtlarını atla
        continue;
      }
    }

    return profiles;
  }
}

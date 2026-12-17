import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PushDeviceService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  PushDeviceService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // Kullanıcının kayıtlı cihazlarına erişir.
  CollectionReference<Map<String, dynamic>> _devices(String userId) {
    return _firestore.collection('users').doc(userId).collection('pushDevices');
  }

  // Installation ID değerini doğrular.
  void _validateInstallationId(String installationId) {
    if (!RegExp(r'^[A-Za-z0-9_-]{22}$').hasMatch(installationId)) {
      throw ArgumentError('Geçersiz cihaz kimliği.');
    }
  }

  // Cihazı aktif kullanıcı hesabıyla eşleştirir.
  Future<void> registerDevice({required String installationId}) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Aktif kullanıcı bulunamadı.');
    }

    _validateInstallationId(installationId);

    await _devices(user.uid).doc(installationId).set({
      'installationId': installationId,
      'platform': 'android',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Kullanıcının cihaz bağlantısını kaldırır.
  Future<void> removeDevice({required String installationId}) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Aktif kullanıcı bulunamadı.');
    }

    _validateInstallationId(installationId);

    await _devices(user.uid).doc(installationId).delete();
  }
}

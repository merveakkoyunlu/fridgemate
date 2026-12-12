import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/roommate_request.dart';

class RoommateRequestService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Oturum açmış kullanıcının UID bilgisi
  String get _currentUserId {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Kullanıcı oturum açmamış.');
    }

    return user.uid;
  }

  // Tanışma istekleri koleksiyonu
  CollectionReference<Map<String, dynamic>> get _requests {
    return _firestore.collection('roommateRequests');
  }

  // Tanışma isteği gönderme
  Future<void> sendRequest({required String receiverId}) async {
    final senderId = _currentUserId;

    // Kullanıcı kendisine istek gönderemez.
    if (senderId == receiverId) {
      throw ArgumentError('Kendinize tanışma isteği gönderemezsiniz.');
    }

    // Gönderen kullanıcının profilini getir.
    final senderDocument = await _firestore
        .collection('roommateProfiles')
        .doc(senderId)
        .get(const GetOptions(source: Source.server));

    // Alıcı kullanıcının profilini getir.
    final receiverDocument = await _firestore
        .collection('roommateProfiles')
        .doc(receiverId)
        .get(const GetOptions(source: Source.server));

    final senderData = senderDocument.data();
    final receiverData = receiverDocument.data();

    if (senderData == null || receiverData == null) {
      throw StateError('Her iki kullanıcı da eşleşmeye açık olmalıdır.');
    }

    // Aynı yöndeki istekler için benzersiz belge kimliği.
    final requestId = '${senderId}_$receiverId';

    await _requests.doc(requestId).set({
      'senderId': senderId,
      'senderName': senderData['displayName'],

      'receiverId': receiverId,
      'receiverName': receiverData['displayName'],

      'status': 'pending',

      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Gelen tanışma isteklerini getirir.
  Future<List<RoommateRequest>> getIncomingRequests() async {
    final snapshot = await _requests
        .where('receiverId', isEqualTo: _currentUserId)
        .get(const GetOptions(source: Source.server));

    return _parseRequests(snapshot);
  }

  // Gönderilen tanışma isteklerini getirir.
  Future<List<RoommateRequest>> getOutgoingRequests() async {
    final snapshot = await _requests
        .where('senderId', isEqualTo: _currentUserId)
        .get(const GetOptions(source: Source.server));

    return _parseRequests(snapshot);
  }

  // Gelen tanışma isteklerini anlık dinler.
  Stream<List<RoommateRequest>> watchIncomingRequests() {
    return _requests
        .where('receiverId', isEqualTo: _currentUserId)
        .snapshots()
        .map(_parseRequests);
  }

  // Gönderilen tanışma isteklerini anlık dinler.
  Stream<List<RoommateRequest>> watchOutgoingRequests() {
    return _requests
        .where('senderId', isEqualTo: _currentUserId)
        .snapshots()
        .map(_parseRequests);
  }

  // Firestore verilerini modele dönüştürür.
  List<RoommateRequest> _parseRequests(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final requests = snapshot.docs.map(RoommateRequest.fromDocument).toList();

    // En yeni istekleri önce göster.
    requests.sort((a, b) {
      final first = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      final second = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

      return second.compareTo(first);
    });

    return requests;
  }

  // Gelen isteği kabul eder.
  Future<void> acceptRequest(String requestId) async {
    await _requests.doc(requestId).update({
      'status': 'accepted',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Gelen isteği reddeder.
  Future<void> rejectRequest(String requestId) async {
    await _requests.doc(requestId).update({
      'status': 'rejected',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Gönderilen bekleyen isteği iptal eder.
  Future<void> cancelRequest(String requestId) async {
    await _requests.doc(requestId).delete();
  }
}

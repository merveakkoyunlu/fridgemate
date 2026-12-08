
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/roommate_message.dart';
import '../models/roommate_request.dart';

class RoommateChatService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const int maxMessageLength = 1000;

  // Oturum açmış kullanıcının UID bilgisi
  String get currentUserId {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Oturum açılmamış.');
    }

    return user.uid;
  }

  // Kullanıcının sohbete katılma durumunu kontrol eder.
  void _validateRequest(RoommateRequest request) {
    final uid = currentUserId;

    if (request.status != RoommateRequestStatus.accepted) {
      throw StateError(
        'Tanışma isteği henüz kabul edilmemiş.',
      );
    }

    if (request.senderId != uid &&
        request.receiverId != uid) {
      throw StateError(
        'Bu sohbete erişim yetkiniz bulunmuyor.',
      );
    }
  }

  // İlgili tanışma isteğine ait mesaj koleksiyonu
  CollectionReference<Map<String, dynamic>>
  _messagesRef(String requestId) {
    return _firestore
        .collection('roommateRequests')
        .doc(requestId)
        .collection('messages');
  }

  // Mesaj gönderme
  Future<void> sendMessage({
    required RoommateRequest request,
    required String text,
  }) async {
    _validateRequest(request);

    final message = text.trim();

    if (message.isEmpty) {
      throw ArgumentError('Boş mesaj gönderilemez.');
    }

    if (message.length > maxMessageLength) {
      throw ArgumentError(
        'Mesaj en fazla 1000 karakter olabilir.',
      );
    }

    await _messagesRef(request.id).add({
      'senderId': currentUserId,
      'text': message,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Mesajları gerçek zamanlı olarak dinler.
  Stream<List<RoommateMessage>> watchMessages(
      RoommateRequest request,
      ) {
    _validateRequest(request);

    return _messagesRef(request.id)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
          .map(
            (document) =>
            RoommateMessage.fromDocument(document),
      )
          .toList(),
    );
  }

  // Karşı tarafın görünen adını getirir.
  String getOtherUserName(RoommateRequest request) {
    _validateRequest(request);

    return request.senderId == currentUserId
        ? request.receiverName
        : request.senderName;
  }

  // Karşı tarafın UID bilgisini getirir.
  String getOtherUserId(RoommateRequest request) {
    _validateRequest(request);

    return request.senderId == currentUserId
        ? request.receiverId
        : request.senderId;
  }
}

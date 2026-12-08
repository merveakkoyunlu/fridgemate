
import 'package:cloud_firestore/cloud_firestore.dart';

class RoommateMessage {
  final String id;
  final String senderId;
  final String text;
  final DateTime? createdAt;

  const RoommateMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.createdAt,
  });

  // Firestore belgesini mesaj nesnesine dönüştürür.
  factory RoommateMessage.fromDocument(
      DocumentSnapshot<Map<String, dynamic>> document,
      ) {
    final data = document.data();

    if (data == null) {
      throw StateError('Mesaj bulunamadı.');
    }

    final createdAt = data['createdAt'];

    return RoommateMessage(
      id: document.id,
      senderId: data['senderId'] as String,
      text: data['text'] as String,
      createdAt: createdAt is Timestamp
          ? createdAt.toDate()
          : null,
    );
  }

  // Mesajın mevcut kullanıcıya ait olup olmadığını kontrol eder.
  bool isSentBy(String userId) {
    return senderId == userId;
  }
}


import 'package:cloud_firestore/cloud_firestore.dart';

enum RoommateRequestStatus {
  pending,
  accepted,
  rejected,
}

class RoommateRequest {
  final String id;

  final String senderId;
  final String senderName;

  final String receiverId;
  final String receiverName;

  final RoommateRequestStatus status;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RoommateRequest({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.receiverId,
    required this.receiverName,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  // İsteğin Türkçe durum bilgisi
  String get statusLabel {
    switch (status) {
      case RoommateRequestStatus.pending:
        return 'Bekliyor';

      case RoommateRequestStatus.accepted:
        return 'Kabul Edildi';

      case RoommateRequestStatus.rejected:
        return 'Reddedildi';
    }
  }

  bool get isPending =>
      status == RoommateRequestStatus.pending;

  bool get isAccepted =>
      status == RoommateRequestStatus.accepted;

  bool get isRejected =>
      status == RoommateRequestStatus.rejected;

  // Firestore verisini Dart nesnesine dönüştürür.
  factory RoommateRequest.fromDocument(
      DocumentSnapshot<Map<String, dynamic>> document,
      ) {
    final data = document.data();

    if (data == null) {
      throw const FormatException(
        'Tanışma isteği bulunamadı.',
      );
    }

    return RoommateRequest(
      id: document.id,
      senderId: data['senderId'] as String,
      senderName: data['senderName'] as String,
      receiverId: data['receiverId'] as String,
      receiverName: data['receiverName'] as String,

      status: RoommateRequestStatus.values.byName(
        data['status'] as String,
      ),

      createdAt:
      (data['createdAt'] as Timestamp?)?.toDate(),

      updatedAt:
      (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

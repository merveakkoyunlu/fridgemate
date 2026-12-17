import 'package:cloud_firestore/cloud_firestore.dart';

enum SettlementStatus { pending, approved, rejected }

class SettlementModel {
  final String id;
  final String houseId;
  final String fromUserId;
  final String toUserId;
  final int amountKurus;
  final SettlementStatus status;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  static const int maxAmountKurus = 1000000000;

  SettlementModel({
    required String id,
    required String houseId,
    required String fromUserId,
    required String toUserId,
    required int amountKurus,
    this.status = SettlementStatus.pending,
    required this.createdAt,
    this.resolvedAt,
  }) : id = _validateId(id, 'id'),
       houseId = _validateId(houseId, 'houseId'),
       fromUserId = _validateId(fromUserId, 'fromUserId'),
       toUserId = _validateId(toUserId, 'toUserId'),
       amountKurus = _validateAmount(amountKurus) {
    if (this.fromUserId == this.toUserId) {
      throw const FormatException('Kullanıcı kendisine ödeme yapamaz.');
    }

    if (status == SettlementStatus.pending && resolvedAt != null) {
      throw const FormatException(
        'Bekleyen ödemenin sonuçlandırılma tarihi olamaz.',
      );
    }

    if (status != SettlementStatus.pending && resolvedAt == null) {
      throw const FormatException(
        'Sonuçlandırılan ödemenin işlem tarihi bulunmalıdır.',
      );
    }

    if (resolvedAt != null && resolvedAt!.isBefore(createdAt)) {
      throw const FormatException(
        'İşlem tarihi oluşturulma tarihinden önce olamaz.',
      );
    }
  }

  double get amountTl => amountKurus / 100;

  bool get isPending => status == SettlementStatus.pending;

  bool get isApproved => status == SettlementStatus.approved;

  bool get isRejected => status == SettlementStatus.rejected;

  String get statusLabel {
    return switch (status) {
      SettlementStatus.pending => 'Onay bekliyor',
      SettlementStatus.approved => 'Onaylandı',
      SettlementStatus.rejected => 'Reddedildi',
    };
  }

  bool involvesUser(String userId) {
    return fromUserId == userId || toUserId == userId;
  }

  bool isSender(String userId) {
    return fromUserId == userId;
  }

  bool isReceiver(String userId) {
    return toUserId == userId;
  }

  // Firestore verisini ödeme modeline dönüştürür.
  factory SettlementModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
    required String houseId,
  }) {
    return SettlementModel(
      id: id,
      houseId: houseId,
      fromUserId: _validateId(map['fromUserId'], 'fromUserId'),
      toUserId: _validateId(map['toUserId'], 'toUserId'),
      amountKurus: _validateAmount(map['amountKurus']),
      status: _parseStatus(map['status']),
      createdAt: _parseDateTime(map['createdAt'], 'createdAt'),
      resolvedAt: map['resolvedAt'] == null
          ? null
          : _parseDateTime(map['resolvedAt'], 'resolvedAt'),
    );
  }

  factory SettlementModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    return SettlementModel.fromDocumentData(
      documentId: document.id,
      houseId: houseId,
      data: document.exists ? document.data() : null,
    );
  }

  factory SettlementModel.fromDocumentData({
    required String documentId,
    required String houseId,
    required Map<String, dynamic>? data,
  }) {
    if (data == null) {
      throw FormatException('Ödeme belgesi bulunamadı: $documentId');
    }

    return SettlementModel.fromMap(data, id: documentId, houseId: houseId);
  }

  // Firebase'e kaydedilecek ödeme bilgilerini hazırlar.
  Map<String, dynamic> toMap() {
    return {
      'fromUserId': fromUserId,
      'toUserId': toUserId,
      'amountKurus': amountKurus,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'resolvedAt': resolvedAt == null ? null : Timestamp.fromDate(resolvedAt!),
    };
  }

  static String _validateId(Object? value, String fieldName) {
    if (value is! String ||
        value.trim().isEmpty ||
        value != value.trim() ||
        value.contains('/') ||
        value == '.' ||
        value == '..') {
      throw FormatException('Geçersiz ödeme kimlik alanı: $fieldName');
    }

    return value;
  }

  static int _validateAmount(Object? value) {
    if (value is! int || value <= 0 || value > maxAmountKurus) {
      throw const FormatException('Geçersiz ödeme tutarı.');
    }

    return value;
  }

  static SettlementStatus _parseStatus(Object? value) {
    for (final status in SettlementStatus.values) {
      if (status.name == value) {
        return status;
      }
    }

    throw const FormatException('Geçersiz ödeme durumu.');
  }

  static DateTime _parseDateTime(Object? value, String fieldName) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    throw FormatException('Geçersiz ödeme tarih alanı: $fieldName');
  }
}

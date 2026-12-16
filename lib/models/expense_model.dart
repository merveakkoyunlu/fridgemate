import 'package:cloud_firestore/cloud_firestore.dart';

class ExpenseModel {
  final String id;
  final String houseId;
  final String title;
  final int amountKurus;
  final String paidBy;
  final List<String> participantIds;
  final DateTime dueDate;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const int maxTitleLength = 100;
  static const int maxAmountKurus = 100000000;
  static const int maxParticipants = 8;

  ExpenseModel({
    required String id,
    required String houseId,
    required String title,
    required int amountKurus,
    required String paidBy,
    required List<String> participantIds,
    required this.dueDate,
    required String createdBy,
    required this.createdAt,
    required this.updatedAt,
  }) : id = _validateId(id, 'id'),
       houseId = _validateId(houseId, 'houseId'),
       title = _validateTitle(title),
       amountKurus = _validateAmount(amountKurus),
       paidBy = _validateId(paidBy, 'paidBy'),
       participantIds = List<String>.unmodifiable(
         _validateParticipants(participantIds),
       ),
       createdBy = _validateId(createdBy, 'createdBy') {
    if (updatedAt.isBefore(createdAt)) {
      throw const FormatException(
        'Güncelleme tarihi oluşturulma tarihinden önce olamaz.',
      );
    }
  }

  // Gider tutarının TL karşılığı.
  double get amountTl => amountKurus / 100;

  int get participantCount => participantIds.length;

  bool isParticipant(String userId) {
    return participantIds.contains(userId);
  }

  bool isPaidBy(String userId) {
    return paidBy == userId;
  }

  // Firestore verisini gider modeline dönüştürür.
  factory ExpenseModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
    required String houseId,
  }) {
    return ExpenseModel(
      id: id,
      houseId: houseId,
      title: _validateTitle(map['title']),
      amountKurus: _validateAmount(map['amountKurus']),
      paidBy: _validateId(map['paidBy'], 'paidBy'),
      participantIds: _validateParticipants(map['participantIds']),
      dueDate: _parseDateTime(map['dueDate'], 'dueDate'),
      createdBy: _validateId(map['createdBy'], 'createdBy'),
      createdAt: _parseDateTime(map['createdAt'], 'createdAt'),
      updatedAt: _parseDateTime(map['updatedAt'], 'updatedAt'),
    );
  }

  // Firestore belgesinden gider modeli oluşturur.
  factory ExpenseModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    return ExpenseModel.fromDocumentData(
      documentId: document.id,
      houseId: houseId,
      data: document.exists ? document.data() : null,
    );
  }

  factory ExpenseModel.fromDocumentData({
    required String documentId,
    required String houseId,
    required Map<String, dynamic>? data,
  }) {
    if (data == null) {
      throw FormatException('Gider belgesi bulunamadı: $documentId');
    }

    return ExpenseModel.fromMap(data, id: documentId, houseId: houseId);
  }

  // Firestore'a kaydedilecek alanları hazırlar.
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'amountKurus': amountKurus,
      'paidBy': paidBy,
      'participantIds': List<String>.from(participantIds),
      'dueDate': Timestamp.fromDate(dueDate),
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // Kimlik ve oluşturulma bilgileri korunarak kopya oluşturur.
  ExpenseModel copyWith({
    String? title,
    int? amountKurus,
    String? paidBy,
    List<String>? participantIds,
    DateTime? dueDate,
    DateTime? updatedAt,
  }) {
    return ExpenseModel(
      id: id,
      houseId: houseId,
      title: title ?? this.title,
      amountKurus: amountKurus ?? this.amountKurus,
      paidBy: paidBy ?? this.paidBy,
      participantIds: participantIds ?? this.participantIds,
      dueDate: dueDate ?? this.dueDate,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Belge ve kullanıcı kimliklerini doğrular.
  static String _validateId(Object? value, String fieldName) {
    if (value is! String ||
        value.trim().isEmpty ||
        value != value.trim() ||
        value.contains('/') ||
        value == '.' ||
        value == '..') {
      throw FormatException('Geçersiz gider kimlik alanı: $fieldName');
    }

    return value;
  }

  static String _validateTitle(Object? value) {
    if (value is! String ||
        value.trim().isEmpty ||
        value.trim().length > maxTitleLength) {
      throw const FormatException(
        'Gider adı 1 ile 100 karakter arasında olmalıdır.',
      );
    }

    return value.trim();
  }

  static int _validateAmount(Object? value) {
    if (value is! int || value <= 0 || value > maxAmountKurus) {
      throw const FormatException(
        'Gider tutarı geçerli ve pozitif bir değer olmalıdır.',
      );
    }

    return value;
  }

  // Katılımcıların geçerli ve benzersiz olmasını sağlar.
  static List<String> _validateParticipants(Object? value) {
    if (value is! List || value.isEmpty || value.length > maxParticipants) {
      throw const FormatException(
        'Gider için 1 ile 8 arasında katılımcı seçilmelidir.',
      );
    }

    final participants = <String>[];

    for (final participant in value) {
      participants.add(_validateId(participant, 'participantIds'));
    }

    if (participants.toSet().length != participants.length) {
      throw const FormatException(
        'Aynı kullanıcı birden fazla kez katılımcı olamaz.',
      );
    }

    participants.sort();

    return participants;
  }

  static DateTime _parseDateTime(Object? value, String fieldName) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    throw FormatException('Geçersiz gider tarih alanı: $fieldName');
  }
}

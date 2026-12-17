import 'package:cloud_firestore/cloud_firestore.dart';

enum ExpenseCategory { rent, bill, groceries, household, other }

enum BillType { electricity, water, naturalGas, internet, maintenance, other }

class ExpenseModel {
  final String id;
  final String houseId;
  final String title;
  final ExpenseCategory category;
  final BillType? billType;
  final int amountKurus;
  final String paidBy;
  final List<String> participantIds;
  final DateTime expenseDate;
  final DateTime? dueDate;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  static const int maxTitleLength = 100;
  static const int maxAmountKurus = 100000000;
  static const int maxParticipants = 8;

  static const Object _unset = Object();

  ExpenseModel({
    required String id,
    required String houseId,
    required String title,
    required this.category,
    this.billType,
    required int amountKurus,
    required String paidBy,
    required List<String> participantIds,
    required this.expenseDate,
    this.dueDate,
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

    if (category == ExpenseCategory.bill && billType == null) {
      throw const FormatException(
        'Fatura giderleri için fatura türü seçilmelidir.',
      );
    }

    if (category != ExpenseCategory.bill && billType != null) {
      throw const FormatException(
        'Fatura türü yalnızca fatura kategorisinde kullanılabilir.',
      );
    }
  }

  double get amountTl => amountKurus / 100;

  int get participantCount => participantIds.length;

  bool get isBill => category == ExpenseCategory.bill;

  bool isParticipant(String userId) {
    return participantIds.contains(userId);
  }

  bool isPaidBy(String userId) {
    return paidBy == userId;
  }

  // Gider kategorisinin Türkçe karşılığı.
  String get categoryLabel {
    switch (category) {
      case ExpenseCategory.rent:
        return 'Kira';
      case ExpenseCategory.bill:
        return 'Fatura';
      case ExpenseCategory.groceries:
        return 'Market';
      case ExpenseCategory.household:
        return 'Ev ihtiyaçları';
      case ExpenseCategory.other:
        return 'Diğer';
    }
  }

  // Fatura türünün Türkçe karşılığı.
  String? get billTypeLabel {
    switch (billType) {
      case BillType.electricity:
        return 'Elektrik';
      case BillType.water:
        return 'Su';
      case BillType.naturalGas:
        return 'Doğalgaz';
      case BillType.internet:
        return 'İnternet';
      case BillType.maintenance:
        return 'Aidat';
      case BillType.other:
        return 'Diğer';
      case null:
        return null;
    }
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
      category: _parseCategory(map['category']),
      billType: _parseBillType(map['billType']),
      amountKurus: _validateAmount(map['amountKurus']),
      paidBy: _validateId(map['paidBy'], 'paidBy'),
      participantIds: _validateParticipants(map['participantIds']),
      expenseDate: _parseDateTime(map['expenseDate'], 'expenseDate'),
      dueDate: map['dueDate'] == null
          ? null
          : _parseDateTime(map['dueDate'], 'dueDate'),
      createdBy: _validateId(map['createdBy'], 'createdBy'),
      createdAt: _parseDateTime(map['createdAt'], 'createdAt'),
      updatedAt: _parseDateTime(map['updatedAt'], 'updatedAt'),
    );
  }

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

  // Firestore'a kaydedilecek gider alanlarını hazırlar.
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'category': category.name,
      'billType': billType?.name,
      'amountKurus': amountKurus,
      'paidBy': paidBy,
      'participantIds': List<String>.from(participantIds),
      'expenseDate': Timestamp.fromDate(expenseDate),
      'dueDate': dueDate == null ? null : Timestamp.fromDate(dueDate!),
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // Kimlik ve oluşturulma bilgilerini koruyarak günceller.
  ExpenseModel copyWith({
    String? title,
    ExpenseCategory? category,
    BillType? billType,
    int? amountKurus,
    String? paidBy,
    List<String>? participantIds,
    DateTime? expenseDate,
    Object? dueDate = _unset,
    DateTime? updatedAt,
  }) {
    final nextCategory = category ?? this.category;

    final nextBillType =
        billType ??
        (nextCategory == ExpenseCategory.bill ? this.billType : null);

    return ExpenseModel(
      id: id,
      houseId: houseId,
      title: title ?? this.title,
      category: nextCategory,
      billType: nextBillType,
      amountKurus: amountKurus ?? this.amountKurus,
      paidBy: paidBy ?? this.paidBy,
      participantIds: participantIds ?? this.participantIds,
      expenseDate: expenseDate ?? this.expenseDate,
      dueDate: identical(dueDate, _unset) ? this.dueDate : dueDate as DateTime?,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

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

  static ExpenseCategory _parseCategory(Object? value) {
    for (final category in ExpenseCategory.values) {
      if (category.name == value) {
        return category;
      }
    }

    throw const FormatException('Geçersiz gider kategorisi.');
  }

  static BillType? _parseBillType(Object? value) {
    if (value == null) {
      return null;
    }

    for (final billType in BillType.values) {
      if (billType.name == value) {
        return billType;
      }
    }

    throw const FormatException('Geçersiz fatura türü.');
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

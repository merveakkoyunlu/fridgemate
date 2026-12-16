import 'package:cloud_firestore/cloud_firestore.dart';

class MonthlyBudgetModel {
  static const int maxAmountKurus = 1000000000;

  final String houseId;
  final int year;
  final int month;
  final int amountKurus;
  final String updatedBy;
  final DateTime updatedAt;

  MonthlyBudgetModel({
    required String houseId,
    required this.year,
    required this.month,
    required this.amountKurus,
    required String updatedBy,
    required this.updatedAt,
  }) : houseId = _validateId(houseId),
       updatedBy = _validateId(updatedBy) {
    if (year < 1 || year > 9999) {
      throw const FormatException('Geçersiz bütçe yılı.');
    }

    if (month < 1 || month > 12) {
      throw const FormatException('Geçersiz bütçe ayı.');
    }

    if (amountKurus <= 0 || amountKurus > maxAmountKurus) {
      throw const FormatException(
        'Bütçe tutarı geçerli sınırlar içerisinde olmalıdır.',
      );
    }
  }

  String get id => documentId(year, month);

  double get amountTl => amountKurus / 100;

  // Her ay için benzersiz belge kimliği oluşturur.
  static String documentId(int year, int month) {
    if (year < 1 || year > 9999 || month < 1 || month > 12) {
      throw const FormatException('Geçersiz bütçe dönemi.');
    }

    final yearText = year.toString().padLeft(4, '0');
    final monthText = month.toString().padLeft(2, '0');

    return '$yearText-$monthText';
  }

  static String _validateId(String value) {
    if (value.trim().isEmpty ||
        value != value.trim() ||
        value.contains('/') ||
        value == '.' ||
        value == '..') {
      throw const FormatException('Geçersiz belge kimliği.');
    }

    return value;
  }

  static DateTime _parseDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    throw const FormatException('Geçersiz bütçe güncelleme tarihi.');
  }

  factory MonthlyBudgetModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
    required String houseId,
  }) {
    final year = map['year'];
    final month = map['month'];
    final amountKurus = map['amountKurus'];
    final updatedBy = map['updatedBy'];

    if (year is! int ||
        month is! int ||
        amountKurus is! int ||
        updatedBy is! String) {
      throw const FormatException('Bütçe kaydında geçersiz veri bulunuyor.');
    }

    final budget = MonthlyBudgetModel(
      houseId: houseId,
      year: year,
      month: month,
      amountKurus: amountKurus,
      updatedBy: updatedBy,
      updatedAt: _parseDateTime(map['updatedAt']),
    );

    if (budget.id != id) {
      throw const FormatException(
        'Bütçe belge kimliği dönem bilgisiyle uyuşmuyor.',
      );
    }

    return budget;
  }

  factory MonthlyBudgetModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    final data = document.data();

    if (data == null) {
      throw const FormatException('Bütçe kaydı bulunamadı.');
    }

    return MonthlyBudgetModel.fromMap(data, id: document.id, houseId: houseId);
  }

  Map<String, dynamic> toMap() {
    return {
      'year': year,
      'month': month,
      'amountKurus': amountKurus,
      'updatedBy': updatedBy,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

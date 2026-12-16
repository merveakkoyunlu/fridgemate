import 'package:cloud_firestore/cloud_firestore.dart';

import 'expense_model.dart';

enum UpcomingBillStatus { overdue, dueToday, dueSoon, upcoming }

class UpcomingBillModel {
  static const int reminderDays = 3;

  final String id;
  final String houseId;
  final String title;
  final BillType billType;
  final int amountKurus;
  final List<String> participantIds;
  final DateTime dueDate;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  UpcomingBillModel({
    required String id,
    required String houseId,
    required String title,
    required this.billType,
    required this.amountKurus,
    required List<String> participantIds,
    required DateTime dueDate,
    required String createdBy,
    required this.createdAt,
    required this.updatedAt,
  }) : id = _validateId(id),
       houseId = _validateId(houseId),
       title = _validateTitle(title),
       participantIds = _validateParticipants(participantIds),
       dueDate = _calendarDate(dueDate),
       createdBy = _validateId(createdBy) {
    if (amountKurus <= 0 || amountKurus > ExpenseModel.maxAmountKurus) {
      throw const FormatException(
        'Fatura tutarı geçerli sınırlar içerisinde olmalıdır.',
      );
    }

    if (updatedAt.isBefore(createdAt)) {
      throw const FormatException(
        'Güncelleme tarihi oluşturulma tarihinden önce olamaz.',
      );
    }
  }

  double get amountTl => amountKurus / 100;

  int get participantCount => participantIds.length;

  String get billTypeLabel {
    return switch (billType) {
      BillType.electricity => 'Elektrik',
      BillType.water => 'Su',
      BillType.naturalGas => 'Doğalgaz',
      BillType.internet => 'İnternet',
      BillType.maintenance => 'Aidat ve bakım',
      BillType.other => 'Diğer',
    };
  }

  bool isParticipant(String userId) {
    return participantIds.contains(userId);
  }

  // Son ödeme tarihine kalan takvim gününü hesaplar.
  int daysUntilDue(DateTime now) {
    final today = _calendarDate(now.toLocal());

    return dueDate.difference(today).inDays;
  }

  UpcomingBillStatus statusAt(DateTime now) {
    final days = daysUntilDue(now);

    if (days < 0) {
      return UpcomingBillStatus.overdue;
    }

    if (days == 0) {
      return UpcomingBillStatus.dueToday;
    }

    if (days <= reminderDays) {
      return UpcomingBillStatus.dueSoon;
    }

    return UpcomingBillStatus.upcoming;
  }

  String statusLabelAt(DateTime now) {
    final days = daysUntilDue(now);

    if (days < 0) {
      return '${days.abs()} gün gecikmiş';
    }

    if (days == 0) {
      return 'Son ödeme günü';
    }

    return '$days gün kaldı';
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

  static String _validateTitle(String value) {
    final title = value.trim();

    if (title.isEmpty || title.length > ExpenseModel.maxTitleLength) {
      throw const FormatException('Geçersiz fatura başlığı.');
    }

    return title;
  }

  static List<String> _validateParticipants(List<String> participants) {
    if (participants.isEmpty ||
        participants.length > ExpenseModel.maxParticipants) {
      throw const FormatException('Geçersiz katılımcı sayısı.');
    }

    final uniqueIds = <String>{};

    for (final participant in participants) {
      final id = _validateId(participant);

      if (!uniqueIds.add(id)) {
        throw const FormatException(
          'Aynı katılımcı birden fazla kez eklenemez.',
        );
      }
    }

    final sortedIds = uniqueIds.toList()..sort();

    return List<String>.unmodifiable(sortedIds);
  }

  // Fatura tarihi saatten bağımsız bir takvim günüdür.
  static DateTime _calendarDate(DateTime date) {
    if (date.year < 1 || date.year > 9999) {
      throw const FormatException('Geçersiz fatura tarihi.');
    }

    return DateTime.utc(date.year, date.month, date.day);
  }

  static DateTime _parseDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    throw const FormatException('Geçersiz tarih bilgisi.');
  }

  static DateTime _parseDueDate(Object? value) {
    final date = _parseDateTime(value).toUtc();
    final normalized = _calendarDate(date);

    if (!date.isAtSameMomentAs(normalized)) {
      throw const FormatException(
        'Son ödeme tarihi geçersiz biçimde kaydedilmiş.',
      );
    }

    return normalized;
  }

  factory UpcomingBillModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
    required String houseId,
  }) {
    final title = map['title'];
    final type = map['billType'];
    final amount = map['amountKurus'];
    final participants = map['participantIds'];
    final createdBy = map['createdBy'];

    if (title is! String ||
        type is! String ||
        amount is! int ||
        participants is! List ||
        participants.any((value) => value is! String) ||
        createdBy is! String) {
      throw const FormatException('Fatura kaydında geçersiz veri bulunuyor.');
    }

    final BillType billType;

    try {
      billType = BillType.values.byName(type);
    } on ArgumentError {
      throw const FormatException('Geçersiz fatura türü.');
    }

    return UpcomingBillModel(
      id: id,
      houseId: houseId,
      title: title,
      billType: billType,
      amountKurus: amount,
      participantIds: List<String>.from(participants),
      dueDate: _parseDueDate(map['dueDate']),
      createdBy: createdBy,
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }

  factory UpcomingBillModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    final data = document.data();

    if (data == null) {
      throw const FormatException('Fatura kaydı bulunamadı.');
    }

    return UpcomingBillModel.fromMap(data, id: document.id, houseId: houseId);
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'billType': billType.name,
      'amountKurus': amountKurus,
      'participantIds': List<String>.from(participantIds),
      'dueDate': Timestamp.fromDate(dueDate),
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}

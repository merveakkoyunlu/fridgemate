import 'package:cloud_firestore/cloud_firestore.dart';

import 'expense_model.dart';
import 'upcoming_bill_model.dart';

class RecurringBillModel {
  final UpcomingBillModel _bill;

  final int dueDay;
  final int startYear;
  final int startMonth;
  final bool isActive;

  RecurringBillModel({
    required String id,
    required String houseId,
    required String title,
    required BillType billType,
    required int amountKurus,
    required List<String> participantIds,
    required this.dueDay,
    required this.startYear,
    required this.startMonth,
    required String createdBy,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.isActive = true,
  }) : _bill = UpcomingBillModel(
         id: id,
         houseId: houseId,
         title: title,
         billType: billType,
         amountKurus: amountKurus,
         participantIds: participantIds,
         dueDate: DateTime.utc(2000, 1, 1),
         createdBy: createdBy,
         createdAt: createdAt,
         updatedAt: updatedAt,
       ) {
    if (dueDay < 1 || dueDay > 31) {
      throw const FormatException('Ödeme günü 1 ile 31 arasında olmalıdır.');
    }

    _validatePeriod(startYear, startMonth);
  }

  String get id => _bill.id;

  String get houseId => _bill.houseId;

  String get title => _bill.title;

  BillType get billType => _bill.billType;

  String get billTypeLabel => _bill.billTypeLabel;

  int get amountKurus => _bill.amountKurus;

  double get amountTl => _bill.amountTl;

  List<String> get participantIds => _bill.participantIds;

  int get participantCount => _bill.participantCount;

  String get createdBy => _bill.createdBy;

  DateTime get createdAt => _bill.createdAt;

  DateTime get updatedAt => _bill.updatedAt;

  static void _validatePeriod(int year, int month) {
    if (year < 1 || year > 9999 || month < 1 || month > 12) {
      throw const FormatException('Geçersiz fatura dönemi.');
    }
  }

  // Şablonun ilgili ayda geçerli olup olmadığını belirler.
  bool appliesToMonth(int year, int month) {
    _validatePeriod(year, month);

    if (!isActive) {
      return false;
    }

    final selectedPeriod = year * 12 + month;

    final startPeriod = startYear * 12 + startMonth;

    return selectedPeriod >= startPeriod;
  }

  // Ayın gün sayısına göre ödeme tarihini hesaplar.
  DateTime dueDateForMonth(int year, int month) {
    _validatePeriod(year, month);

    final lastDay = DateTime.utc(year, month + 1, 0).day;

    final day = dueDay > lastDay ? lastDay : dueDay;

    return DateTime.utc(year, month, day);
  }

  // Aynı şablon ve ay için sabit dönem kimliği üretir.
  String occurrenceId(int year, int month) {
    _validatePeriod(year, month);

    final yearText = year.toString().padLeft(4, '0');
    final monthText = month.toString().padLeft(2, '0');

    return 'rec_${id}_$yearText-$monthText';
  }

  // Şablondan ödenmemiş fatura kaydı oluşturur.
  UpcomingBillModel createPendingBill({
    required int year,
    required int month,
    required String generatingUserId,
    required DateTime now,
  }) {
    if (!appliesToMonth(year, month)) {
      throw const FormatException('Şablon seçilen dönem için aktif değil.');
    }

    return UpcomingBillModel(
      id: occurrenceId(year, month),
      houseId: houseId,
      title: title,
      billType: billType,
      amountKurus: amountKurus,
      participantIds: participantIds,
      dueDate: dueDateForMonth(year, month),
      createdBy: generatingUserId,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory RecurringBillModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
    required String houseId,
  }) {
    final dueDay = map['dueDay'];
    final startYear = map['startYear'];
    final startMonth = map['startMonth'];
    final isActive = map['isActive'];

    if (dueDay is! int ||
        startYear is! int ||
        startMonth is! int ||
        isActive is! bool) {
      throw const FormatException('Tekrarlanan fatura verileri geçersiz.');
    }

    final bill = UpcomingBillModel.fromMap(
      {...map, 'dueDate': Timestamp.fromDate(DateTime.utc(2000, 1, 1))},
      id: id,
      houseId: houseId,
    );

    return RecurringBillModel(
      id: id,
      houseId: houseId,
      title: bill.title,
      billType: bill.billType,
      amountKurus: bill.amountKurus,
      participantIds: bill.participantIds,
      dueDay: dueDay,
      startYear: startYear,
      startMonth: startMonth,
      createdBy: bill.createdBy,
      createdAt: bill.createdAt,
      updatedAt: bill.updatedAt,
      isActive: isActive,
    );
  }

  factory RecurringBillModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    final data = document.data();

    if (data == null) {
      throw const FormatException('Tekrarlanan fatura şablonu bulunamadı.');
    }

    return RecurringBillModel.fromMap(data, id: document.id, houseId: houseId);
  }

  Map<String, dynamic> toMap() {
    final data = _bill.toMap();

    data.remove('dueDate');

    data['dueDay'] = dueDay;
    data['startYear'] = startYear;
    data['startMonth'] = startMonth;
    data['isActive'] = isActive;

    return data;
  }
}

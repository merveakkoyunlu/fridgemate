import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/models/recurring_bill_model.dart';

RecurringBillModel createTemplate({
  String id = 'template001',
  int dueDay = 20,
  int amount = 80000,
  int startYear = 2026,
  int startMonth = 12,
  bool isActive = true,
  List<String> participants = const ['userA', 'userB'],
}) {
  final now = DateTime.utc(2026, 12, 16);

  return RecurringBillModel(
    id: id,
    houseId: 'house001',
    title: 'İnternet faturası',
    billType: BillType.internet,
    amountKurus: amount,
    participantIds: participants,
    dueDay: dueDay,
    startYear: startYear,
    startMonth: startMonth,
    createdBy: 'userA',
    createdAt: now,
    updatedAt: now,
    isActive: isActive,
  );
}

void main() {
  group('Tekrarlanan fatura modeli', () {
    test('Gecerli sablon olusturulur', () {
      final template = createTemplate();

      expect(template.id, 'template001');
      expect(template.amountTl, 800);
      expect(template.dueDay, 20);
      expect(template.participantCount, 2);
      expect(template.isActive, isTrue);
      expect(template.billType, BillType.internet);
    });

    test('Normal aylarda odeme gunu korunur', () {
      final template = createTemplate();

      expect(template.dueDateForMonth(2027, 1), DateTime.utc(2027, 1, 20));
    });

    test('Otuz gunluk aylarda tarih duzeltilir', () {
      final template = createTemplate(dueDay: 31);

      expect(template.dueDateForMonth(2027, 4), DateTime.utc(2027, 4, 30));
    });

    test('Subat ayinda son gecerli gun kullanilir', () {
      final template = createTemplate(dueDay: 31);

      expect(template.dueDateForMonth(2027, 2), DateTime.utc(2027, 2, 28));
    });

    test('Artik yilda subat 29 gun olarak hesaplanir', () {
      final template = createTemplate(dueDay: 31);

      expect(template.dueDateForMonth(2028, 2), DateTime.utc(2028, 2, 29));
    });

    test('Baslangic doneminden once fatura olusturulmaz', () {
      final template = createTemplate();

      expect(template.appliesToMonth(2026, 11), isFalse);

      expect(template.appliesToMonth(2026, 12), isTrue);

      expect(template.appliesToMonth(2027, 1), isTrue);
    });

    test('Pasif sablon yeni fatura olusturmaz', () {
      final template = createTemplate(isActive: false);

      expect(template.appliesToMonth(2027, 1), isFalse);

      expect(
        () => template.createPendingBill(
          year: 2027,
          month: 1,
          generatingUserId: 'userB',
          now: DateTime.utc(2027, 1, 1),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Ayni donem icin sabit kimlik uretilir', () {
      final template = createTemplate();

      expect(template.occurrenceId(2027, 1), 'rec_template001_2027-01');

      expect(template.occurrenceId(2027, 1), template.occurrenceId(2027, 1));

      expect(
        template.occurrenceId(2027, 1),
        isNot(template.occurrenceId(2027, 2)),
      );
    });

    test('Sablondan bekleyen fatura olusturulur', () {
      final template = createTemplate();

      final bill = template.createPendingBill(
        year: 2027,
        month: 1,
        generatingUserId: 'userB',
        now: DateTime.utc(2027, 1, 1),
      );

      expect(bill.id, 'rec_template001_2027-01');
      expect(bill.houseId, template.houseId);
      expect(bill.title, template.title);
      expect(bill.amountKurus, template.amountKurus);
      expect(bill.billType, template.billType);
      expect(bill.participantIds, template.participantIds);
      expect(bill.createdBy, 'userB');

      expect(bill.dueDate, DateTime.utc(2027, 1, 20));
    });

    test('Gecersiz odeme gunleri reddedilir', () {
      expect(() => createTemplate(dueDay: 0), throwsA(isA<FormatException>()));

      expect(() => createTemplate(dueDay: 32), throwsA(isA<FormatException>()));
    });

    test('Gecersiz tutar ve donem reddedilir', () {
      expect(() => createTemplate(amount: 0), throwsA(isA<FormatException>()));

      expect(
        () => createTemplate(startMonth: 13),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => createTemplate(startYear: 0),
        throwsA(isA<FormatException>()),
      );
    });

    test('Firestore veri donusumu dogru calisir', () {
      final original = createTemplate(dueDay: 31, isActive: false);

      final map = original.toMap();

      expect(map.containsKey('dueDate'), isFalse);

      final restored = RecurringBillModel.fromMap(
        map,
        id: original.id,
        houseId: original.houseId,
      );

      expect(restored.title, original.title);
      expect(restored.amountKurus, original.amountKurus);
      expect(restored.billType, original.billType);
      expect(restored.participantIds, original.participantIds);
      expect(restored.dueDay, original.dueDay);
      expect(restored.startYear, original.startYear);
      expect(restored.startMonth, original.startMonth);
      expect(restored.isActive, isFalse);
    });
  });
}

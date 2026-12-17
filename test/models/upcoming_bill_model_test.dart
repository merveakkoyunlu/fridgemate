import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/models/upcoming_bill_model.dart';

UpcomingBillModel createBill({
  String id = 'bill001',
  String houseId = 'house001',
  String title = 'Elektrik faturasi',
  BillType billType = BillType.electricity,
  int amount = 75000,
  List<String> participants = const ['userA', 'userB', 'userC'],
  DateTime? dueDate,
  DateTime? updatedAt,
}) {
  final createdAt = DateTime.utc(2026, 12, 1);

  return UpcomingBillModel(
    id: id,
    houseId: houseId,
    title: title,
    billType: billType,
    amountKurus: amount,
    participantIds: participants,
    dueDate: dueDate ?? DateTime(2026, 12, 20),
    createdBy: 'userA',
    createdAt: createdAt,
    updatedAt: updatedAt ?? createdAt,
  );
}

void main() {
  group('Yaklasan fatura veri modeli', () {
    test('Gecerli fatura olusturulur', () {
      final bill = createBill();

      expect(bill.id, 'bill001');
      expect(bill.houseId, 'house001');
      expect(bill.amountKurus, 75000);
      expect(bill.amountTl, 750);
      expect(bill.participantCount, 3);
      expect(bill.billTypeLabel, 'Elektrik');

      expect(bill.isParticipant('userA'), isTrue);
      expect(bill.isParticipant('unknown'), isFalse);
    });

    test('Gecikmis fatura dogru belirlenir', () {
      final bill = createBill();

      final now = DateTime(2026, 12, 23, 18);

      expect(bill.daysUntilDue(now), -3);

      expect(bill.statusAt(now), UpcomingBillStatus.overdue);

      expect(bill.statusLabelAt(now), '3 gün gecikmiş');
    });

    test('Son odeme gunu dogru belirlenir', () {
      final bill = createBill();

      final now = DateTime(2026, 12, 20, 23, 59);

      expect(bill.daysUntilDue(now), 0);

      expect(bill.statusAt(now), UpcomingBillStatus.dueToday);

      expect(bill.statusLabelAt(now), 'Son ödeme günü');
    });

    test('Uc gun kala hatirlatma durumu olusur', () {
      final bill = createBill();

      final now = DateTime(2026, 12, 17);

      expect(bill.daysUntilDue(now), 3);

      expect(bill.statusAt(now), UpcomingBillStatus.dueSoon);

      expect(bill.statusLabelAt(now), '3 gün kaldı');
    });

    test('Dort gun kala normal durum korunur', () {
      final bill = createBill();

      final now = DateTime(2026, 12, 16);

      expect(bill.daysUntilDue(now), 4);

      expect(bill.statusAt(now), UpcomingBillStatus.upcoming);
    });

    test('Yil gecisinde kalan gun dogru hesaplanir', () {
      final bill = createBill(dueDate: DateTime(2027, 1, 2));

      expect(bill.daysUntilDue(DateTime(2026, 12, 31, 23, 59)), 2);
    });

    test('Gecersiz fatura tutarlari reddedilir', () {
      expect(() => createBill(amount: 0), throwsA(isA<FormatException>()));

      expect(() => createBill(amount: -100), throwsA(isA<FormatException>()));

      expect(
        () => createBill(amount: ExpenseModel.maxAmountKurus + 1),
        throwsA(isA<FormatException>()),
      );
    });

    test('Gecersiz fatura basligi reddedilir', () {
      expect(() => createBill(title: '   '), throwsA(isA<FormatException>()));

      expect(
        () => createBill(
          title: List.filled(ExpenseModel.maxTitleLength + 1, 'a').join(),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Bos ve tekrar eden katilimcilar reddedilir', () {
      expect(
        () => createBill(participants: []),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => createBill(participants: ['userA', 'userA']),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => createBill(participants: ['userA', '']),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => createBill(
          participants: List.generate(
            ExpenseModel.maxParticipants + 1,
            (index) => 'user$index',
          ),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Katilimcilar sirali ve degistirilemez', () {
      final bill = createBill(participants: ['userC', 'userA', 'userB']);

      expect(bill.participantIds, ['userA', 'userB', 'userC']);

      expect(() => bill.participantIds.add('userD'), throwsUnsupportedError);
    });

    test('Firestore veri donusumu dogru calisir', () {
      final original = createBill();

      final restored = UpcomingBillModel.fromMap(
        original.toMap(),
        id: original.id,
        houseId: original.houseId,
      );

      expect(restored.title, original.title);
      expect(restored.billType, original.billType);
      expect(restored.amountKurus, original.amountKurus);

      expect(restored.participantIds, original.participantIds);

      expect(restored.dueDate.isAtSameMomentAs(original.dueDate), isTrue);

      expect(restored.createdBy, original.createdBy);
    });

    test('Gecersiz fatura turu reddedilir', () {
      final bill = createBill();

      final data = bill.toMap();

      data['billType'] = 'invalidType';

      expect(
        () =>
            UpcomingBillModel.fromMap(data, id: bill.id, houseId: bill.houseId),
        throwsA(isA<FormatException>()),
      );
    });

    test('Gecersiz guncelleme tarihi reddedilir', () {
      expect(
        () => createBill(updatedAt: DateTime.utc(2026, 11, 30)),
        throwsA(isA<FormatException>()),
      );
    });

    test('Gecersiz belge kimligi reddedilir', () {
      expect(() => createBill(id: ''), throwsA(isA<FormatException>()));

      expect(
        () => createBill(houseId: 'house/001'),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

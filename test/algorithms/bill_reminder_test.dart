import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/bill_reminder.dart';
import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/models/upcoming_bill_model.dart';

UpcomingBillModel createBill({
  String id = 'bill001',
  DateTime? dueDate,
  List<String> participants = const ['userA', 'userB'],
}) {
  return UpcomingBillModel(
    id: id,
    houseId: 'house001',
    title: 'Elektrik faturası',
    billType: BillType.electricity,
    amountKurus: 75000,
    participantIds: participants,
    dueDate: dueDate ?? DateTime(2026, 12, 20),
    createdBy: 'userA',
    createdAt: DateTime.utc(2026, 12, 1),
    updatedAt: DateTime.utc(2026, 12, 1),
  );
}

List<BillReminder> generateReminders({
  required DateTime now,
  List<UpcomingBillModel>? bills,
  String userId = 'userA',
}) {
  return BillReminderCalculator.generate(
    currentUserId: userId,
    bills: bills ?? [createBill()],
    now: now,
  );
}

void main() {
  group('Fatura hatirlatma algoritmasi', () {
    test('Dort gun kala bildirim olusmaz', () {
      final reminders = generateReminders(now: DateTime(2026, 12, 16));

      expect(reminders, isEmpty);
    });

    test('Uc gun kala bildirim olusur', () {
      final reminders = generateReminders(now: DateTime(2026, 12, 17));

      expect(reminders, hasLength(1));

      expect(reminders.single.status, UpcomingBillStatus.dueSoon);

      expect(reminders.single.title, 'Fatura ödeme tarihi yaklaşıyor');

      expect(reminders.single.triggeredAt, DateTime(2026, 12, 17));
    });

    test('Son odeme gununde bildirim olusur', () {
      final reminders = generateReminders(now: DateTime(2026, 12, 20));

      expect(reminders, hasLength(1));

      expect(reminders.single.status, UpcomingBillStatus.dueToday);

      expect(reminders.single.title, 'Bugün son ödeme günü');
    });

    test('Gecikmis fatura bildirimi olusur', () {
      final reminders = generateReminders(now: DateTime(2026, 12, 23));

      expect(reminders, hasLength(1));

      expect(reminders.single.status, UpcomingBillStatus.overdue);

      expect(reminders.single.message, 'Elektrik faturası: 3 gün gecikmiş.');
    });

    test('Katilimci olmayan uyeye bildirim verilmez', () {
      final reminders = generateReminders(
        now: DateTime(2026, 12, 18),
        userId: 'userC',
      );

      expect(reminders, isEmpty);
    });

    test('Bos fatura listesinde bildirim olusmaz', () {
      final reminders = generateReminders(
        now: DateTime(2026, 12, 18),
        bills: [],
      );

      expect(reminders, isEmpty);
    });

    test('Ayni asamadaki bildirim kimligi degismez', () {
      final first = generateReminders(now: DateTime(2026, 12, 17));

      final second = generateReminders(now: DateTime(2026, 12, 19));

      expect(first.single.id, second.single.id);
    });

    test('Fatura durumu degisince yeni kimlik olusur', () {
      final first = generateReminders(now: DateTime(2026, 12, 19));

      final second = generateReminders(now: DateTime(2026, 12, 20));

      final third = generateReminders(now: DateTime(2026, 12, 21));

      expect(first.single.id, isNot(second.single.id));
      expect(second.single.id, isNot(third.single.id));
    });

    test('Tekrarlanan faturalar ayni bildirimi uretmez', () {
      final bill = createBill();

      final reminders = generateReminders(
        now: DateTime(2026, 12, 18),
        bills: [bill, bill],
      );

      expect(reminders, hasLength(1));
    });

    test('Bildirimler son odeme tarihine gore siralanir', () {
      final reminders = generateReminders(
        now: DateTime(2026, 12, 20),
        bills: [
          createBill(id: 'bill002', dueDate: DateTime(2026, 12, 22)),
          createBill(id: 'bill001', dueDate: DateTime(2026, 12, 18)),
        ],
      );

      expect(reminders, hasLength(2));
      expect(reminders.first.bill.id, 'bill001');
      expect(reminders.last.bill.id, 'bill002');
    });

    test('Sonuc listesi degistirilemez', () {
      final reminders = generateReminders(now: DateTime(2026, 12, 18));

      expect(() => reminders.clear(), throwsUnsupportedError);
    });

    test('Bos kullanici kimligi reddedilir', () {
      expect(
        () => generateReminders(now: DateTime(2026, 12, 18), userId: ''),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

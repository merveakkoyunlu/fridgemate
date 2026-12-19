import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/expense_reminder.dart';
import 'package:fridgemate/models/expense_model.dart';

ExpenseModel createExpense({
  String id = 'expense001',
  String houseId = 'house001',
  DateTime? dueDate,
  List<String> participantIds = const ['user001', 'user002'],
}) {
  return ExpenseModel(
    id: id,
    houseId: houseId,
    title: 'Ev gideri',
    category: ExpenseCategory.household,
    amountKurus: 150000,
    paidBy: 'user001',
    participantIds: participantIds,
    expenseDate: DateTime(2026, 12, 10),
    dueDate: dueDate,
    createdBy: 'user001',
    createdAt: DateTime(2026, 12, 10),
    updatedAt: DateTime(2026, 12, 10),
  );
}

void main() {
  final now = DateTime(2026, 12, 19, 14);

  List<ExpenseReminder> generate(
    List<ExpenseModel> expenses, {
    String userId = 'user001',
    DateTime? date,
  }) {
    return ExpenseReminderCalculator.generate(
      currentUserId: userId,
      expenses: expenses,
      now: date ?? now,
    );
  }

  group('ExpenseReminderCalculator', () {
    test('Bos gider listesi bildirim olusturmaz', () {
      expect(generate([]), isEmpty);
    });

    test('Son odeme tarihi olmayan gider bildirim olusturmaz', () {
      expect(generate([createExpense()]), isEmpty);
    });

    test('Dort gun sonraki gider bildirim olusturmaz', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 23));

      expect(generate([expense]), isEmpty);
    });

    test('Uc gun kalan gider hatirlatma olusturur', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 22));

      final result = generate([expense]);

      expect(result, hasLength(1));
      expect(result.single.status, ExpenseReminderStatus.dueSoon);
      expect(result.single.message, contains('3 gün'));
    });

    test('Bir gun kalan gider hatirlatma olusturur', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 20));

      final result = generate([expense]);

      expect(result, hasLength(1));
      expect(result.single.status, ExpenseReminderStatus.dueSoon);
    });

    test('Bugun son odeme gunu bildirimi olusturulur', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 19));

      final result = generate([expense]);

      expect(result, hasLength(1));
      expect(result.single.status, ExpenseReminderStatus.dueToday);
    });

    test('Son odeme tarihi gecen gider bildirim olusturur', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 18));

      final result = generate([expense]);

      expect(result, hasLength(1));
      expect(result.single.status, ExpenseReminderStatus.overdue);
      expect(result.single.title, 'Giderin son ödeme tarihi geçti');
    });

    test('Katilimci olmayan kullanici bildirim almaz', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 18));

      expect(generate([expense], userId: 'user003'), isEmpty);
    });

    test('Diger katilimci da bildirim alir', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 18));

      expect(generate([expense], userId: 'user002'), hasLength(1));
    });

    test('Odenerek gidere aktarilan fatura bildirim olusturmaz', () {
      final expense = createExpense(
        id: 'bill_invoice001',
        dueDate: DateTime(2026, 12, 18),
      );

      expect(generate([expense]), isEmpty);
    });

    test('Ayni gider icin tekrarli bildirim olusturulmaz', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 18));

      expect(generate([expense, expense]), hasLength(1));
    });

    test('Bildirim kimligi ayni asamada sabit kalir', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 22));

      final first = generate([expense]).single;

      final second = generate([expense], date: DateTime(2026, 12, 20)).single;

      expect(first.id, second.id);
    });

    test('Bildirim durumu degisince kimlik degisir', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 19));

      final first = generate([expense]).single;

      final second = generate([expense], date: DateTime(2026, 12, 20)).single;

      expect(first.id, isNot(second.id));
    });

    test('Son odeme tarihi degisince kimlik degisir', () {
      final first = createExpense(dueDate: DateTime(2026, 12, 17));

      final second = createExpense(dueDate: DateTime(2026, 12, 18));

      expect(generate([first]).single.id, isNot(generate([second]).single.id));
    });

    test('Farkli evlerdeki gider kimlikleri cakisma olusturmaz', () {
      final first = createExpense(
        houseId: 'house001',
        dueDate: DateTime(2026, 12, 18),
      );

      final second = createExpense(
        houseId: 'house002',
        dueDate: DateTime(2026, 12, 18),
      );

      expect(generate([first, second]), hasLength(2));
    });

    test('Bildirimler yeniden eskiye siralanir', () {
      final first = createExpense(
        id: 'expense001',
        dueDate: DateTime(2026, 12, 15),
      );

      final second = createExpense(
        id: 'expense002',
        dueDate: DateTime(2026, 12, 18),
      );

      final result = generate([first, second]);

      expect(result.first.expense.id, 'expense002');
      expect(result.last.expense.id, 'expense001');
    });

    test('Bos kullanici kimligi reddedilir', () {
      expect(() => generate([], userId: ''), throwsFormatException);
    });

    test('Bildirim listesi degistirilemez', () {
      final expense = createExpense(dueDate: DateTime(2026, 12, 18));

      final result = generate([expense]);

      expect(() => result.clear(), throwsUnsupportedError);
    });
  });
}

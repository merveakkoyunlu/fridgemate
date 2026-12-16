import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/expense_model.dart';

ExpenseModel createExpense({
  ExpenseCategory category = ExpenseCategory.rent,
  BillType? billType,
  DateTime? dueDate,
}) {
  final date = DateTime.utc(2026, 12, 16);

  return ExpenseModel(
    id: 'expense001',
    houseId: 'house001',
    title: 'Ortak gider',
    category: category,
    billType: billType,
    amountKurus: 90000,
    paidBy: 'userA',
    participantIds: ['userA', 'userB', 'userC'],
    expenseDate: date,
    dueDate: dueDate,
    createdBy: 'userA',
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  group('Gider kategori testleri', () {
    test('Tum gider kategorileri olusturulabilir', () {
      for (final category in ExpenseCategory.values) {
        final expense = createExpense(
          category: category,
          billType: category == ExpenseCategory.bill
              ? BillType.electricity
              : null,
        );

        expect(expense.category, category);
        expect(expense.categoryLabel, isNotEmpty);
      }
    });

    test('Tum fatura turleri olusturulabilir', () {
      for (final billType in BillType.values) {
        final expense = createExpense(
          category: ExpenseCategory.bill,
          billType: billType,
        );

        expect(expense.isBill, isTrue);
        expect(expense.billType, billType);
        expect(expense.billTypeLabel, isNotEmpty);
      }
    });

    test('Fatura turu olmayan fatura reddedilir', () {
      expect(
        () => createExpense(category: ExpenseCategory.bill),
        throwsA(isA<FormatException>()),
      );
    });

    test('Fatura disinda fatura turu kullanilamaz', () {
      expect(
        () => createExpense(
          category: ExpenseCategory.groceries,
          billType: BillType.water,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Kategori degistiginde fatura turu temizlenir', () {
      final expense = createExpense(
        category: ExpenseCategory.bill,
        billType: BillType.internet,
      );

      final updated = expense.copyWith(category: ExpenseCategory.household);

      expect(updated.category, ExpenseCategory.household);
      expect(updated.billType, isNull);
      expect(updated.id, expense.id);
      expect(updated.createdBy, expense.createdBy);
    });

    test('Son odeme tarihi zorunlu degildir', () {
      final expense = createExpense();

      expect(expense.dueDate, isNull);
      expect(expense.toMap()['dueDate'], isNull);
    });

    test('Son odeme tarihi kaldirilabilir', () {
      final expense = createExpense(dueDate: DateTime.utc(2026, 12, 25));

      final updated = expense.copyWith(dueDate: null);

      expect(updated.dueDate, isNull);
    });

    test('Firestore donusumunde bilgiler korunur', () {
      final original = createExpense(
        category: ExpenseCategory.bill,
        billType: BillType.electricity,
        dueDate: DateTime.utc(2026, 12, 25),
      );

      final restored = ExpenseModel.fromMap(
        original.toMap(),
        id: original.id,
        houseId: original.houseId,
      );

      expect(restored.category, original.category);
      expect(restored.billType, original.billType);
      expect(restored.amountKurus, original.amountKurus);
      expect(restored.participantIds, original.participantIds);

      expect(
        restored.expenseDate.isAtSameMomentAs(original.expenseDate),
        isTrue,
      );

      expect(restored.dueDate!.isAtSameMomentAs(original.dueDate!), isTrue);
    });

    test('Gecersiz Firestore kategorisi reddedilir', () {
      final expense = createExpense();

      final data = expense.toMap();
      data['category'] = 'invalid';

      expect(
        () => ExpenseModel.fromMap(
          data,
          id: expense.id,
          houseId: expense.houseId,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Gecersiz Firestore fatura turu reddedilir', () {
      final expense = createExpense(
        category: ExpenseCategory.bill,
        billType: BillType.water,
      );

      final data = expense.toMap();
      data['billType'] = 'invalid';

      expect(
        () => ExpenseModel.fromMap(
          data,
          id: expense.id,
          houseId: expense.houseId,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

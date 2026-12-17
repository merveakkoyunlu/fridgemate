import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/monthly_budget_model.dart';

MonthlyBudgetModel createBudget({
  String houseId = 'house001',
  int year = 2026,
  int month = 12,
  int amount = 1500000,
  String updatedBy = 'userA',
}) {
  return MonthlyBudgetModel(
    houseId: houseId,
    year: year,
    month: month,
    amountKurus: amount,
    updatedBy: updatedBy,
    updatedAt: DateTime.utc(2026, 12, 16),
  );
}

void main() {
  group('Aylik butce veri modeli', () {
    test('Gecerli butce olusturulur', () {
      final budget = createBudget();

      expect(budget.id, '2026-12');
      expect(budget.amountKurus, 1500000);
      expect(budget.amountTl, 15000);
      expect(budget.houseId, 'house001');
    });

    test('Belge kimligi ay bilgisini tamamlar', () {
      expect(MonthlyBudgetModel.documentId(2027, 1), '2027-01');

      expect(MonthlyBudgetModel.documentId(2027, 9), '2027-09');
    });

    test('Sifir ve negatif butce reddedilir', () {
      expect(() => createBudget(amount: 0), throwsA(isA<FormatException>()));

      expect(() => createBudget(amount: -100), throwsA(isA<FormatException>()));
    });

    test('Ust siniri asan butce reddedilir', () {
      expect(
        () => createBudget(amount: MonthlyBudgetModel.maxAmountKurus + 1),
        throwsA(isA<FormatException>()),
      );
    });

    test('Gecersiz ay ve yil reddedilir', () {
      expect(() => createBudget(month: 0), throwsA(isA<FormatException>()));

      expect(() => createBudget(month: 13), throwsA(isA<FormatException>()));

      expect(() => createBudget(year: 0), throwsA(isA<FormatException>()));
    });

    test('Gecersiz belge kimlikleri reddedilir', () {
      expect(() => createBudget(houseId: ''), throwsA(isA<FormatException>()));

      expect(
        () => createBudget(updatedBy: 'user/A'),
        throwsA(isA<FormatException>()),
      );
    });

    test('Firestore veri donusumu dogru calisir', () {
      final original = createBudget();

      final restored = MonthlyBudgetModel.fromMap(
        original.toMap(),
        id: original.id,
        houseId: original.houseId,
      );

      expect(restored.id, original.id);
      expect(restored.amountKurus, original.amountKurus);
      expect(restored.year, original.year);
      expect(restored.month, original.month);
      expect(restored.updatedBy, original.updatedBy);
      expect(restored.updatedAt.isAtSameMomentAs(original.updatedAt), isTrue);
    });

    test('Uyusmayan donem kimligi reddedilir', () {
      final budget = createBudget();

      expect(
        () => MonthlyBudgetModel.fromMap(
          budget.toMap(),
          id: '2026-11',
          houseId: budget.houseId,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

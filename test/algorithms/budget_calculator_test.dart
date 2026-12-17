import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/budget_calculator.dart';
import 'package:fridgemate/algorithms/monthly_expense_analysis.dart';
import 'package:fridgemate/models/monthly_budget_model.dart';
import 'package:fridgemate/models/expense_model.dart';

const houseId = 'house001';

MonthlyBudgetModel createBudget({
  int amount = 1000000,
  int month = 12,
  String budgetHouseId = houseId,
}) {
  return MonthlyBudgetModel(
    houseId: budgetHouseId,
    year: 2026,
    month: month,
    amountKurus: amount,
    updatedBy: 'userA',
    updatedAt: DateTime.utc(2026, 12, 16),
  );
}

MonthlyExpenseSummary createSummary(int spent) {
  return MonthlyExpenseAnalysis.calculate(
    houseId: houseId,
    year: 2026,
    month: 12,
    expenses: [
      if (spent > 0)
        ExpenseModel(
          id: 'expense001',
          houseId: houseId,
          title: 'Test harcamasi',
          category: ExpenseCategory.groceries,
          amountKurus: spent,
          paidBy: 'userA',
          participantIds: const ['userA', 'userB'],
          expenseDate: DateTime(2026, 12, 10),
          createdBy: 'userA',
          createdAt: DateTime(2026, 12, 10),
          updatedAt: DateTime(2026, 12, 10),
        ),
    ],
  );
}

BudgetCalculationResult calculate(int spent, {MonthlyBudgetModel? budget}) {
  return BudgetCalculator.calculate(
    houseId: houseId,
    summary: createSummary(spent),
    budget: budget ?? createBudget(),
  );
}

void main() {
  group('Aylik butce hesaplamasi', () {
    test('Butce belirlenmediginde sonuc guvenlidir', () {
      final result = BudgetCalculator.calculate(
        houseId: houseId,
        summary: createSummary(300000),
        budget: null,
      );

      expect(result.hasBudget, isFalse);
      expect(result.status, BudgetStatus.notConfigured);
      expect(result.spentKurus, 300000);
      expect(result.usagePercentage, isNull);
      expect(result.remainingKurus, isNull);
      expect(result.exceededKurus, isNull);
    });

    test('Harcama yoksa butce tamamen korunur', () {
      final result = calculate(0);

      expect(result.status, BudgetStatus.normal);
      expect(result.remainingKurus, 1000000);
      expect(result.usagePercentage, 0);
      expect(result.progressRatio, 0);
    });

    test('Normal butce kullanimi hesaplanir', () {
      final result = calculate(500000);

      expect(result.status, BudgetStatus.normal);
      expect(result.remainingKurus, 500000);
      expect(result.exceededKurus, 0);
      expect(result.usagePercentage, 50);
      expect(result.progressRatio, 0.5);
    });

    test('Yuzde 80 sinirinin hemen alti normaldir', () {
      final result = calculate(799999);

      expect(result.status, BudgetStatus.normal);
    });

    test('Yuzde 80 seviyesinde uyari olusur', () {
      final result = calculate(800000);

      expect(result.status, BudgetStatus.warning);
      expect(result.usagePercentage, 80);
      expect(result.remainingKurus, 200000);
    });

    test('Butcenin tamami kullanildiginda durum guncellenir', () {
      final result = calculate(1000000);

      expect(result.status, BudgetStatus.reached);
      expect(result.remainingKurus, 0);
      expect(result.exceededKurus, 0);
      expect(result.usagePercentage, 100);
    });

    test('Butce asim tutari dogru hesaplanir', () {
      final result = calculate(1250000);

      expect(result.status, BudgetStatus.exceeded);
      expect(result.remainingKurus, 0);
      expect(result.exceededKurus, 250000);
      expect(result.usagePercentage, 125);
    });

    test('Butce asiminda ilerleme cubugu biri gecmez', () {
      final result = calculate(2000000);

      expect(result.progressRatio, 1);
      expect(result.usagePercentage, 200);
    });

    test('Farkli aya ait butce reddedilir', () {
      expect(
        () => calculate(100000, budget: createBudget(month: 11)),
        throwsA(isA<FormatException>()),
      );
    });

    test('Baska eve ait butce reddedilir', () {
      expect(
        () => calculate(
          100000,
          budget: createBudget(budgetHouseId: 'otherHouse'),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

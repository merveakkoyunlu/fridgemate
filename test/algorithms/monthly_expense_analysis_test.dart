import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/monthly_expense_analysis.dart';
import 'package:fridgemate/models/expense_model.dart';

const houseId = 'house001';

ExpenseModel createExpense({
  required String id,
  required int amount,
  required DateTime date,
  ExpenseCategory category = ExpenseCategory.groceries,
  BillType? billType,
  String paidBy = 'userA',
  String expenseHouseId = houseId,
}) {
  return ExpenseModel(
    id: id,
    houseId: expenseHouseId,
    title: 'Test harcamasi',
    category: category,
    billType: billType,
    amountKurus: amount,
    paidBy: paidBy,
    participantIds: const ['userA', 'userB'],
    expenseDate: date,
    createdBy: paidBy,
    createdAt: date,
    updatedAt: date,
  );
}

MonthlyExpenseSummary calculate(
  List<ExpenseModel> expenses, {
  int year = 2026,
  int month = 12,
}) {
  return MonthlyExpenseAnalysis.calculate(
    houseId: houseId,
    year: year,
    month: month,
    expenses: expenses,
  );
}

void main() {
  group('Aylik harcama analizi', () {
    test('Yalnizca secilen ayin giderleri hesaplanir', () {
      final result = calculate([
        createExpense(
          id: 'expense001',
          amount: 10000,
          date: DateTime(2026, 12, 1),
        ),
        createExpense(
          id: 'expense002',
          amount: 20000,
          date: DateTime(2026, 12, 15),
        ),
        createExpense(
          id: 'expense003',
          amount: 50000,
          date: DateTime(2026, 10, 15),
        ),
      ]);

      expect(result.totalKurus, 30000);
      expect(result.totalTl, 300);
      expect(result.expenseCount, 2);
      expect(result.hasExpenses, isTrue);
      expect(result.averageExpenseTl, 150);
    });

    test('Kategori toplamlari dogru hesaplanir', () {
      final result = calculate([
        createExpense(
          id: 'expense001',
          amount: 800000,
          category: ExpenseCategory.rent,
          date: DateTime(2026, 12, 1),
        ),
        createExpense(
          id: 'expense002',
          amount: 200000,
          category: ExpenseCategory.groceries,
          date: DateTime(2026, 12, 5),
        ),
      ]);

      expect(result.categoryTotal(ExpenseCategory.rent), 800000);

      expect(result.categoryTotal(ExpenseCategory.groceries), 200000);

      expect(result.categoryTotal(ExpenseCategory.other), 0);

      expect(
        result.categoryPercentage(ExpenseCategory.rent),
        closeTo(80, 0.0001),
      );

      expect(result.highestCategory, ExpenseCategory.rent);
    });

    test('Fatura alt turleri ayri hesaplanir', () {
      final result = calculate([
        createExpense(
          id: 'expense001',
          amount: 50000,
          category: ExpenseCategory.bill,
          billType: BillType.electricity,
          date: DateTime(2026, 12, 3),
        ),
        createExpense(
          id: 'expense002',
          amount: 30000,
          category: ExpenseCategory.bill,
          billType: BillType.water,
          date: DateTime(2026, 12, 4),
        ),
      ]);

      expect(result.categoryTotal(ExpenseCategory.bill), 80000);

      expect(result.billTypeTotal(BillType.electricity), 50000);

      expect(result.billTypeTotal(BillType.water), 30000);

      expect(result.billTypeTotal(BillType.internet), 0);
    });

    test('Gunluk toplamlar ve artik yil dogru hesaplanir', () {
      final result = calculate(
        [
          createExpense(
            id: 'expense001',
            amount: 10000,
            date: DateTime(2024, 2, 29),
          ),
          createExpense(
            id: 'expense002',
            amount: 25000,
            date: DateTime(2024, 2, 29),
          ),
        ],
        year: 2024,
        month: 2,
      );

      expect(result.daysInMonth, 29);
      expect(result.dailyTotal(29), 35000);
      expect(result.dailyTotal(1), 0);
    });

    test('Odeyen kisilere gore giderler hesaplanir', () {
      final result = calculate([
        createExpense(
          id: 'expense001',
          amount: 10000,
          paidBy: 'userA',
          date: DateTime(2026, 12, 1),
        ),
        createExpense(
          id: 'expense002',
          amount: 30000,
          paidBy: 'userB',
          date: DateTime(2026, 12, 2),
        ),
      ]);

      expect(result.payerTotal('userA'), 10000);
      expect(result.payerTotal('userB'), 30000);
      expect(result.payerTotal('unknownUser'), 0);
    });

    test('Onceki aya gore degisim hesaplanir', () {
      final result = calculate([
        createExpense(
          id: 'expense001',
          amount: 100000,
          date: DateTime(2026, 11, 15),
        ),
        createExpense(
          id: 'expense002',
          amount: 125000,
          date: DateTime(2026, 12, 10),
        ),
      ]);

      expect(result.previousTotalKurus, 100000);
      expect(result.previousTotalTl, 1000);
      expect(result.changeKurus, 25000);
      expect(result.changePercentage, closeTo(25, 0.0001));
    });

    test('Ocak ayi onceki yilin aralik ayi ile karsilastirilir', () {
      final result = calculate(
        [
          createExpense(
            id: 'expense001',
            amount: 100000,
            date: DateTime(2025, 12, 31),
          ),
          createExpense(
            id: 'expense002',
            amount: 80000,
            date: DateTime(2026, 1, 1),
          ),
        ],
        year: 2026,
        month: 1,
      );

      expect(result.previousTotalKurus, 100000);
      expect(result.totalKurus, 80000);
      expect(result.changePercentage, closeTo(-20, 0.0001));
    });

    test('Onceki ay sifirsa yuzde degisimi hesaplanmaz', () {
      final result = calculate([
        createExpense(
          id: 'expense001',
          amount: 100000,
          date: DateTime(2026, 12, 1),
        ),
      ]);

      expect(result.previousTotalKurus, 0);
      expect(result.changePercentage, isNull);
    });

    test('Bos gider listesi guvenli sekilde hesaplanir', () {
      final result = calculate([]);

      expect(result.totalKurus, 0);
      expect(result.expenseCount, 0);
      expect(result.hasExpenses, isFalse);
      expect(result.averageExpenseTl, 0);
      expect(result.highestCategory, isNull);
      expect(result.changePercentage, isNull);
      expect(result.daysInMonth, 31);

      expect(result.categoryPercentage(ExpenseCategory.rent), 0);
    });

    test('Esit kategorilerde sabit siralama korunur', () {
      final result = calculate([
        createExpense(
          id: 'expense001',
          amount: 10000,
          category: ExpenseCategory.rent,
          date: DateTime(2026, 12, 1),
        ),
        createExpense(
          id: 'expense002',
          amount: 10000,
          category: ExpenseCategory.groceries,
          date: DateTime(2026, 12, 2),
        ),
      ]);

      final expected = ExpenseCategory.values.firstWhere(
        (category) =>
            category == ExpenseCategory.rent ||
            category == ExpenseCategory.groceries,
      );

      expect(result.highestCategory, expected);
    });

    test('Baska eve ait gider reddedilir', () {
      expect(
        () => calculate([
          createExpense(
            id: 'expense001',
            amount: 10000,
            date: DateTime(2026, 12, 1),
            expenseHouseId: 'otherHouse',
          ),
        ]),
        throwsA(isA<FormatException>()),
      );
    });

    test('Mukerrer gider reddedilir', () {
      final expense = createExpense(
        id: 'expense001',
        amount: 10000,
        date: DateTime(2026, 12, 1),
      );

      expect(
        () => calculate([expense, expense]),
        throwsA(isA<FormatException>()),
      );
    });

    test('Gecersiz ay ve yil bilgileri reddedilir', () {
      expect(() => calculate([], month: 0), throwsA(isA<FormatException>()));

      expect(() => calculate([], month: 13), throwsA(isA<FormatException>()));

      expect(() => calculate([], year: 0), throwsA(isA<FormatException>()));
    });

    test('Analiz sonucundaki haritalar degistirilemez', () {
      final result = calculate([]);

      expect(
        () => result.categoryTotals[ExpenseCategory.rent] = 100,
        throwsUnsupportedError,
      );

      expect(
        () => result.billTypeTotals[BillType.water] = 100,
        throwsUnsupportedError,
      );

      expect(() => result.dailyTotals[1] = 100, throwsUnsupportedError);

      expect(() => result.payerTotals['userA'] = 100, throwsUnsupportedError);
    });
  });
}

import '../models/expense_model.dart';

class MonthlyExpenseSummary {
  final int year;
  final int month;
  final int totalKurus;
  final int expenseCount;
  final int previousTotalKurus;

  final Map<ExpenseCategory, int> categoryTotals;
  final Map<BillType, int> billTypeTotals;
  final Map<int, int> dailyTotals;
  final Map<String, int> payerTotals;

  MonthlyExpenseSummary({
    required this.year,
    required this.month,
    required this.totalKurus,
    required this.expenseCount,
    required this.previousTotalKurus,
    required Map<ExpenseCategory, int> categoryTotals,
    required Map<BillType, int> billTypeTotals,
    required Map<int, int> dailyTotals,
    required Map<String, int> payerTotals,
  }) : categoryTotals = Map.unmodifiable(categoryTotals),
       billTypeTotals = Map.unmodifiable(billTypeTotals),
       dailyTotals = Map.unmodifiable(dailyTotals),
       payerTotals = Map.unmodifiable(payerTotals);

  double get totalTl => totalKurus / 100;

  double get previousTotalTl => previousTotalKurus / 100;

  bool get hasExpenses => expenseCount > 0;

  int get changeKurus => totalKurus - previousTotalKurus;

  int get daysInMonth => dailyTotals.length;

  double get averageExpenseTl {
    if (expenseCount == 0) {
      return 0;
    }

    return totalKurus / expenseCount / 100;
  }

  double? get changePercentage {
    if (previousTotalKurus == 0) {
      return null;
    }

    return changeKurus / previousTotalKurus * 100;
  }

  ExpenseCategory? get highestCategory {
    ExpenseCategory? highest;

    var highestAmount = 0;

    for (final category in ExpenseCategory.values) {
      final amount = categoryTotal(category);

      if (amount > highestAmount) {
        highestAmount = amount;
        highest = category;
      }
    }

    return highest;
  }

  int categoryTotal(ExpenseCategory category) {
    return categoryTotals[category] ?? 0;
  }

  int billTypeTotal(BillType billType) {
    return billTypeTotals[billType] ?? 0;
  }

  int dailyTotal(int day) {
    return dailyTotals[day] ?? 0;
  }

  int payerTotal(String userId) {
    return payerTotals[userId] ?? 0;
  }

  double categoryPercentage(ExpenseCategory category) {
    if (totalKurus == 0) {
      return 0;
    }

    return categoryTotal(category) / totalKurus * 100;
  }
}

class MonthlyExpenseAnalysis {
  // Seçilen aya ait harcamaları analiz eder.
  static MonthlyExpenseSummary calculate({
    required String houseId,
    required int year,
    required int month,
    required Iterable<ExpenseModel> expenses,
  }) {
    if (houseId.trim().isEmpty) {
      throw const FormatException('Ev kimliği boş olamaz.');
    }

    if (year < 1 || year > 9999) {
      throw const FormatException('Geçersiz yıl bilgisi.');
    }

    if (month < 1 || month > 12) {
      throw const FormatException('Ay bilgisi 1 ile 12 arasında olmalıdır.');
    }

    final previousMonth = DateTime(year, month - 1);

    final daysInMonth = DateTime(year, month + 1, 0).day;

    final categoryTotals = <ExpenseCategory, int>{
      for (final category in ExpenseCategory.values) category: 0,
    };

    final billTypeTotals = <BillType, int>{
      for (final billType in BillType.values) billType: 0,
    };

    final dailyTotals = <int, int>{
      for (var day = 1; day <= daysInMonth; day++) day: 0,
    };

    final payerTotals = <String, int>{};

    final processedIds = <String>{};

    var totalKurus = 0;
    var previousTotalKurus = 0;
    var expenseCount = 0;

    for (final expense in expenses) {
      if (expense.houseId != houseId) {
        throw const FormatException('Başka bir eve ait gider analiz edilemez.');
      }

      if (!processedIds.add(expense.id)) {
        throw const FormatException(
          'Aynı gider birden fazla kez analiz edilemez.',
        );
      }

      final date = expense.expenseDate.toLocal();

      final amount = expense.amountKurus;

      // Önceki ayın toplamını hesaplar.
      if (date.year == previousMonth.year &&
          date.month == previousMonth.month) {
        previousTotalKurus += amount;
      }

      // Yalnızca seçilen ayın giderlerini analiz eder.
      if (date.year != year || date.month != month) {
        continue;
      }

      totalKurus += amount;
      expenseCount++;

      categoryTotals[expense.category] =
          categoryTotals[expense.category]! + amount;

      final billType = expense.billType;

      if (expense.category == ExpenseCategory.bill && billType != null) {
        billTypeTotals[billType] = billTypeTotals[billType]! + amount;
      }

      dailyTotals[date.day] = dailyTotals[date.day]! + amount;

      payerTotals.update(
        expense.paidBy,
        (currentAmount) => currentAmount + amount,
        ifAbsent: () => amount,
      );
    }

    return MonthlyExpenseSummary(
      year: year,
      month: month,
      totalKurus: totalKurus,
      expenseCount: expenseCount,
      previousTotalKurus: previousTotalKurus,
      categoryTotals: categoryTotals,
      billTypeTotals: billTypeTotals,
      dailyTotals: dailyTotals,
      payerTotals: payerTotals,
    );
  }
}

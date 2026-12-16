import '../models/monthly_budget_model.dart';
import 'monthly_expense_analysis.dart';

enum BudgetStatus { notConfigured, normal, warning, reached, exceeded }

class BudgetCalculationResult {
  final int? budgetKurus;
  final int spentKurus;
  final BudgetStatus status;

  const BudgetCalculationResult({
    required this.budgetKurus,
    required this.spentKurus,
    required this.status,
  });

  bool get hasBudget => budgetKurus != null;

  int? get remainingKurus {
    final budget = budgetKurus;

    if (budget == null) return null;

    final remaining = budget - spentKurus;

    return remaining > 0 ? remaining : 0;
  }

  int? get exceededKurus {
    final budget = budgetKurus;

    if (budget == null) return null;

    final exceeded = spentKurus - budget;

    return exceeded > 0 ? exceeded : 0;
  }

  double? get usagePercentage {
    final budget = budgetKurus;

    if (budget == null || budget <= 0) {
      return null;
    }

    return spentKurus / budget * 100;
  }

  double get progressRatio {
    final budget = budgetKurus;

    if (budget == null || budget <= 0) {
      return 0;
    }

    return (spentKurus / budget).clamp(0.0, 1.0).toDouble();
  }

  String get statusLabel {
    return switch (status) {
      BudgetStatus.notConfigured => 'Bütçe belirlenmedi',
      BudgetStatus.normal => 'Bütçe kontrol altında',
      BudgetStatus.warning => 'Bütçe sınırına yaklaşılıyor',
      BudgetStatus.reached => 'Bütçenin tamamı kullanıldı',
      BudgetStatus.exceeded => 'Bütçe aşıldı',
    };
  }

  String get message {
    return switch (status) {
      BudgetStatus.notConfigured =>
        'Bu ay için henüz bir harcama bütçesi belirlenmedi.',
      BudgetStatus.normal => 'Harcamalarınız bütçe sınırları içerisinde.',
      BudgetStatus.warning => 'Aylık bütçenizin en az %80’ini kullandınız.',
      BudgetStatus.reached => 'Aylık bütçenizin tamamını kullandınız.',
      BudgetStatus.exceeded => 'Aylık harcamalarınız belirlenen bütçeyi aştı.',
    };
  }
}

class BudgetCalculator {
  static const int warningPercentage = 80;

  // Aylık harcamaları belirlenen bütçeyle karşılaştırır.
  static BudgetCalculationResult calculate({
    required String houseId,
    required MonthlyExpenseSummary summary,
    required MonthlyBudgetModel? budget,
  }) {
    if (houseId.trim().isEmpty) {
      throw const FormatException('Ev kimliği boş olamaz.');
    }

    final spent = summary.totalKurus;

    if (spent < 0) {
      throw const FormatException('Toplam harcama negatif olamaz.');
    }

    if (budget == null) {
      return BudgetCalculationResult(
        budgetKurus: null,
        spentKurus: spent,
        status: BudgetStatus.notConfigured,
      );
    }

    if (budget.houseId != houseId) {
      throw const FormatException('Başka bir eve ait bütçe kullanılamaz.');
    }

    if (budget.year != summary.year || budget.month != summary.month) {
      throw const FormatException('Bütçe ve harcama dönemleri uyuşmuyor.');
    }

    final limit = budget.amountKurus;

    final BudgetStatus status;

    if (spent > limit) {
      status = BudgetStatus.exceeded;
    } else if (spent == limit) {
      status = BudgetStatus.reached;
    } else if (spent * 100 >= limit * warningPercentage) {
      status = BudgetStatus.warning;
    } else {
      status = BudgetStatus.normal;
    }

    return BudgetCalculationResult(
      budgetKurus: limit,
      spentKurus: spent,
      status: status,
    );
  }
}

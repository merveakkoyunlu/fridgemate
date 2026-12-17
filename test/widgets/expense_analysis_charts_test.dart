import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/algorithms/monthly_expense_analysis.dart';
import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/widgets/expense_analysis_charts.dart';

MonthlyExpenseSummary createSummary({
  bool empty = false,
  int year = 2026,
  int month = 12,
}) {
  return MonthlyExpenseSummary(
    year: year,
    month: month,
    totalKurus: empty ? 0 : 1500000,
    expenseCount: empty ? 0 : 5,
    previousTotalKurus: empty ? 0 : 1200000,
    categoryTotals: {
      ExpenseCategory.rent: empty ? 0 : 800000,
      ExpenseCategory.groceries: empty ? 0 : 350000,
      ExpenseCategory.bill: empty ? 0 : 200000,
      ExpenseCategory.household: empty ? 0 : 100000,
      ExpenseCategory.other: empty ? 0 : 50000,
    },
    billTypeTotals: {
      BillType.electricity: empty ? 0 : 75000,
      BillType.water: empty ? 0 : 25000,
      BillType.naturalGas: empty ? 0 : 70000,
      BillType.internet: empty ? 0 : 30000,
      BillType.maintenance: 0,
      BillType.other: 0,
    },
    dailyTotals: {
      for (var day = 1; day <= DateTime(year, month + 1, 0).day; day++)
        day: empty
            ? 0
            : day == 1
            ? 800000
            : day == 5
            ? 350000
            : day == 10
            ? 200000
            : day == 15
            ? 100000
            : day == 20
            ? 50000
            : 0,
    },
    payerTotals: {if (!empty) 'userA': 1500000},
  );
}

Future<void> pumpCharts(
  WidgetTester tester,
  MonthlyExpenseSummary summary,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ExpenseAnalysisCharts(summary: summary),
        ),
      ),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  group('Harcama analiz grafikleri', () {
    testWidgets('Tum grafik basliklari gosterilir', (tester) async {
      await pumpCharts(tester, createSummary());

      expect(find.text('Kategori dağılımı'), findsOneWidget);

      expect(find.text('Günlük harcamalar'), findsOneWidget);

      expect(find.text('Aylık karşılaştırma'), findsOneWidget);

      expect(find.text('Fatura türleri'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Kategori ve gunluk grafikler olusturulur', (tester) async {
      await pumpCharts(tester, createSummary());

      expect(
        find.byKey(const ValueKey('category-donut-chart')),
        findsOneWidget,
      );

      expect(find.byKey(const ValueKey('daily-expense-chart')), findsOneWidget);

      expect(find.text('Kira'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Aylik harcama degisim yuzdesi gosterilir', (tester) async {
      await pumpCharts(tester, createSummary());

      expect(find.text('Önceki aya göre %25,0 artış'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Ocak ayi onceki yilin aralik ayi ile karsilastirilir', (
      tester,
    ) async {
      await pumpCharts(tester, createSummary(year: 2026, month: 1));

      expect(find.text('Aralık 2025'), findsOneWidget);

      expect(find.text('Ocak 2026'), findsWidgets);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Bos harcama verisinde bos durumlar gosterilir', (
      tester,
    ) async {
      await pumpCharts(tester, createSummary(empty: true));

      expect(find.text('Bu ay için harcama kaydı bulunmuyor.'), findsOneWidget);

      expect(find.text('Günlük harcama verisi bulunmuyor.'), findsOneWidget);

      expect(
        find.text('Bu ay için fatura harcaması bulunmuyor.'),
        findsOneWidget,
      );

      expect(find.byKey(const ValueKey('category-donut-chart')), findsNothing);

      expect(find.byKey(const ValueKey('daily-expense-chart')), findsNothing);

      expect(tester.takeException(), isNull);
    });
  });
}

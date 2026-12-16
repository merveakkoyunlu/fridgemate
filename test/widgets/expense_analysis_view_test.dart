import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/screens/expenses/expense_analysis_view.dart';
import 'package:fridgemate/screens/expenses/expense_list_view.dart';

ExpenseModel createExpense({
  required String id,
  required int amount,
  required DateTime date,
}) {
  return ExpenseModel(
    id: id,
    houseId: 'house001',
    title: 'Test harcamasi',
    category: ExpenseCategory.groceries,
    amountKurus: amount,
    paidBy: 'userA',
    participantIds: const ['userA', 'userB'],
    expenseDate: date,
    createdBy: 'userA',
    createdAt: date,
    updatedAt: date,
  );
}

List<ExpenseModel> createExpenses() {
  final now = DateTime.now();

  return [
    createExpense(
      id: 'expense001',
      amount: 100000,
      date: DateTime(now.year, now.month, 1),
    ),
    createExpense(
      id: 'expense002',
      amount: 50000,
      date: DateTime(now.year, now.month - 1, 1),
    ),
  ];
}

Future<void> pumpAnalysis(
  WidgetTester tester, {
  List<ExpenseModel>? expenses,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ExpenseAnalysisView(
          houseId: 'house001',
          currentUserId: 'userA',
          expenses: expenses ?? createExpenses(),
          members: const [],
          budgetBuilder: (summary, isOwner) {
            return const Text('Test butce karti');
          },
        ),
      ),
    ),
  );

  await tester.pumpAndSettle();
}

String? readMonthlyTotal(WidgetTester tester) {
  return tester
      .widget<Text>(find.byKey(const ValueKey('analysis-monthly-total')))
      .data;
}

void main() {
  group('Harcama analiz ekrani', () {
    testWidgets('Mevcut ayin toplam harcamasi gosterilir', (tester) async {
      await pumpAnalysis(tester);

      expect(find.text('Aylık toplam harcama'), findsOneWidget);

      expect(readMonthlyTotal(tester), formatExpenseAmount(100000));

      expect(find.text('Gider sayısı'), findsOneWidget);

      expect(find.text('Ortalama gider'), findsOneWidget);

      expect(find.text('Test butce karti'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Onceki aya gecildiginde toplam guncellenir', (tester) async {
      await pumpAnalysis(tester);

      await tester.tap(find.byKey(const ValueKey('analysis-previous-month')));

      await tester.pumpAndSettle();

      expect(readMonthlyTotal(tester), formatExpenseAmount(50000));

      expect(find.text('Bu aya dön'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Bu aya don butonu mevcut ayi yeniden gosterir', (
      tester,
    ) async {
      await pumpAnalysis(tester);

      await tester.tap(find.byKey(const ValueKey('analysis-previous-month')));

      await tester.pumpAndSettle();

      await tester.tap(find.text('Bu aya dön'));

      await tester.pumpAndSettle();

      expect(readMonthlyTotal(tester), formatExpenseAmount(100000));

      expect(find.text('Bu aya dön'), findsNothing);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Gelecek aylara gecilemez', (tester) async {
      await pumpAnalysis(tester);

      final button = tester.widget<IconButton>(
        find.byKey(const ValueKey('analysis-next-month')),
      );

      expect(button.onPressed, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Bos gider listesi hatasiz gosterilir', (tester) async {
      await pumpAnalysis(tester, expenses: []);

      expect(readMonthlyTotal(tester), formatExpenseAmount(0));

      expect(find.text('Aylık toplam harcama'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  });
}

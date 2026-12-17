import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/algorithms/budget_calculator.dart';
import 'package:fridgemate/screens/expenses/monthly_budget_view.dart';

Future<void> pumpBudgetCard(
  WidgetTester tester, {
  int? budgetKurus = 1000000,
  int spentKurus = 500000,
  BudgetStatus status = BudgetStatus.normal,
  bool isOwner = true,
  bool busy = false,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: MonthlyBudgetCard(
            year: 2026,
            month: 12,
            result: BudgetCalculationResult(
              budgetKurus: budgetKurus,
              spentKurus: spentKurus,
              status: status,
            ),
            isOwner: isOwner,
            busy: busy,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
        ),
      ),
    ),
  );

  if (busy) {
    await tester.pump();
  } else {
    await tester.pumpAndSettle();
  }
}

void main() {
  group('Aylik butce arayuzu', () {
    testWidgets('Butce belirlenmediginde yonetici butce olusturabilir', (
      tester,
    ) async {
      var editCount = 0;

      await pumpBudgetCard(
        tester,
        budgetKurus: null,
        status: BudgetStatus.notConfigured,
        onEdit: () => editCount++,
      );

      expect(find.text('Aylık bütçe'), findsOneWidget);
      expect(find.text('Aralık 2026'), findsOneWidget);
      expect(find.text('Bütçe belirlenmedi'), findsOneWidget);
      expect(find.text('Bütçe Belirle'), findsOneWidget);

      expect(find.byKey(const ValueKey('budget-progress')), findsNothing);

      await tester.tap(find.text('Bütçe Belirle'));
      await tester.pump();

      expect(editCount, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Normal uye butce olusturamaz', (tester) async {
      await pumpBudgetCard(
        tester,
        budgetKurus: null,
        status: BudgetStatus.notConfigured,
        isOwner: false,
      );

      expect(find.text('Bütçe Belirle'), findsNothing);

      expect(
        find.text('Aylık bütçeyi ev yöneticisi belirleyebilir.'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('Normal butce kullanimi dogru gosterilir', (tester) async {
      await pumpBudgetCard(tester);

      expect(find.text('Belirlenen bütçe'), findsOneWidget);
      expect(find.text('Toplam harcama'), findsOneWidget);
      expect(find.text('Kalan bütçe'), findsOneWidget);
      expect(find.text('%50,0'), findsOneWidget);

      expect(find.text('Bütçe kontrol altında'), findsOneWidget);

      final progress = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('budget-progress')),
      );

      expect(progress.value, 0.5);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Yuzde 80 seviyesinde butce uyarisi gosterilir', (
      tester,
    ) async {
      await pumpBudgetCard(
        tester,
        spentKurus: 800000,
        status: BudgetStatus.warning,
      );

      expect(find.text('%80,0'), findsOneWidget);

      expect(find.text('Bütçe sınırına yaklaşılıyor'), findsOneWidget);

      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      final progress = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('budget-progress')),
      );

      expect(progress.value, closeTo(0.8, 0.0001));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Butcenin tamami kullanildiginda uyari gosterilir', (
      tester,
    ) async {
      await pumpBudgetCard(
        tester,
        spentKurus: 1000000,
        status: BudgetStatus.reached,
      );

      expect(find.text('%100,0'), findsOneWidget);

      expect(find.text('Bütçenin tamamı kullanıldı'), findsOneWidget);

      final progress = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('budget-progress')),
      );

      expect(progress.value, 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Butce asiminda asim bilgisi gosterilir', (tester) async {
      await pumpBudgetCard(
        tester,
        spentKurus: 1250000,
        status: BudgetStatus.exceeded,
      );

      expect(find.text('%125,0'), findsOneWidget);
      expect(find.text('Bütçe aşıldı'), findsOneWidget);
      expect(find.text('Bütçe aşımı'), findsOneWidget);
      expect(find.text('Kalan bütçe'), findsNothing);

      final progress = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('budget-progress')),
      );

      expect(progress.value, 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Yonetici duzenleme ve kaldirma butonlarini kullanabilir', (
      tester,
    ) async {
      var editCount = 0;
      var deleteCount = 0;

      await pumpBudgetCard(
        tester,
        onEdit: () => editCount++,
        onDelete: () => deleteCount++,
      );

      expect(find.text('Düzenle'), findsOneWidget);
      expect(find.text('Kaldır'), findsOneWidget);

      await tester.ensureVisible(find.text('Düzenle'));
      await tester.tap(find.text('Düzenle'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Kaldır'));
      await tester.tap(find.text('Kaldır'));
      await tester.pumpAndSettle();

      expect(editCount, 1);
      expect(deleteCount, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Normal uye duzenleme ve kaldirma butonlarini goremez', (
      tester,
    ) async {
      await pumpBudgetCard(tester, isOwner: false);

      expect(find.text('Belirlenen bütçe'), findsOneWidget);
      expect(find.text('Düzenle'), findsNothing);
      expect(find.text('Kaldır'), findsNothing);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Islem devam ederken butonlar devre disi kalir', (
      tester,
    ) async {
      var editCount = 0;
      var deleteCount = 0;

      await pumpBudgetCard(
        tester,
        busy: true,
        onEdit: () => editCount++,
        onDelete: () => deleteCount++,
      );

      expect(find.byType(LinearProgressIndicator), findsNWidgets(2));

      await tester.ensureVisible(find.text('Düzenle'));

      await tester.tap(find.text('Düzenle'), warnIfMissed: false);

      await tester.pump();

      await tester.ensureVisible(find.text('Kaldır'));

      await tester.tap(find.text('Kaldır'), warnIfMissed: false);

      await tester.pump();

      expect(editCount, 0);
      expect(deleteCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/screens/expenses/recurring_bill_generation_panel.dart';
import 'package:fridgemate/services/recurring_bill_generation_service.dart';

RecurringBillGenerationResult createResult({
  int generated = 1,
  int alreadyGenerated = 0,
  int skipped = 0,
  List<String> failed = const [],
}) {
  return RecurringBillGenerationResult(
    year: 2026,
    month: 12,
    generatedCount: generated,
    alreadyGeneratedCount: alreadyGenerated,
    skippedCount: skipped,
    failedTemplateIds: failed,
  );
}

Widget createPanel({
  required Future<RecurringBillGenerationResult> Function(String houseId)
  generate,
  Future<void> Function()? openTemplates,
}) {
  return MaterialApp(
    home: Scaffold(
      body: RecurringBillGenerationPanel(
        houseId: 'house001',
        currentUserId: 'userA',
        members: const [],
        generate: generate,
        openTemplates: openTemplates,
      ),
    ),
  );
}

void main() {
  group('Otomatik fatura uretim arayuzu', () {
    testWidgets('Ekran acildiginda otomatik uretim baslar', (tester) async {
      var count = 0;
      String? selectedHouse;

      await tester.pumpWidget(
        createPanel(
          generate: (houseId) async {
            count++;
            selectedHouse = houseId;
            return createResult();
          },
        ),
      );

      await tester.pumpAndSettle();

      expect(count, 1);
      expect(selectedHouse, 'house001');

      expect(find.text('1 yeni fatura oluşturuldu.'), findsOneWidget);

      await tester.pump();

      expect(count, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Onceden olusturulan faturalar icin bilgi gosterilir', (
      tester,
    ) async {
      await tester.pumpWidget(
        createPanel(
          generate: (_) async {
            return createResult(generated: 0, alreadyGenerated: 2);
          },
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Bu dönem için yeni fatura bulunmuyor.'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('Sablon yoksa bos durum gosterilir', (tester) async {
      await tester.pumpWidget(
        createPanel(
          generate: (_) async {
            return createResult(generated: 0);
          },
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Henüz fatura şablonu bulunmuyor.'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Kismi basarisizlik kullaniciya bildirilir', (tester) async {
      await tester.pumpWidget(
        createPanel(
          generate: (_) async {
            return createResult(generated: 2, failed: ['template003']);
          },
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          '2 yeni fatura oluşturuldu.\n'
          '1 şablon işlenemedi. Tekrar deneyin.',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('Basarisiz islem yeniden denenebilir', (tester) async {
      var count = 0;

      await tester.pumpWidget(
        createPanel(
          generate: (_) async {
            count++;

            if (count == 1) {
              throw const RecurringBillGenerationException(
                'Test bağlantı hatası.',
              );
            }

            return createResult();
          },
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Test bağlantı hatası.'), findsOneWidget);

      await tester.tap(find.text('Aylık Faturaları Kontrol Et'));

      await tester.pumpAndSettle();

      expect(count, 2);

      expect(find.text('1 yeni fatura oluşturuldu.'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Sablon ekranindan donunce uretim yeniden calisir', (
      tester,
    ) async {
      var generationCount = 0;
      var openCount = 0;

      await tester.pumpWidget(
        createPanel(
          generate: (_) async {
            generationCount++;
            return createResult();
          },
          openTemplates: () async {
            openCount++;
          },
        ),
      );

      await tester.pumpAndSettle();

      expect(generationCount, 1);

      await tester.tap(find.text('Tekrarlanan Faturalar'));

      await tester.pumpAndSettle();

      expect(openCount, 1);
      expect(generationCount, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Uretim sirasinda ikinci islem engellenir', (tester) async {
      final completer = Completer<RecurringBillGenerationResult>();

      var count = 0;

      await tester.pumpWidget(
        createPanel(
          generate: (_) {
            count++;
            return completer.future;
          },
        ),
      );

      await tester.pump();

      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      await tester.tap(
        find.text('Aylık Faturaları Kontrol Et'),
        warnIfMissed: false,
      );

      await tester.pump();

      expect(count, 1);

      completer.complete(createResult());

      await tester.pumpAndSettle();

      expect(find.byType(LinearProgressIndicator), findsNothing);

      expect(tester.takeException(), isNull);
    });
  });
}

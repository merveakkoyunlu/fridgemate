import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/models/recurring_bill_model.dart';
import 'package:fridgemate/screens/expenses/expense_list_view.dart';
import 'package:fridgemate/screens/expenses/recurring_bill_screen.dart';

RecurringBillModel createTemplate({
  String id = 'template001',
  String title = 'İnternet faturası',
  int amount = 80000,
  bool isActive = true,
}) {
  final now = DateTime.utc(2026, 12, 16);

  return RecurringBillModel(
    id: id,
    houseId: 'house001',
    title: title,
    billType: BillType.internet,
    amountKurus: amount,
    participantIds: const ['userA', 'userB'],
    dueDay: 15,
    startYear: 2026,
    startMonth: 12,
    createdBy: 'userA',
    createdAt: now,
    updatedAt: now,
    isActive: isActive,
  );
}

Future<void> pumpTemplates(
  WidgetTester tester, {
  List<RecurringBillModel>? templates,
  String userId = 'userA',
  bool isOwner = false,
  bool busy = false,
  VoidCallback? onAdd,
  ValueChanged<RecurringBillModel>? onToggle,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: RecurringBillListView(
          templates: templates ?? [createTemplate()],
          currentUserId: userId,
          isOwner: isOwner,
          busy: busy,
          onAdd: onAdd ?? () {},
          onEdit: (_) {},
          onToggle: onToggle ?? (_) {},
          onDelete: (_) {},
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
  group('Tekrarlanan fatura arayuzu', () {
    testWidgets('Bos sablon listesi gosterilir', (tester) async {
      await pumpTemplates(tester, templates: []);

      expect(find.text('Henüz fatura şablonu bulunmuyor.'), findsOneWidget);

      expect(find.text('Şablon Ekle'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Sablon bilgileri dogru gosterilir', (tester) async {
      await pumpTemplates(tester);

      expect(find.text('İnternet faturası'), findsOneWidget);

      expect(find.text('Her ayın 15. günü'), findsOneWidget);

      expect(find.text('Başlangıç: 12/2026'), findsOneWidget);

      expect(find.text('Aktif'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Pasif sablonlar aylik toplama dahil edilmez', (tester) async {
      await pumpTemplates(
        tester,
        templates: [
          createTemplate(),
          createTemplate(
            id: 'template002',
            title: 'Pasif fatura',
            amount: 50000,
            isActive: false,
          ),
        ],
      );

      final total = tester.widget<Text>(
        find.byKey(const ValueKey('recurring-template-total')),
      );

      expect(total.data, formatExpenseAmount(80000));

      expect(find.text('1 aktif şablon'), findsOneWidget);

      expect(find.text('1 pasif şablon'), findsOneWidget);
    });

    testWidgets('Sablon sahibi yonetim butonlarini gorur', (tester) async {
      await pumpTemplates(tester);

      expect(find.text('Düzenle'), findsOneWidget);
      expect(find.text('Duraklat'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);
    });

    testWidgets('Diger uye sablonu yonetemez', (tester) async {
      await pumpTemplates(tester, userId: 'userB');

      expect(find.text('Düzenle'), findsNothing);
      expect(find.text('Duraklat'), findsNothing);
      expect(find.text('Sil'), findsNothing);
    });

    testWidgets('Ev yoneticisi baskasinin sablonunu yonetebilir', (
      tester,
    ) async {
      await pumpTemplates(tester, userId: 'userB', isOwner: true);

      expect(find.text('Düzenle'), findsOneWidget);
      expect(find.text('Duraklat'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);
    });

    testWidgets('Pasif sablonda etkinlestirme butonu bulunur', (tester) async {
      await pumpTemplates(tester, templates: [createTemplate(isActive: false)]);

      expect(find.text('Etkinleştir'), findsOneWidget);

      expect(find.text('Duraklat'), findsNothing);
    });

    testWidgets('Duraklat butonu dogru sablonu iletir', (tester) async {
      RecurringBillModel? selected;

      await pumpTemplates(
        tester,
        onToggle: (template) {
          selected = template;
        },
      );

      final button = find.text('Duraklat');

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(selected?.id, 'template001');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Islem sirasinda yeni sablon olusturulamaz', (tester) async {
      var count = 0;

      await pumpTemplates(
        tester,
        busy: true,
        onAdd: () {
          count++;
        },
      );

      await tester.tap(find.text('Şablon Ekle'), warnIfMissed: false);

      await tester.pump();

      expect(count, 0);
      expect(tester.takeException(), isNull);
    });
  });
}

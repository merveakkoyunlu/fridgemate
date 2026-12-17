import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/models/upcoming_bill_model.dart';
import 'package:fridgemate/screens/expenses/expense_list_view.dart';
import 'package:fridgemate/screens/expenses/upcoming_bill_view.dart';

UpcomingBillModel createBill({
  String id = 'bill001',
  int amount = 75000,
  DateTime? dueDate,
}) {
  return UpcomingBillModel(
    id: id,
    houseId: 'house001',
    title: 'Elektrik faturası',
    billType: BillType.electricity,
    amountKurus: amount,
    participantIds: const ['userA', 'userB'],
    dueDate: dueDate ?? DateTime(2026, 12, 18),
    createdBy: 'userA',
    createdAt: DateTime.utc(2026, 12, 1),
    updatedAt: DateTime.utc(2026, 12, 1),
  );
}

Future<void> pumpBills(
  WidgetTester tester, {
  List<UpcomingBillModel>? bills,
  String currentUserId = 'userA',
  bool isOwner = false,
  bool busy = false,
  VoidCallback? onAdd,
  ValueChanged<UpcomingBillModel>? onEdit,
  ValueChanged<UpcomingBillModel>? onDelete,
  ValueChanged<UpcomingBillModel>? onPay,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: UpcomingBillListView(
          bills: bills ?? [createBill()],
          currentUserId: currentUserId,
          isOwner: isOwner,
          now: DateTime(2026, 12, 16),
          busy: busy,
          onAdd: onAdd ?? () {},
          onEdit: onEdit ?? (_) {},
          onDelete: onDelete ?? (_) {},
          onPay: onPay ?? (_) {},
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
  group('Yaklasan fatura arayuzu', () {
    testWidgets('Bos fatura listesi gosterilir', (tester) async {
      await pumpBills(tester, bills: []);

      expect(find.text('Bekleyen fatura bulunmuyor.'), findsOneWidget);

      expect(find.text('Fatura Ekle'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Bekleyen faturanin tutari ve tarihi gosterilir', (
      tester,
    ) async {
      await pumpBills(tester);

      expect(find.text('Elektrik faturası'), findsOneWidget);

      expect(find.text('Son ödeme: 18.12.2026'), findsOneWidget);

      expect(find.text('2 gün kaldı'), findsOneWidget);

      final total = tester.widget<Text>(
        find.byKey(const ValueKey('upcoming-bills-total')),
      );

      expect(total.data, formatExpenseAmount(75000));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Gecikmis fatura uyarisi gosterilir', (tester) async {
      await pumpBills(
        tester,
        bills: [createBill(dueDate: DateTime(2026, 12, 14))],
      );

      expect(find.text('2 gün gecikmiş'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Faturayi olusturan uye duzenleme yetkisine sahiptir', (
      tester,
    ) async {
      await pumpBills(tester);

      expect(find.text('Düzenle'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Diger uye duzenleyemez fakat odeme bildirebilir', (
      tester,
    ) async {
      await pumpBills(tester, currentUserId: 'userB');

      expect(find.text('Düzenle'), findsNothing);
      expect(find.text('Sil'), findsNothing);

      expect(find.text('Ödendi Olarak İşaretle'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Yonetici baskasinin faturasini duzenleyebilir', (
      tester,
    ) async {
      await pumpBills(tester, currentUserId: 'userB', isOwner: true);

      expect(find.text('Düzenle'), findsOneWidget);
      expect(find.text('Sil'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    testWidgets('Odendi butonu dogru fatura kaydini iletir', (tester) async {
      UpcomingBillModel? selectedBill;

      await pumpBills(
        tester,
        onPay: (bill) {
          selectedBill = bill;
        },
      );

      final button = find.text('Ödendi Olarak İşaretle');

      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(selectedBill?.id, 'bill001');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Islem sirasinda yeni odeme engellenir', (tester) async {
      var paymentCount = 0;

      await pumpBills(
        tester,
        busy: true,
        onPay: (_) {
          paymentCount++;
        },
      );

      final button = find.text('Ödendi Olarak İşaretle');

      await tester.ensureVisible(button);
      await tester.tap(button, warnIfMissed: false);
      await tester.pump();

      expect(paymentCount, 0);
      expect(tester.takeException(), isNull);
    });
  });
}

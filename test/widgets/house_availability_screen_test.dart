import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/screens/house/house_availability_screen.dart';

// ==================================================
// 1. TEST YARDIMCI FONKSIYONLARI
// ==================================================

const saveLabel = 'Müsaitlik Bilgilerini Kaydet';

const dayNames = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

Future<void> defaultSaveAction(List<int> days) async {}

Widget buildTestApp({
  List<int> initialDays = const [1, 3, 5],
  Future<void> Function(List<int> days)? onSave,
  void Function(bool? result)? onResult,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: Scaffold(
      body: Builder(
        builder: (context) {
          return Center(
            child: TextButton(
              onPressed: () async {
                final result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => HouseAvailabilityScreen(
                      initialAvailableDays: initialDays,
                      onSave: onSave ?? defaultSaveAction,
                    ),
                  ),
                );

                onResult?.call(result);
              },
              child: const Text('Müsaitlik ekranını aç'),
            ),
          );
        },
      ),
    ),
  );
}

// Test ekranini hazirlar.
Future<void> openScreen(
  WidgetTester tester, {
  List<int> initialDays = const [1, 3, 5],
  Future<void> Function(List<int> days)? onSave,
  void Function(bool? result)? onResult,
}) async {
  await tester.binding.setSurfaceSize(const Size(800, 1200));

  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });

  await tester.pumpWidget(
    buildTestApp(initialDays: initialDays, onSave: onSave, onResult: onResult),
  );

  await tester.tap(find.text('Müsaitlik ekranını aç'));

  await tester.pumpAndSettle();

  expect(find.byType(HouseAvailabilityScreen), findsOneWidget);
}

// Belirtilen gunun secim kutusunu bulur.
Finder findDayTile(String dayName) {
  return find.widgetWithText(CheckboxListTile, dayName);
}

// Gunun secili olup olmadigini kontrol eder.
bool isDaySelected(WidgetTester tester, String dayName) {
  final tile = tester.widget<CheckboxListTile>(findDayTile(dayName));

  return tile.value ?? false;
}

// Gun secimini degistirir.
Future<void> toggleDay(WidgetTester tester, String dayName) async {
  final tile = findDayTile(dayName);

  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();

  await tester.tap(tile);
  await tester.pumpAndSettle();
}

// Belirtilen metni gorunur hale getirir.
Future<void> revealText(WidgetTester tester, String text) async {
  await tester.scrollUntilVisible(
    find.text(text),
    200,
    scrollable: find.byType(Scrollable).first,
  );

  await tester.pumpAndSettle();
}

// Kaydetme butonunu bulur.
Finder findSaveButton([String label = saveLabel]) {
  return find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is FilledButton),
  );
}

// Kaydet butonunun aktif olup olmadigini kontrol eder.
bool isSaveEnabled(WidgetTester tester) {
  final button = tester.widget<FilledButton>(findSaveButton());

  return button.onPressed != null;
}

// Kaydet butonuna tiklar.
Future<void> tapSave(WidgetTester tester) async {
  await revealText(tester, saveLabel);

  final button = findSaveButton();

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();

  // Butonun gercekten tiklanabilir oldugunu dogrula.
  expect(button.hitTestable(), findsOneWidget);

  await tester.tap(button);
  await tester.pump();
}

// DUZELTILDI:
// SnackBar mesajinin kapanmasini bekler.
Future<void> waitForSnackBarToDisappear(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));

  await tester.pumpAndSettle();

  expect(find.byType(SnackBar), findsNothing);
}

// ==================================================
// 2. MUSAITLIK EKRANI TESTLERI
// ==================================================

void main() {
  group('HouseAvailabilityScreen testleri', () {
    // TEST 1
    testWidgets('Kayitli musaitlik gunleri dogru yuklenir', (tester) async {
      await openScreen(tester);

      expect(find.text('Müsaitlik Günlerim'), findsOneWidget);

      expect(find.text('Haftalık Müsaitlik'), findsOneWidget);

      expect(find.text('3 / 7 gün seçildi'), findsOneWidget);

      expect(find.byType(CheckboxListTile), findsNWidgets(7));

      for (var index = 0; index < 7; index++) {
        final expected = [1, 3, 5].contains(index + 1);

        expect(isDaySelected(tester, dayNames[index]), expected);
      }

      await revealText(tester, saveLabel);

      expect(isSaveEnabled(tester), isFalse);
    });

    // TEST 2
    testWidgets('Gun secimi ve secimi kaldirma calisir', (tester) async {
      await openScreen(tester);

      await toggleDay(tester, 'Salı');

      expect(isDaySelected(tester, 'Salı'), isTrue);

      expect(find.text('4 / 7 gün seçildi'), findsOneWidget);

      await toggleDay(tester, 'Pazartesi');

      expect(isDaySelected(tester, 'Pazartesi'), isFalse);

      expect(find.text('3 / 7 gün seçildi'), findsOneWidget);

      await revealText(tester, saveLabel);

      expect(isSaveEnabled(tester), isTrue);
    });

    // TEST 3
    testWidgets('Tumunu sec butonu yedi gunu secer', (tester) async {
      await openScreen(tester);

      await tester.tap(find.text('Tümünü Seç'));

      await tester.pumpAndSettle();

      expect(find.text('7 / 7 gün seçildi'), findsOneWidget);

      for (final day in dayNames) {
        expect(isDaySelected(tester, day), isTrue);
      }

      final button = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Tümünü Seç'),
      );

      expect(button.onPressed, isNull);
    });

    // TEST 4
    testWidgets('Temizle butonu tum secimleri kaldirir', (tester) async {
      await openScreen(tester);

      await tester.tap(find.text('Temizle'));

      await tester.pumpAndSettle();

      expect(find.text('0 / 7 gün seçildi'), findsOneWidget);

      for (final day in dayNames) {
        expect(isDaySelected(tester, day), isFalse);
      }

      const warning =
          'Hiçbir gün seçmediniz. Bu durumda '
          'akıllı görev dağıtımı için müsait bir '
          'gününüz bulunmayacaktır.';

      await revealText(tester, warning);

      expect(find.text(warning), findsOneWidget);
    });

    // TEST 5
    testWidgets('Ilk secimlere donulurse kaydetme pasif olur', (tester) async {
      await openScreen(tester);

      await toggleDay(tester, 'Salı');

      await revealText(tester, saveLabel);

      expect(isSaveEnabled(tester), isTrue);

      await toggleDay(tester, 'Salı');

      await revealText(tester, saveLabel);

      expect(isSaveEnabled(tester), isFalse);
    });

    // TEST 6
    testWidgets('Secilen gunler sirali bicimde servise gonderilir', (
      tester,
    ) async {
      List<int>? receivedDays;
      bool? routeResult;
      var callCount = 0;

      await openScreen(
        tester,
        initialDays: [],
        onSave: (days) async {
          receivedDays = List<int>.from(days);
          callCount++;
        },
        onResult: (result) {
          routeResult = result;
        },
      );

      await toggleDay(tester, 'Pazar');
      await toggleDay(tester, 'Pazartesi');
      await toggleDay(tester, 'Perşembe');

      await tapSave(tester);
      await tester.pumpAndSettle();

      expect(receivedDays, [1, 4, 7]);
      expect(callCount, 1);
      expect(routeResult, isTrue);

      expect(find.byType(HouseAvailabilityScreen), findsNothing);
    });

    // TEST 7
    testWidgets('Bos musaitlik listesi kaydedilebilir', (tester) async {
      List<int>? receivedDays;

      await openScreen(
        tester,
        onSave: (days) async {
          receivedDays = List<int>.from(days);
        },
      );

      await tester.tap(find.text('Temizle'));

      await tester.pumpAndSettle();

      await tapSave(tester);
      await tester.pumpAndSettle();

      expect(receivedDays, isEmpty);

      expect(find.byType(HouseAvailabilityScreen), findsNothing);
    });

    // TEST 8
    testWidgets('Kayit sirasinda butonlar ve gun secimleri pasif olur', (
      tester,
    ) async {
      final completer = Completer<void>();

      var callCount = 0;

      await openScreen(
        tester,
        onSave: (_) {
          callCount++;
          return completer.future;
        },
      );

      await toggleDay(tester, 'Salı');

      await tapSave(tester);

      expect(callCount, 1);

      expect(find.text('Kaydediliyor...'), findsOneWidget);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final saveButton = tester.widget<FilledButton>(
        findSaveButton('Kaydediliyor...'),
      );

      expect(saveButton.onPressed, isNull);

      for (final day in dayNames) {
        final tile = tester.widget<CheckboxListTile>(findDayTile(day));

        expect(tile.onChanged, isNull);
      }

      completer.complete();

      await tester.pumpAndSettle();

      expect(find.byType(HouseAvailabilityScreen), findsNothing);
    });

    // TEST 9 - DUZELTILDI
    testWidgets('Kaydetme hatasi gosterilir ve tekrar denenebilir', (
      tester,
    ) async {
      var callCount = 0;
      List<int>? savedDays;

      await openScreen(
        tester,
        onSave: (days) async {
          callCount++;

          if (callCount == 1) {
            throw StateError('Test hatasi');
          }

          savedDays = List<int>.from(days);
        },
      );

      await toggleDay(tester, 'Salı');

      // Birinci kaydetme islemi hata verecek.
      await tapSave(tester);
      await tester.pumpAndSettle();

      expect(callCount, 1);

      expect(
        find.text(
          'Müsaitlik bilgileri kaydedilemedi. '
          'Lütfen tekrar deneyin.',
        ),
        findsOneWidget,
      );

      expect(find.byType(HouseAvailabilityScreen), findsOneWidget);

      expect(isDaySelected(tester, 'Salı'), isTrue);

      expect(isSaveEnabled(tester), isTrue);

      // DUZELTILDI:
      // Hata mesaji kaydet butonunu engelliyor.
      // Mesajin kapanmasini bekle.
      await waitForSnackBarToDisappear(tester);

      // Kullanici secimleri korunmus olmali.
      expect(isDaySelected(tester, 'Salı'), isTrue);

      expect(isSaveEnabled(tester), isTrue);

      // Ikinci kaydetme islemi basarili olmali.
      await tapSave(tester);
      await tester.pumpAndSettle();

      expect(callCount, 2);

      expect(savedDays, [1, 2, 3, 5]);

      expect(find.byType(HouseAvailabilityScreen), findsNothing);
    });

    // TEST 10
    testWidgets('Degisiklik yoksa onay almadan geri donulur', (tester) async {
      var callCount = 0;

      await openScreen(
        tester,
        onSave: (_) async {
          callCount++;
        },
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);

      expect(find.byType(HouseAvailabilityScreen), findsNothing);

      expect(callCount, 0);
    });

    // TEST 11
    testWidgets('Kaydedilmemis degisikliklerde cikis iptal edilebilir', (
      tester,
    ) async {
      await openScreen(tester);

      await toggleDay(tester, 'Salı');

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Kaydedilmemiş Değişiklikler'), findsOneWidget);

      await tester.tap(find.text('Vazgeç'));

      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);

      expect(find.byType(HouseAvailabilityScreen), findsOneWidget);

      expect(isDaySelected(tester, 'Salı'), isTrue);
    });

    // TEST 12
    testWidgets('Onay verilirse degisiklikler kaydedilmeden cikilir', (
      tester,
    ) async {
      var callCount = 0;

      await openScreen(
        tester,
        onSave: (_) async {
          callCount++;
        },
      );

      await toggleDay(tester, 'Salı');

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Kaydedilmemiş Değişiklikler'), findsOneWidget);

      await tester.tap(find.text('Çık'));
      await tester.pumpAndSettle();

      expect(find.byType(HouseAvailabilityScreen), findsNothing);

      expect(find.byType(AlertDialog), findsNothing);

      expect(callCount, 0);
    });
  });
}

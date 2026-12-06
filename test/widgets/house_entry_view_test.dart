import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/screens/house/house_entry_view.dart';

// ==================================================
// 1. TEST YARDIMCI FONKSIYONLARI
// ==================================================

Future<void> defaultAction(String value) async {}

// Firebase baglantisi olmadan test ekrani olusturur.
Widget buildTestApp({
  Future<void> Function(String name)? onCreateHouse,
  Future<void> Function(String inviteCode)? onJoinHouse,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: Scaffold(
      body: HouseEntryView(
        onCreateHouse: onCreateHouse ?? defaultAction,
        onJoinHouse: onJoinHouse ?? defaultAction,
      ),
    ),
  );
}

// Test ekraninin boyutunu ayarlar.
Future<void> prepareScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1200));

  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });
}

// Butonu gorunur hale getirip tiklar.
Future<void> tapButton(WidgetTester tester, String title) async {
  final button = find.text(title);

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pump();
}

// ==================================================
// 2. EV OLUSTURMA VE KATILMA TESTLERI
// ==================================================

void main() {
  group('HouseEntryView testleri', () {
    // TEST 1
    testWidgets('Ev olusturma ve katilma formlari goruntulenir', (
      tester,
    ) async {
      await prepareScreen(tester);

      await tester.pumpWidget(buildTestApp());

      expect(find.text('Ortak Evim'), findsOneWidget);

      expect(find.text('Yeni Ev Oluştur'), findsOneWidget);

      expect(find.text('Mevcut Eve Katıl'), findsOneWidget);

      expect(find.byType(TextFormField), findsNWidgets(2));

      expect(find.text('Ev Oluştur'), findsOneWidget);

      expect(find.text('Eve Katıl'), findsOneWidget);
    });

    // TEST 2
    testWidgets('Bos ev adi ile ev olusturulamaz', (tester) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onCreateHouse: (_) async {
            callCount++;
          },
        ),
      );

      await tapButton(tester, 'Ev Oluştur');
      await tester.pumpAndSettle();

      expect(find.text('Ev adını girin.'), findsOneWidget);

      expect(callCount, 0);
    });

    // TEST 3
    testWidgets('80 karakterden uzun ev adi reddedilir', (tester) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onCreateHouse: (_) async {
            callCount++;
          },
        ),
      );

      final longName = List.filled(81, 'A').join();

      await tester.enterText(find.byType(TextFormField).first, longName);

      await tapButton(tester, 'Ev Oluştur');
      await tester.pumpAndSettle();

      expect(
        find.text('Ev adı en fazla 80 karakter olabilir.'),
        findsOneWidget,
      );

      expect(callCount, 0);
    });

    // TEST 4
    testWidgets('Gecerli ev adi servise dogru gonderilir', (tester) async {
      await prepareScreen(tester);

      String? receivedName;
      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onCreateHouse: (name) async {
            receivedName = name;
            callCount++;
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, '  Bizim Ev  ');

      await tapButton(tester, 'Ev Oluştur');
      await tester.pumpAndSettle();

      expect(receivedName, 'Bizim Ev');
      expect(callCount, 1);
    });

    // TEST 5
    testWidgets('Bos davet kodu ile eve katilinamaz', (tester) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onJoinHouse: (_) async {
            callCount++;
          },
        ),
      );

      await tapButton(tester, 'Eve Katıl');
      await tester.pumpAndSettle();

      expect(find.text('Davet kodunu girin.'), findsOneWidget);

      expect(callCount, 0);
    });

    // TEST 6
    testWidgets('Gecersiz davet kodu reddedilir', (tester) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onJoinHouse: (_) async {
            callCount++;
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField).last, 'ABC123');

      await tapButton(tester, 'Eve Katıl');
      await tester.pumpAndSettle();

      expect(
        find.text('Geçerli bir 10 karakterli davet kodu girin.'),
        findsOneWidget,
      );

      expect(callCount, 0);
    });

    // TEST 7
    testWidgets('Davet kodu normalize edilerek servise gonderilir', (
      tester,
    ) async {
      await prepareScreen(tester);

      String? receivedCode;
      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onJoinHouse: (code) async {
            receivedCode = code;
            callCount++;
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField).last, '  k7mp9x4r2w  ');

      await tapButton(tester, 'Eve Katıl');
      await tester.pumpAndSettle();

      expect(receivedCode, 'K7MP9X4R2W');
      expect(callCount, 1);
    });

    // TEST 8
    testWidgets('Islem sirasinda iki buton da pasif olur', (tester) async {
      await prepareScreen(tester);

      final completer = Completer<void>();

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onCreateHouse: (_) {
            callCount++;
            return completer.future;
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, 'Bizim Ev');

      await tapButton(tester, 'Ev Oluştur');

      // Islem devam ederken yuklenme gostergesi.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final createButton = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );

      final joinButton = tester.widget<OutlinedButton>(
        find.byType(OutlinedButton),
      );

      expect(createButton.onPressed, isNull);
      expect(joinButton.onPressed, isNull);

      expect(callCount, 1);

      // Sahte servis islemini tamamla.
      completer.complete();

      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);

      final activeCreateButton = tester.widget<FilledButton>(
        find.byType(FilledButton),
      );

      final activeJoinButton = tester.widget<OutlinedButton>(
        find.byType(OutlinedButton),
      );

      expect(activeCreateButton.onPressed, isNotNull);

      expect(activeJoinButton.onPressed, isNotNull);
    });

    // TEST 9
    testWidgets('Ev olusturma hatasi kullaniciya gosterilir', (tester) async {
      await prepareScreen(tester);

      await tester.pumpWidget(
        buildTestApp(
          onCreateHouse: (_) async {
            throw StateError('Test hatasi');
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, 'Bizim Ev');

      await tapButton(tester, 'Ev Oluştur');
      await tester.pumpAndSettle();

      expect(
        find.text('Ev oluşturulamadı. Lütfen tekrar deneyin.'),
        findsOneWidget,
      );
    });

    // TEST 10
    testWidgets('Eve katilma hatasi kullaniciya gosterilir', (tester) async {
      await prepareScreen(tester);

      await tester.pumpWidget(
        buildTestApp(
          onJoinHouse: (_) async {
            throw StateError('Test hatasi');
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField).last, 'K7MP9X4R2W');

      await tapButton(tester, 'Eve Katıl');
      await tester.pumpAndSettle();

      expect(
        find.text('Eve katılınamadı. Lütfen tekrar deneyin.'),
        findsOneWidget,
      );
    });
  });
}

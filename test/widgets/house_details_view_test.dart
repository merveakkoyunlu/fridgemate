import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/models/house_model.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/screens/house/house_details_view.dart';

// ==================================================
// 1. ORNEK TEST VERILERI
// ==================================================

const ownerId = 'owner001';
const memberId = 'member001';

final testHouse = HouseModel(
  id: 'house001',
  name: 'Bizim Ev',
  ownerId: ownerId,
  inviteCode: 'K7MP9X4R2W',
);

final testMembers = [
  HouseMemberModel(
    userId: ownerId,
    houseId: 'house001',
    displayName: 'Ev Yoneticisi',
    role: HouseMemberRole.owner,
    availableDays: [1, 3, 5],
  ),

  HouseMemberModel(
    userId: memberId,
    houseId: 'house001',
    displayName: 'Normal Uye',
    role: HouseMemberRole.member,
    availableDays: [],
  ),
];

// ==================================================
// 2. TEST YARDIMCI FONKSIYONLARI
// ==================================================

Future<void> defaultRenameAction(String name) async {}

Widget buildTestApp({
  String currentUserId = ownerId,
  Future<void> Function(String name)? onRenameHouse,
  VoidCallback? onEditAvailability,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: Scaffold(
      body: HouseDetailsView(
        house: testHouse,
        members: testMembers,
        currentUserId: currentUserId,
        onRenameHouse: onRenameHouse ?? defaultRenameAction,
        onEditAvailability: onEditAvailability ?? () {},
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

// DUZELTILDI:
// Surekli yuklenme animasyonu bulunan durumlarda
// pumpAndSettle yerine kontrollu pump kullanilir.
Future<void> pumpDialogFrames(WidgetTester tester) async {
  await tester.pump();

  await tester.pump(const Duration(milliseconds: 400));

  await tester.pump(const Duration(milliseconds: 400));
}

// Ev adi duzenleme penceresini acar.
Future<void> openRenameDialog(WidgetTester tester) async {
  final button = find.byTooltip('Ev adını düzenle');

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();

  await tester.tap(button);

  // DUZELTILDI:
  // Dialog acikken yuklenme animasyonu devam eder.
  await pumpDialogFrames(tester);

  expect(find.byType(AlertDialog), findsOneWidget);
}

// Duzenleme penceresindeki kaydet butonuna tiklar.
Future<void> tapSaveButton(WidgetTester tester) async {
  await tester.tap(find.text('Kaydet'));

  // DUZELTILDI:
  // Gecersiz giriste dialog acik kalabilecegi icin
  // pumpAndSettle kullanilmaz.
  await pumpDialogFrames(tester);
}

// ==================================================
// 3. EV BILGILERI VE UYELIK TESTLERI
// ==================================================

void main() {
  group('HouseDetailsView testleri', () {
    // TEST 1
    testWidgets('Ev bilgileri ve uye rolleri dogru goruntulenir', (
      tester,
    ) async {
      await prepareScreen(tester);

      await tester.pumpWidget(buildTestApp());

      expect(find.text('Bizim Ev'), findsOneWidget);

      expect(find.text('2 ev üyesi'), findsOneWidget);

      expect(find.text('Ev yöneticisi'), findsOneWidget);

      expect(find.text('Davet Kodu'), findsOneWidget);

      expect(find.text('K7MP9X4R2W'), findsOneWidget);

      expect(find.text('Ev Üyeleri (2)'), findsOneWidget);

      expect(find.text('Ev Yoneticisi (Siz)'), findsOneWidget);

      expect(find.text('Normal Uye'), findsOneWidget);

      expect(find.text('Yönetici'), findsOneWidget);

      expect(find.text('Üye'), findsOneWidget);
    });

    // TEST 2
    testWidgets('Musaitlik gunleri ve eksik musaitlik bilgisi gosterilir', (
      tester,
    ) async {
      await prepareScreen(tester);

      await tester.pumpWidget(buildTestApp());

      for (final day in ['Pt', 'Sa', 'Ça', 'Pe', 'Cu', 'Ct', 'Pa']) {
        expect(find.text(day), findsOneWidget);
      }

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.label == 'Pt: Müsait',
        ),
        findsOneWidget,
      );

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Sa: Müsait değil',
        ),
        findsOneWidget,
      );

      expect(find.text('Müsaitlik bilgisi belirtilmedi.'), findsOneWidget);
    });

    // TEST 3
    testWidgets('Normal uye ev adi duzenleme butonunu goremez', (tester) async {
      await prepareScreen(tester);

      await tester.pumpWidget(buildTestApp(currentUserId: memberId));

      expect(find.text('Ev üyesi'), findsOneWidget);

      expect(find.text('Normal Uye (Siz)'), findsOneWidget);

      expect(find.byTooltip('Ev adını düzenle'), findsNothing);

      expect(find.byTooltip('Davet kodunu kopyala'), findsOneWidget);
    });

    // TEST 4
    testWidgets('Yonetici gecerli ev adini servise gonderebilir', (
      tester,
    ) async {
      await prepareScreen(tester);

      String? receivedName;
      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onRenameHouse: (name) async {
            receivedName = name;
            callCount++;
          },
        ),
      );

      await openRenameDialog(tester);

      expect(find.text('Ev Adını Düzenle'), findsOneWidget);

      // Mevcut ev adinin duzenleme alanina
      // otomatik olarak yuklendigini dogrula.
      final editableText = tester.widget<EditableText>(
        find.descendant(
          of: find.byType(TextFormField),
          matching: find.byType(EditableText),
        ),
      );

      expect(editableText.controller.text, 'Bizim Ev');

      await tester.enterText(find.byType(TextFormField), '  Yeni Evimiz  ');

      await tapSaveButton(tester);

      expect(receivedName, 'Yeni Evimiz');
      expect(callCount, 1);

      expect(find.text('Ev adı güncellendi.'), findsOneWidget);

      expect(find.byType(AlertDialog), findsNothing);
    });

    // TEST 5
    testWidgets('Bos ev adi guncellemesi reddedilir', (tester) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onRenameHouse: (_) async {
            callCount++;
          },
        ),
      );

      await openRenameDialog(tester);

      await tester.enterText(find.byType(TextFormField), '   ');

      await tapSaveButton(tester);

      expect(find.text('Ev adını girin.'), findsOneWidget);

      expect(callCount, 0);

      expect(find.byType(AlertDialog), findsOneWidget);

      // Test tamamlandiktan sonra dialogu kapat.
      await tester.tap(find.text('İptal'));
      await pumpDialogFrames(tester);

      expect(find.byType(AlertDialog), findsNothing);

      expect(callCount, 0);
    });

    // TEST 6
    testWidgets('Ev adi duzenleme islemi iptal edilebilir', (tester) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onRenameHouse: (_) async {
            callCount++;
          },
        ),
      );

      await openRenameDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'Degistirilen Ev');

      await tester.tap(find.text('İptal'));

      await pumpDialogFrames(tester);

      expect(callCount, 0);

      expect(find.byType(AlertDialog), findsNothing);

      expect(find.text('Bizim Ev'), findsOneWidget);
    });

    // TEST 7
    testWidgets('Degismeyen ev adi icin servis cagrilmaz', (tester) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onRenameHouse: (_) async {
            callCount++;
          },
        ),
      );

      await openRenameDialog(tester);
      await tapSaveButton(tester);

      expect(callCount, 0);

      expect(find.byType(AlertDialog), findsNothing);
    });

    // TEST 8
    testWidgets('Ev adi guncelleme hatasi kullaniciya gosterilir', (
      tester,
    ) async {
      await prepareScreen(tester);

      await tester.pumpWidget(
        buildTestApp(
          onRenameHouse: (_) async {
            throw StateError('Test hatasi');
          },
        ),
      );

      await openRenameDialog(tester);

      await tester.enterText(find.byType(TextFormField), 'Yeni Evimiz');

      await tapSaveButton(tester);

      expect(
        find.text('Ev adı güncellenemedi. Lütfen tekrar deneyin.'),
        findsOneWidget,
      );

      expect(find.byType(AlertDialog), findsNothing);
    });

    // TEST 9
    testWidgets('Davet kodu cihaz panosuna dogru gonderilir', (tester) async {
      await prepareScreen(tester);

      String? copiedText;

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      messenger.setMockMethodCallHandler(SystemChannels.platform, (
        MethodCall call,
      ) async {
        if (call.method == 'Clipboard.setData') {
          final arguments = call.arguments as Map;

          copiedText = arguments['text'] as String?;
        }

        return null;
      });

      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.pumpWidget(buildTestApp());

      final copyButton = find.byTooltip('Davet kodunu kopyala');

      await tester.ensureVisible(copyButton);
      await tester.pumpAndSettle();

      await tester.tap(copyButton);
      await tester.pumpAndSettle();

      expect(copiedText, 'K7MP9X4R2W');

      expect(find.text('Davet kodu kopyalandı.'), findsOneWidget);
    });

    // TEST 10
    testWidgets('Musaitlik duzenleme butonu dogru islemi baslatir', (
      tester,
    ) async {
      await prepareScreen(tester);

      var callCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          currentUserId: memberId,
          onEditAvailability: () {
            callCount++;
          },
        ),
      );

      final button = find.text('Müsaitlik Günlerimi Düzenle');

      await tester.ensureVisible(button);
      await tester.pumpAndSettle();

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(callCount, 1);
    });
  });
}

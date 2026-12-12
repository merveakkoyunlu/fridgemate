import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/models/house_model.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/services/house_service.dart';

import 'package:fridgemate/screens/house/house_screen.dart';
import 'package:fridgemate/screens/house/house_entry_view.dart';
import 'package:fridgemate/screens/house/house_details_view.dart';
import 'package:fridgemate/screens/house/house_availability_screen.dart';
import 'package:fridgemate/algorithms/fairness_score.dart';
import 'package:fridgemate/widgets/fairness_score_card.dart';

// ==================================================
// 1. ORNEK TEST VERILERI
// ==================================================

const ownerId = 'owner001';
const memberId = 'member001';
const houseId = 'house001';
const inviteCode = 'K7MP9X4R2W';

final testHouse = HouseModel(
  id: houseId,
  name: 'Bizim Ev',
  ownerId: ownerId,
  inviteCode: inviteCode,
);

final testMembers = [
  HouseMemberModel(
    userId: ownerId,
    houseId: houseId,
    displayName: 'Ev Yoneticisi',
    role: HouseMemberRole.owner,
    availableDays: [1, 3, 5],
  ),
  HouseMemberModel(
    userId: memberId,
    houseId: houseId,
    displayName: 'Normal Uye',
    role: HouseMemberRole.member,
    availableDays: [2, 4, 6],
  ),
];

// ==================================================
// 2. SAHTE HOUSE SERVICE
// ==================================================

class FakeHouseService implements HouseService {
  final String? initialHouseId;

  final StreamController<String?>? membershipController;

  final bool failFirstWatch;
  final bool missingHouse;

  final List<HouseMemberModel> members;

  int watchCallCount = 0;
  int createCallCount = 0;
  int joinCallCount = 0;
  int renameCallCount = 0;
  int availabilityCallCount = 0;

  String? createdHouseName;
  String? receivedInviteCode;

  String? renamedHouseId;
  String? renamedHouseName;

  String? availabilityHouseId;
  List<int>? savedAvailableDays;

  FakeHouseService({
    this.initialHouseId,
    this.membershipController,
    this.failFirstWatch = false,
    this.missingHouse = false,
    List<HouseMemberModel>? members,
  }) : members = members ?? testMembers;

  // Kullanici uyeliginin dinlenmesini taklit eder.
  @override
  Stream<String?> watchCurrentHouseId() {
    watchCallCount++;

    if (failFirstWatch && watchCallCount == 1) {
      return Stream<String?>.error(StateError('Test baglanti hatasi'));
    }

    return membershipController?.stream ??
        Stream<String?>.value(initialHouseId);
  }

  // Ev bilgilerinin dinlenmesini taklit eder.
  @override
  Stream<HouseModel?> watchHouse(String houseId) {
    return Stream<HouseModel?>.value(missingHouse ? null : testHouse);
  }

  // Ev uyelerinin dinlenmesini taklit eder.
  @override
  Stream<List<HouseMemberModel>> watchMembers(String houseId) {
    return Stream<List<HouseMemberModel>>.value(members);
  }

  // Yeni ev olusturma islemini taklit eder.
  @override
  Future<String> createHouse({required String name}) async {
    createCallCount++;
    createdHouseName = name;

    // Firebase uyelik degisikligini taklit eder.
    membershipController?.add(houseId);

    return houseId;
  }

  // Eve katilma islemini taklit eder.
  @override
  Future<String> joinHouse({required String inviteCode}) async {
    joinCallCount++;
    receivedInviteCode = inviteCode;

    membershipController?.add(houseId);

    return houseId;
  }

  // Ev adi guncellemesini taklit eder.
  @override
  Future<void> updateHouseName({
    required String houseId,
    required String name,
  }) async {
    renameCallCount++;

    renamedHouseId = houseId;
    renamedHouseName = name;
  }

  // Musaitlik bilgilerinin kaydedilmesini taklit eder.
  @override
  Future<void> updateAvailability({
    required String houseId,
    required List<int> availableDays,
  }) async {
    availabilityCallCount++;

    availabilityHouseId = houseId;

    savedAvailableDays = List<int>.from(availableDays);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

// ==================================================
// 3. TEST YARDIMCI FONKSIYONLARI
// ==================================================

Widget buildTestApp(
  FakeHouseService service, {
  String currentUserId = ownerId,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: HouseScreen(houseService: service, currentUserId: currentUserId),
  );
}

// Test ekraninin boyutunu ayarlar.
Future<void> prepareScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1600));

  addTearDown(() async {
    await tester.binding.setSurfaceSize(null);
  });
}

// Ekrani sahte servis ile acar.
Future<void> openScreen(
  WidgetTester tester,
  FakeHouseService service, {
  String currentUserId = ownerId,
}) async {
  await prepareScreen(tester);

  await tester.pumpWidget(buildTestApp(service, currentUserId: currentUserId));

  await tester.pumpAndSettle();
}

// Butonu gorunur hale getirir ve tiklar.
Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);

  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();

  expect(finder.hitTestable(), findsOneWidget);

  await tester.tap(finder);
  await tester.pumpAndSettle();
}

// Surekli animasyon iceren dialoglar icin.
Future<void> pumpDialogFrames(WidgetTester tester) async {
  await tester.pump();

  await tester.pump(const Duration(milliseconds: 400));

  await tester.pump(const Duration(milliseconds: 400));
}

// ==================================================
// 4. ANA EV YONETIMI EKRANI TESTLERI
// ==================================================

void main() {
  group('HouseScreen testleri', () {
    testWidgets('Ev yonetiminde adalet skoru dogru ev icin gosterilir', (
      tester,
    ) async {
      final service = FakeHouseService(initialHouseId: houseId);

      final requestedHouseIds = <String>[];

      final result = FairnessScoreResult(
        houseId: houseId,
        referenceTime: DateTime(2026, 12, 12, 12),
        weekStart: DateTime(2026, 12, 7),
        weekEndExclusive: DateTime(2026, 12, 14),
        totalCompletedWeight: 8,
        score: 100,
        members: [
          FairnessMemberResult(
            userId: ownerId,
            displayName: 'Ev Yoneticisi',
            completedWeight: 4,
            actualShare: 0.5,
            idealShare: 0.5,
          ),
          FairnessMemberResult(
            userId: memberId,
            displayName: 'Normal Uye',
            completedWeight: 4,
            actualShare: 0.5,
            idealShare: 0.5,
          ),
        ],
      );

      await prepareScreen(tester);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HouseScreen(
            houseService: service,
            currentUserId: ownerId,
            watchFairnessScore: (requestedHouseId) {
              requestedHouseIds.add(requestedHouseId);

              return Stream<FairnessScoreResult>.value(result);
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(HouseDetailsView), findsOneWidget);

      expect(requestedHouseIds, [houseId]);

      final cardFinder = find.byType(FairnessScoreCard);

      expect(cardFinder, findsOneWidget);

      expect(
        find.descendant(of: cardFinder, matching: find.text('%100')),
        findsOneWidget,
      );

      expect(
        find.descendant(
          of: cardFinder,
          matching: find.text('Ev Yoneticisi (Siz)'),
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('Evi olmayan kullanici icin adalet skoru sorgulanmaz', (
      tester,
    ) async {
      final service = FakeHouseService();

      var fairnessWatchCount = 0;

      await prepareScreen(tester);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HouseScreen(
            houseService: service,
            currentUserId: ownerId,
            watchFairnessScore: (_) {
              fairnessWatchCount++;

              return const Stream<FairnessScoreResult>.empty();
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(HouseEntryView), findsOneWidget);

      expect(find.byType(FairnessScoreCard), findsNothing);

      expect(fairnessWatchCount, 0);

      expect(tester.takeException(), isNull);
    });
    // TEST 1
    testWidgets('Uyelik bilgisi beklenirken yuklenme gosterilir', (
      tester,
    ) async {
      final controller = StreamController<String?>.broadcast();

      addTearDown(() async {
        await controller.close();
      });

      final service = FakeHouseService(membershipController: controller);

      await prepareScreen(tester);

      await tester.pumpWidget(buildTestApp(service));

      // Surekli animasyon oldugu icin
      // pumpAndSettle kullanilmaz.
      await tester.pump();

      expect(find.text('Ev üyeliği kontrol ediliyor...'), findsOneWidget);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      controller.add(null);

      await tester.pumpAndSettle();

      expect(find.byType(HouseEntryView), findsOneWidget);

      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    // TEST 2
    testWidgets('Evi olmayan kullaniciya giris formlari gosterilir', (
      tester,
    ) async {
      final service = FakeHouseService();

      await openScreen(tester, service);

      expect(find.text('Ev Yönetimi'), findsOneWidget);

      expect(find.byType(HouseEntryView), findsOneWidget);

      expect(find.text('Yeni Ev Oluştur'), findsOneWidget);

      expect(find.text('Mevcut Eve Katıl'), findsOneWidget);

      expect(find.byType(HouseDetailsView), findsNothing);
    });

    // TEST 3
    testWidgets('Evi olan kullaniciya ev bilgileri gosterilir', (tester) async {
      final service = FakeHouseService(initialHouseId: houseId);

      await openScreen(tester, service);

      expect(find.byType(HouseDetailsView), findsOneWidget);

      expect(find.text('Bizim Ev'), findsOneWidget);

      expect(find.text('2 ev üyesi'), findsOneWidget);

      expect(find.text('Ev Yoneticisi (Siz)'), findsOneWidget);

      expect(find.text(inviteCode), findsOneWidget);

      expect(find.byType(HouseEntryView), findsNothing);
    });

    // TEST 4
    testWidgets('Uyelik sorgusu hatasi gosterilir ve tekrar denenir', (
      tester,
    ) async {
      final service = FakeHouseService(failFirstWatch: true);

      await openScreen(tester, service);

      expect(find.text('Bir Sorun Oluştu'), findsOneWidget);

      expect(find.text('Ev üyeliği bilgisi alınamadı.'), findsOneWidget);

      expect(service.watchCallCount, 1);

      await tapText(tester, 'Tekrar Dene');

      expect(service.watchCallCount, 2);

      expect(find.byType(HouseEntryView), findsOneWidget);

      expect(find.text('Bir Sorun Oluştu'), findsNothing);
    });

    // TEST 5
    testWidgets('Ev belgesi bulunamazsa hata gosterilir', (tester) async {
      final service = FakeHouseService(
        initialHouseId: houseId,
        missingHouse: true,
      );

      await openScreen(tester, service);

      expect(find.text('Ev bilgileri bulunamadı.'), findsOneWidget);

      expect(find.text('Tekrar Dene'), findsOneWidget);

      expect(find.byType(HouseDetailsView), findsNothing);
    });

    // TEST 6
    testWidgets('Kullanici uyelik listesinde yoksa hata gosterilir', (
      tester,
    ) async {
      final service = FakeHouseService(
        initialHouseId: houseId,
        members: [testMembers.last],
      );

      await openScreen(tester, service, currentUserId: ownerId);

      expect(find.text('Ev üyeliğiniz doğrulanamadı.'), findsOneWidget);

      expect(find.byType(HouseDetailsView), findsNothing);
    });

    // TEST 7
    testWidgets('Ev olusturulunca otomatik olarak detay ekranina gecilir', (
      tester,
    ) async {
      final controller = StreamController<String?>.broadcast();

      addTearDown(() async {
        await controller.close();
      });

      final service = FakeHouseService(membershipController: controller);

      await prepareScreen(tester);

      await tester.pumpWidget(buildTestApp(service));

      controller.add(null);

      await tester.pumpAndSettle();

      expect(find.byType(HouseEntryView), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, '  Bizim Ev  ');

      await tapText(tester, 'Ev Oluştur');

      expect(service.createCallCount, 1);

      expect(service.createdHouseName, 'Bizim Ev');

      expect(find.byType(HouseEntryView), findsNothing);

      expect(find.byType(HouseDetailsView), findsOneWidget);

      expect(find.text('Bizim Ev'), findsOneWidget);
    });

    // TEST 8
    testWidgets('Eve katilinca otomatik olarak detay ekranina gecilir', (
      tester,
    ) async {
      final controller = StreamController<String?>.broadcast();

      addTearDown(() async {
        await controller.close();
      });

      final service = FakeHouseService(membershipController: controller);

      await prepareScreen(tester);

      await tester.pumpWidget(buildTestApp(service, currentUserId: memberId));

      controller.add(null);

      await tester.pumpAndSettle();

      expect(find.byType(HouseEntryView), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, '  k7mp9x4r2w  ');

      await tapText(tester, 'Eve Katıl');

      expect(service.joinCallCount, 1);

      expect(service.receivedInviteCode, inviteCode);

      expect(find.byType(HouseEntryView), findsNothing);

      expect(find.byType(HouseDetailsView), findsOneWidget);

      expect(find.text('Normal Uye (Siz)'), findsOneWidget);

      expect(find.byTooltip('Ev adını düzenle'), findsNothing);
    });

    // TEST 9
    testWidgets('Ev adi guncellemesi dogru ev kimligiyle servise iletilir', (
      tester,
    ) async {
      final service = FakeHouseService(initialHouseId: houseId);

      await openScreen(tester, service);

      await tester.tap(find.byTooltip('Ev adını düzenle'));

      // Dialog arkasindaki yuklenme animasyonu
      // nedeniyle kontrollu pump kullanilir.
      await pumpDialogFrames(tester);

      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Yeni Evimiz');

      await tester.tap(find.text('Kaydet'));

      await pumpDialogFrames(tester);
      await tester.pumpAndSettle();

      expect(service.renameCallCount, 1);

      expect(service.renamedHouseId, houseId);

      expect(service.renamedHouseName, 'Yeni Evimiz');

      expect(find.text('Ev adı güncellendi.'), findsOneWidget);
    });

    // TEST 10
    testWidgets('Musaitlik ekrani acilir ve secimler servise kaydedilir', (
      tester,
    ) async {
      final service = FakeHouseService(initialHouseId: houseId);

      await openScreen(tester, service);

      await tapText(tester, 'Müsaitlik Günlerimi Düzenle');

      expect(find.byType(HouseAvailabilityScreen), findsOneWidget);

      expect(find.text('3 / 7 gün seçildi'), findsOneWidget);

      final monday = find.widgetWithText(CheckboxListTile, 'Pazartesi');

      expect(tester.widget<CheckboxListTile>(monday).value, isTrue);

      final tuesday = find.widgetWithText(CheckboxListTile, 'Salı');

      expect(tester.widget<CheckboxListTile>(tuesday).value, isFalse);

      await tester.ensureVisible(tuesday);
      await tester.pumpAndSettle();

      await tester.tap(tuesday);
      await tester.pumpAndSettle();

      expect(find.text('4 / 7 gün seçildi'), findsOneWidget);

      const saveLabel = 'Müsaitlik Bilgilerini Kaydet';

      await tester.scrollUntilVisible(
        find.text(saveLabel),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.pumpAndSettle();

      await tapText(tester, saveLabel);

      expect(service.availabilityCallCount, 1);

      expect(service.availabilityHouseId, houseId);

      expect(service.savedAvailableDays, [1, 2, 3, 5]);

      expect(find.byType(HouseAvailabilityScreen), findsNothing);

      expect(find.byType(HouseDetailsView), findsOneWidget);

      expect(find.text('Müsaitlik bilgileriniz güncellendi.'), findsOneWidget);
    });
  });
}

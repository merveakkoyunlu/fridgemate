import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/screens/home/main_screen.dart';
import 'package:fridgemate/screens/house/house_screen.dart';
import 'package:fridgemate/screens/house/house_entry_view.dart';
import 'package:fridgemate/screens/profile/profile_screen.dart';
import 'package:fridgemate/services/house_service.dart';

// ==================================================
// 1. SAHTE EV YONETIMI SERVISI
// ==================================================

class FakeHouseService implements HouseService {
  @override
  Stream<String?> watchCurrentHouseId() {
    // Test kullanicisinin henuz bir evi yok.
    return Stream<String?>.value(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

// ==================================================
// 2. TEST YARDIMCI FONKSIYONLARI
// ==================================================

// Test uygulamasini hazirla.
Widget buildTestApp() {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: MainScreen(
      roommateScreen: const Center(child: Text('Test Ev Arkadaşı Ekranı')),

      tasksScreen: const Center(child: Text('Test Görev Ekranı')),

      houseScreen: HouseScreen(
        houseService: FakeHouseService(),
        currentUserId: 'test-user',
      ),
    ),
  );
}

// Hizli erisim kartina tikla.
Future<void> openQuickAccess(WidgetTester tester, String title) async {
  final card = find.text(title);

  await tester.ensureVisible(card);
  await tester.pumpAndSettle();

  await tester.tap(card);
  await tester.pumpAndSettle();
}

// ==================================================
// 3. NAVIGASYON TESTLERI
// ==================================================

void main() {
  group('HomeScreen hizli erisim testleri', () {
    // TEST 1
    testWidgets('Hizli erisim kartlari goruntulenir', (tester) async {
      await tester.pumpWidget(buildTestApp());

      expect(find.text('Hızlı Erişim'), findsOneWidget);

      expect(find.text('Ortak Evim'), findsOneWidget);

      expect(find.text('Ev ve üye yönetimi'), findsOneWidget);

      expect(find.text('Profilim'), findsOneWidget);

      expect(find.text('Kişisel bilgiler ve tercihler'), findsOneWidget);

      await tester.ensureVisible(find.text('Ortak Evim'));

      await tester.pumpAndSettle();

      expect(find.text('Ortak Evim').hitTestable(), findsOneWidget);

      await tester.ensureVisible(find.text('Profilim'));

      await tester.pumpAndSettle();

      expect(find.text('Profilim').hitTestable(), findsOneWidget);
    });

    // TEST 2
    testWidgets('Ortak Evim ekranina gecis yapilir', (tester) async {
      await tester.pumpWidget(buildTestApp());

      await openQuickAccess(tester, 'Ortak Evim');

      expect(find.byType(HouseScreen), findsOneWidget);

      expect(find.text('Ev Yönetimi'), findsOneWidget);

      // Eski taslak ekran yerine gercek
      // ev olusturma ve katilma arayuzu gosterilir.
      expect(find.byType(HouseEntryView), findsOneWidget);

      expect(find.text('Yeni Ev Oluştur'), findsOneWidget);

      // Alt navigasyon yeni ekranda gorunmemeli.
      expect(find.byType(NavigationBar), findsNothing);
    });

    // TEST 3
    testWidgets('Ev yonetiminden ana sayfaya donulur', (tester) async {
      await tester.pumpWidget(buildTestApp());

      await openQuickAccess(tester, 'Ortak Evim');

      expect(find.byType(HouseScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(HouseScreen), findsNothing);

      expect(find.text('Hızlı Erişim'), findsOneWidget);

      expect(find.byType(NavigationBar), findsOneWidget);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 0);
    });

    // TEST 4
    testWidgets('Profilim ekranina gecis yapilir', (tester) async {
      await tester.pumpWidget(buildTestApp());

      await openQuickAccess(tester, 'Profilim');

      expect(find.byType(ProfileScreen), findsOneWidget);

      expect(find.text('Profil'), findsOneWidget);

      expect(find.text('Geliştirme aşamasında'), findsOneWidget);

      // Alt navigasyon yeni ekranda gorunmemeli.
      expect(find.byType(NavigationBar), findsNothing);
    });

    // TEST 5
    testWidgets('Profil ekranindan ana sayfaya donulur', (tester) async {
      await tester.pumpWidget(buildTestApp());

      await openQuickAccess(tester, 'Profilim');

      expect(find.byType(ProfileScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsNothing);

      expect(find.text('Hızlı Erişim'), findsOneWidget);

      expect(find.byType(NavigationBar), findsOneWidget);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 0);
    });
  });
}

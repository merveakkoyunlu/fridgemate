import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/screens/home/main_screen.dart';
import 'package:fridgemate/screens/house/house_screen.dart';
import 'package:fridgemate/screens/house/house_entry_view.dart';
import 'package:fridgemate/services/house_service.dart';

// ==================================================
// 1. SAHTE SERVIS VE PROFIL EKRANI
// ==================================================

class FakeHouseService implements HouseService {
  @override
  Stream<String?> watchCurrentHouseId() {
    return Stream<String?>.value(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

class FakeProfileScreen extends StatelessWidget {
  const FakeProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: const Center(child: Text('Test Profil Ekranı')),
    );
  }
}

// ==================================================
// 2. TEST YARDIMCI FONKSIYONLARI
// ==================================================

Widget buildTestApp() {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: MainScreen(
      currentUserIdProvider: () => null,
      notificationBell: const SizedBox.shrink(),

      roommateScreen: const Center(child: Text('Test Ev Arkadaşı Ekranı')),

      tasksScreen: const Center(child: Text('Test Görev Ekranı')),

      profileScreen: const FakeProfileScreen(),

      houseScreen: HouseScreen(
        houseService: FakeHouseService(),
        currentUserId: 'test-user',
      ),
    ),
  );
}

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

      expect(find.byType(HouseEntryView), findsOneWidget);

      expect(find.text('Yeni Ev Oluştur'), findsOneWidget);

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

      expect(find.byType(FakeProfileScreen), findsOneWidget);

      expect(find.text('Profil'), findsOneWidget);

      expect(find.text('Test Profil Ekranı'), findsOneWidget);

      expect(find.byType(NavigationBar), findsNothing);
    });

    // TEST 5
    testWidgets('Profil ekranindan ana sayfaya donulur', (tester) async {
      await tester.pumpWidget(buildTestApp());

      await openQuickAccess(tester, 'Profilim');

      expect(find.byType(FakeProfileScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(FakeProfileScreen), findsNothing);

      expect(find.text('Hızlı Erişim'), findsOneWidget);

      expect(find.byType(NavigationBar), findsOneWidget);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 0);
    });
  });
}

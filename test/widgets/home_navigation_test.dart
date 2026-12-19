import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/models/user_model.dart';
import 'package:fridgemate/screens/home/main_screen.dart';
import 'package:fridgemate/screens/house/house_screen.dart';
import 'package:fridgemate/screens/house/house_entry_view.dart';
import 'package:fridgemate/services/house_service.dart';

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

Widget buildTestApp() {
  final user = UserModel(
    uid: 'test-user',
    firstName: 'Test',
    lastName: 'Kullanıcı',
    email: 'test@example.com',
  );

  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: MainScreen(
      currentUserIdProvider: () => null,
      userStream: Stream<UserModel>.value(user),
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

Future<void> pumpHome(WidgetTester tester) async {
  await tester.pumpWidget(buildTestApp());
  await tester.pumpAndSettle();
}

Future<void> openHouse(WidgetTester tester) async {
  final button = find.text('Ortak Evim');

  expect(button, findsOneWidget);

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();

  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> openProfile(WidgetTester tester) async {
  final button = find.byTooltip('Profilim');

  expect(button, findsOneWidget);

  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  group('HomeScreen navigasyon testleri', () {
    testWidgets('Ana sayfa ve erisim butonlari goruntulenir', (tester) async {
      await pumpHome(tester);

      expect(find.text('FridgeMate'), findsOneWidget);

      expect(find.text('Merhaba, Test! 👋'), findsOneWidget);

      expect(find.text('Ortak evini oluştur!'), findsOneWidget);

      expect(find.text('Ortak Evim'), findsOneWidget);

      expect(find.byTooltip('Profilim'), findsOneWidget);

      expect(find.byTooltip('Mesajlar'), findsOneWidget);

      await tester.ensureVisible(find.text('Ortak Evim'));
      await tester.pumpAndSettle();

      expect(find.text('Ortak Evim').hitTestable(), findsOneWidget);

      expect(find.byTooltip('Profilim').hitTestable(), findsOneWidget);
    });

    testWidgets('Ortak Evim ekranina gecis yapilir', (tester) async {
      await pumpHome(tester);

      await openHouse(tester);

      expect(find.byType(HouseScreen), findsOneWidget);

      expect(find.text('Ev Yönetimi'), findsOneWidget);

      expect(find.byType(HouseEntryView), findsOneWidget);

      expect(find.text('Yeni Ev Oluştur'), findsOneWidget);

      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('Ev yonetiminden ana sayfaya donulur', (tester) async {
      await pumpHome(tester);

      await openHouse(tester);

      expect(find.byType(HouseScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(HouseScreen), findsNothing);

      expect(find.text('Merhaba, Test! 👋'), findsOneWidget);

      expect(find.text('Ortak Evim'), findsOneWidget);

      expect(find.byType(NavigationBar), findsOneWidget);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 0);
    });

    testWidgets('Profilim ekranina gecis yapilir', (tester) async {
      await pumpHome(tester);

      await openProfile(tester);

      expect(find.byType(FakeProfileScreen), findsOneWidget);

      expect(find.text('Profil'), findsOneWidget);

      expect(find.text('Test Profil Ekranı'), findsOneWidget);

      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('Profil ekranindan ana sayfaya donulur', (tester) async {
      await pumpHome(tester);

      await openProfile(tester);

      expect(find.byType(FakeProfileScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(FakeProfileScreen), findsNothing);

      expect(find.text('Merhaba, Test! 👋'), findsOneWidget);

      expect(find.byTooltip('Profilim'), findsOneWidget);

      expect(find.byType(NavigationBar), findsOneWidget);

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );

      expect(navigationBar.selectedIndex, 0);
    });
  });
}

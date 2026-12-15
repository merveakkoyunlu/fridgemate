import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/core/navigation/main_navigation.dart';
import 'package:fridgemate/screens/home/main_screen.dart';

// Firebase baglantisi gerektirmeyen test ana ekrani.
final testMainScreen = MainScreen(
  currentUserIdProvider: () => null,
  notificationBell: const SizedBox.shrink(),
  roommateScreen: const Center(child: Text('Test Ev Arkadaşı Ekranı')),
  tasksScreen: const Center(child: Text('Test Görev Ekranı')),
);
// Navigasyon testleri icin uygulama.
Widget buildTestApp(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: child,
  );
}

// Alt menudeki ilgili secenegi bul.
Finder findDestination(String label) {
  return find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  );
}

// Alt menuden ekran degistir.
Future<void> selectDestination(WidgetTester tester, String label) async {
  await tester.tap(findDestination(label));
  await tester.pumpAndSettle();
}

// Secili navigasyon indeksini al.
int selectedIndex(WidgetTester tester) {
  return tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
}

void main() {
  group('MainNavigation testleri', () {
    // TEST 1
    testWidgets('Bes navigasyon secenegi goruntulenir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      expect(find.byType(NavigationDestination), findsNWidgets(5));

      expect(findDestination('Ana Sayfa'), findsOneWidget);

      expect(findDestination('Görevler'), findsOneWidget);

      expect(findDestination('Alışveriş'), findsOneWidget);

      expect(findDestination('Giderler'), findsOneWidget);

      expect(findDestination('Ev Arkadaşı'), findsOneWidget);
    });

    // TEST 2
    testWidgets('Baslangicta ana sayfa secilidir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      expect(selectedIndex(tester), 0);

      expect(find.text('Hızlı Erişim').hitTestable(), findsOneWidget);
    });

    // TEST 3
    testWidgets('Gorevler ekranina gecis yapilir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      await selectDestination(tester, 'Görevler');

      expect(selectedIndex(tester), 1);

      expect(find.text('Test Görev Ekranı').hitTestable(), findsOneWidget);
    });

    // TEST 4
    testWidgets('Alisveris ekranina gecis yapilir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      await selectDestination(tester, 'Alışveriş');

      expect(selectedIndex(tester), 2);

      expect(find.text('Alışveriş Listesi').hitTestable(), findsOneWidget);
    });

    // TEST 5
    testWidgets('Giderler ekranina gecis yapilir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      await selectDestination(tester, 'Giderler');

      expect(selectedIndex(tester), 3);

      expect(find.text('Gider Yönetimi').hitTestable(), findsOneWidget);
    });

    // TEST 6
    testWidgets('Ev arkadasi ekranina gecis yapilir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      await selectDestination(tester, 'Ev Arkadaşı');

      expect(selectedIndex(tester), 4);

      expect(
        find.text('Test Ev Arkadaşı Ekranı').hitTestable(),
        findsOneWidget,
      );
    });

    // TEST 7
    testWidgets('Ana sayfaya geri donulebilir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      await selectDestination(tester, 'Görevler');

      await selectDestination(tester, 'Ana Sayfa');

      expect(selectedIndex(tester), 0);

      expect(find.text('Hızlı Erişim').hitTestable(), findsOneWidget);
    });

    // TEST 8
    testWidgets('Secili navigasyon durumu guncellenir', (tester) async {
      await tester.pumpWidget(buildTestApp(testMainScreen));

      await selectDestination(tester, 'Görevler');

      expect(selectedIndex(tester), 1);

      await selectDestination(tester, 'Alışveriş');

      expect(selectedIndex(tester), 2);

      await selectDestination(tester, 'Giderler');

      expect(selectedIndex(tester), 3);

      expect(
        find
            .descendant(
              of: find.byType(NavigationBar),
              matching: find.byIcon(Icons.account_balance_wallet),
            )
            .hitTestable(),
        findsOneWidget,
      );
    });

    // TEST 9
    testWidgets('Sekmeler arasinda ekran durumu korunur', (tester) async {
      const fieldKey = Key('task_input');

      await tester.pumpWidget(
        buildTestApp(
          const MainNavigation(
            homeScreen: Center(child: Text('Test Ana Sayfa')),

            tasksScreen: Center(
              child: TextField(
                key: fieldKey,
                decoration: InputDecoration(labelText: 'Görev adı'),
              ),
            ),

            shoppingScreen: Center(child: Text('Test Alışveriş')),

            expensesScreen: Center(child: Text('Test Giderler')),

            roommateScreen: Center(child: Text('Test Ev Arkadaşı')),
          ),
        ),
      );

      await selectDestination(tester, 'Görevler');

      await tester.enterText(find.byKey(fieldKey), 'Mutfağı temizle');

      FocusManager.instance.primaryFocus?.unfocus();

      await tester.pumpAndSettle();

      // Baska bir ekrana gec.
      await selectDestination(tester, 'Alışveriş');

      // Gorevler ekranina geri don.
      await selectDestination(tester, 'Görevler');

      final editableText = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(fieldKey),
          matching: find.byType(EditableText),
        ),
      );

      // Yazilan metnin korundugunu kontrol et.
      expect(editableText.controller.text, 'Mutfağı temizle');

      expect(selectedIndex(tester), 1);
    });
  });
}

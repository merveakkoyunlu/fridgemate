import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fridgemate/app.dart';
import 'package:fridgemate/models/user_model.dart';
import 'package:fridgemate/screens/home/home_screen.dart';

void main() {
  group('FridgeMate uygulama testleri', () {
    testWidgets('Ana sayfa dogru goruntuleniyor', (WidgetTester tester) async {
      final user = UserModel(
        uid: 'test-user',
        firstName: 'Test',
        lastName: 'Kullanıcı',
        email: 'test@example.com',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            currentUserIdProvider: () => null,
            userStream: Stream<UserModel>.value(user),
            notificationBell: const SizedBox.shrink(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('FridgeMate'), findsWidgets);

      expect(find.text('Merhaba, Test! 👋'), findsOneWidget);

      expect(find.text('Ortak evini oluştur!'), findsOneWidget);

      expect(find.text('Ortak Evim'), findsOneWidget);

      expect(find.byTooltip('Profilim'), findsOneWidget);

      expect(find.byTooltip('Mesajlar'), findsOneWidget);
    });

    testWidgets('Oturum kontrolunde yuklenme ekrani goruntuleniyor', (
      WidgetTester tester,
    ) async {
      final controller = StreamController<User?>.broadcast(sync: true);

      addTearDown(controller.close);

      await tester.pumpWidget(FridgeMateApp(authStream: controller.stream));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('Oturum baglanti hatasi kullaniciya gosteriliyor', (
      WidgetTester tester,
    ) async {
      final controller = StreamController<User?>.broadcast(sync: true);

      addTearDown(controller.close);

      await tester.pumpWidget(FridgeMateApp(authStream: controller.stream));

      controller.addError(StateError('Test baglanti hatasi'));

      await tester.pump();

      expect(find.text('Bir bağlantı hatası oluştu.'), findsOneWidget);
    });
  });
}

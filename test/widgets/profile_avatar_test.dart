import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

import 'package:fridgemate/widgets/profile_avatar.dart';

Widget buildTestApp({
  Stream<Uint8List?>? photoStream,
  IconData fallbackIcon = Icons.person_outline,
  double radius = 23,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: ProfileAvatar(
          photoStream: photoStream,
          fallbackIcon: fallbackIcon,
          radius: radius,
        ),
      ),
    ),
  );
}

Uint8List createTestPhoto() {
  final image = img.Image(width: 50, height: 50);

  img.fill(image, color: img.ColorRgb8(120, 60, 200));

  return img.encodeJpg(image);
}

void main() {
  group('ProfileAvatar widget testleri', () {
    testWidgets('Fotoğraf akışı yoksa varsayılan simge gösterilir', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestApp());

      expect(find.byType(CircleAvatar), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('Yönetici simgesi doğru gösterilir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(fallbackIcon: Icons.admin_panel_settings_outlined),
      );

      expect(find.byIcon(Icons.admin_panel_settings_outlined), findsOneWidget);

      expect(find.byIcon(Icons.person_outline), findsNothing);
    });

    testWidgets('Boş fotoğraf kaydında varsayılan simge gösterilir', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestApp(photoStream: Stream<Uint8List?>.value(null)),
      );

      await tester.pumpAndSettle();

      expect(find.byType(CircleAvatar), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('Sıfır uzunluklu fotoğraf verisi güvenli işlenir', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestApp(photoStream: Stream<Uint8List?>.value(Uint8List(0))),
      );

      await tester.pumpAndSettle();

      expect(find.byType(CircleAvatar), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('Geçerli fotoğraf görüntülenir', (tester) async {
      final photo = createTestPhoto();

      await tester.pumpWidget(
        buildTestApp(photoStream: Stream<Uint8List?>.value(photo)),
      );

      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(ClipOval), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsNothing);

      final image = tester.widget<Image>(find.byType(Image));

      expect(image.image, isA<MemoryImage>());
      expect(image.fit, BoxFit.cover);
    });

    testWidgets('Fotoğraf yükleme hatasında varsayılan simge gösterilir', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildTestApp(
          photoStream: Stream<Uint8List?>.error(
            StateError('Test bağlantı hatası'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.byType(CircleAvatar), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Fotoğraf silindiğinde varsayılan simge geri gelir', (
      tester,
    ) async {
      final controller = StreamController<Uint8List?>();

      addTearDown(controller.close);

      await tester.pumpWidget(buildTestApp(photoStream: controller.stream));

      controller.add(createTestPhoto());

      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);

      controller.add(null);

      await tester.pumpAndSettle();

      expect(find.byType(Image), findsNothing);
      expect(find.byType(CircleAvatar), findsOneWidget);
    });

    testWidgets('Özel avatar yarıçapı doğru uygulanır', (tester) async {
      await tester.pumpWidget(buildTestApp(radius: 35));

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));

      expect(avatar.radius, 35);
    });

    testWidgets('Fotoğraf beklenirken varsayılan simge gösterilir', (
      tester,
    ) async {
      final controller = StreamController<Uint8List?>();

      addTearDown(controller.close);

      await tester.pumpWidget(buildTestApp(photoStream: controller.stream));

      expect(find.byType(CircleAvatar), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Fotoğraf boyutları yarıçapa göre belirlenir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          radius: 30,
          photoStream: Stream<Uint8List?>.value(createTestPhoto()),
        ),
      );

      await tester.pumpAndSettle();

      final image = tester.widget<Image>(find.byType(Image));

      expect(image.width, 60);
      expect(image.height, 60);
    });
  });
}

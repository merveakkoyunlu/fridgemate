import 'package:flutter_test/flutter_test.dart';
import 'package:fridgemate/app.dart';

void main() {
  testWidgets('FridgeMate baslangic ekrani goruntuleniyor', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const FridgeMateApp());

    expect(find.text('FridgeMate'), findsWidgets);

    expect(find.text('Akıllı Ortak Ev Yönetimi'), findsOneWidget);

    expect(find.text('Altyapı başarıyla hazırlandı.'), findsOneWidget);
  });
}

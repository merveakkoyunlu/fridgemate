import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/widgets/app_button.dart';
import 'package:fridgemate/widgets/app_text_field.dart';
import 'package:fridgemate/widgets/app_card.dart';
import 'package:fridgemate/widgets/loading_view.dart';
import 'package:fridgemate/widgets/empty_state.dart';
import 'package:fridgemate/widgets/error_view.dart';
import 'package:fridgemate/widgets/section_header.dart';

// Widget'lari merkezi tema ile test etmek icin
// ortak test ortami.
Widget buildTestApp(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  // ==================================================
  // 1. APP BUTTON TESTLERI
  // ==================================================

  group('AppButton Tests', () {
    testWidgets('Buton metni ve simgesi goruntulenir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppButton(text: 'Kaydet', icon: Icons.save, onPressed: () {}),
        ),
      );

      expect(find.text('Kaydet'), findsOneWidget);
      expect(find.byIcon(Icons.save), findsOneWidget);
      expect(find.byType(ElevatedButton), findsOneWidget);
    });

    testWidgets('Butona tiklandiginda islem calisir', (tester) async {
      int clickCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppButton(
            text: 'Kaydet',
            onPressed: () {
              clickCount++;
            },
          ),
        ),
      );

      await tester.tap(find.text('Kaydet'));
      await tester.pump();

      expect(clickCount, 1);
    });

    testWidgets('Buton turleri dogru olusturulur', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton(
                text: 'Iptal',
                type: AppButtonType.secondary,
                onPressed: () {},
              ),
              AppButton(
                text: 'Detaylar',
                type: AppButtonType.text,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );

      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
    });

    testWidgets('Yuklenme durumunda buton devre disi kalir', (tester) async {
      int clickCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppButton(
            text: 'Kaydet',
            isLoading: true,
            onPressed: () {
              clickCount++;
            },
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));

      expect(button.onPressed, isNull);

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      expect(clickCount, 0);
    });
  });

  // ==================================================
  // 2. APP TEXT FIELD TESTLERI
  // ==================================================

  group('AppTextField Tests', () {
    testWidgets('Metin girisi controller tarafindan tutulur', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildTestApp(
          AppTextField(
            controller: controller,
            label: 'Ad',
            prefixIcon: Icons.person_outline,
          ),
        ),
      );

      expect(find.text('Ad'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Test Kullanici');

      await tester.pump();

      expect(controller.text, 'Test Kullanici');
    });

    testWidgets('Bos alan dogrulama hatasi gosterir', (tester) async {
      final controller = TextEditingController();
      final formKey = GlobalKey<FormState>();

      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: AppTextField(
              controller: controller,
              label: 'Urun adi',
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Bu alan zorunludur.';
                }
                return null;
              },
            ),
          ),
        ),
      );

      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();

      expect(find.text('Bu alan zorunludur.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'Sut');

      expect(formKey.currentState!.validate(), isTrue);
      await tester.pump();

      expect(find.text('Bu alan zorunludur.'), findsNothing);
    });
  });

  // ==================================================
  // 3. APP CARD TESTLERI
  // ==================================================

  group('AppCard Tests', () {
    testWidgets('Kart icerigi goruntulenir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(const AppCard(child: Text('Mutfak temizligi'))),
      );

      expect(find.byType(Card), findsOneWidget);
      expect(find.text('Mutfak temizligi'), findsOneWidget);
    });

    testWidgets('Karta tiklandiginda islem calisir', (tester) async {
      int clickCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppCard(
            onTap: () {
              clickCount++;
            },
            child: const Text('Gorev Detayi'),
          ),
        ),
      );

      await tester.tap(find.text('Gorev Detayi'));
      await tester.pump();

      expect(clickCount, 1);
    });
  });

  // ==================================================
  // 4. LOADING VIEW TESTLERI
  // ==================================================

  group('LoadingView Tests', () {
    testWidgets('Varsayilan yuklenme ekrani goruntulenir', (tester) async {
      await tester.pumpWidget(buildTestApp(const LoadingView()));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      expect(find.text('Yükleniyor...'), findsOneWidget);
      expect(find.text('Lütfen bekleyin.'), findsOneWidget);
    });

    testWidgets('Ozel yuklenme mesaji kullanilabilir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const LoadingView(message: 'Görevler yükleniyor', description: null),
        ),
      );

      expect(find.text('Görevler yükleniyor'), findsOneWidget);

      expect(find.text('Lütfen bekleyin.'), findsNothing);
    });
  });

  // ==================================================
  // 5. EMPTY STATE TESTLERI
  // ==================================================

  group('EmptyState Tests', () {
    testWidgets('Bos veri mesaji goruntulenir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const EmptyState(
            title: 'Henüz görev yok',
            description: 'İlk görevini oluştur.',
          ),
        ),
      );

      expect(find.text('Henüz görev yok'), findsOneWidget);

      expect(find.text('İlk görevini oluştur.'), findsOneWidget);

      expect(find.byType(AppButton), findsNothing);
    });

    testWidgets('Bos veri islem butonu calisir', (tester) async {
      bool actionCalled = false;

      await tester.pumpWidget(
        buildTestApp(
          EmptyState(
            icon: Icons.shopping_cart_outlined,
            title: 'Listen henüz boş',
            description: 'İlk ürünü ekle.',
            actionText: 'Ürün Ekle',
            onAction: () {
              actionCalled = true;
            },
          ),
        ),
      );

      expect(find.text('Ürün Ekle'), findsOneWidget);

      await tester.tap(find.text('Ürün Ekle'));
      await tester.pump();

      expect(actionCalled, isTrue);
    });
  });

  // ==================================================
  // 6. ERROR VIEW TESTLERI
  // ==================================================

  group('ErrorView Tests', () {
    testWidgets('Hata basligi ve mesaji goruntulenir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const ErrorView(
            title: 'Bağlantı hatası',
            message: 'Bilgiler alınamadı.',
          ),
        ),
      );

      expect(find.text('Bağlantı hatası'), findsOneWidget);

      expect(find.text('Bilgiler alınamadı.'), findsOneWidget);

      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      expect(find.text('Tekrar Dene'), findsNothing);
    });

    testWidgets('Tekrar deneme butonu calisir', (tester) async {
      int retryCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          ErrorView(
            onRetry: () {
              retryCount++;
            },
          ),
        ),
      );

      expect(find.text('Tekrar Dene'), findsOneWidget);

      await tester.tap(find.text('Tekrar Dene'));
      await tester.pump();

      expect(retryCount, 1);
    });
  });

  // ==================================================
  // 7. SECTION HEADER TESTLERI
  // ==================================================

  group('SectionHeader Tests', () {
    testWidgets('Baslik ve aciklama goruntulenir', (tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const SectionHeader(
            title: 'Yaklaşan Görevler',
            subtitle: 'Bu haftanın ev görevleri',
          ),
        ),
      );

      expect(find.text('Yaklaşan Görevler'), findsOneWidget);

      expect(find.text('Bu haftanın ev görevleri'), findsOneWidget);

      expect(find.byType(TextButton), findsNothing);
    });

    testWidgets('Bolum basligi islem butonu calisir', (tester) async {
      bool actionCalled = false;

      await tester.pumpWidget(
        buildTestApp(
          SectionHeader(
            title: 'Alışveriş Listesi',
            actionText: 'Tümünü Gör',
            onAction: () {
              actionCalled = true;
            },
          ),
        ),
      );

      expect(find.text('Tümünü Gör'), findsOneWidget);

      expect(find.byIcon(Icons.chevron_right), findsOneWidget);

      await tester.tap(find.text('Tümünü Gör'));
      await tester.pump();

      expect(actionCalled, isTrue);
    });
  });
}

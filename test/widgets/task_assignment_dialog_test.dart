import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/models/task_model.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/screens/tasks/task_assignment_dialog.dart';

// ==================================================
// 1. TEST VERILERININ HAZIRLANMASI
// ==================================================

List<HouseMemberModel> createTestMembers() {
  return [
    HouseMemberModel(
      userId: 'user-1',
      houseId: 'house-1',
      displayName: 'İlayda',
      role: HouseMemberRole.owner,
      availableDays: [1, 3, 5],
    ),
    HouseMemberModel(
      userId: 'user-2',
      houseId: 'house-1',
      displayName: 'Zeynep',
      availableDays: [2, 4, 6],
    ),
    HouseMemberModel(
      userId: 'user-3',
      houseId: 'house-1',
      displayName: 'Merve',
      availableDays: [],
    ),
  ];
}

TaskModel createTestTask({
  String? assignedTo = 'user-2',
  bool completed = false,
}) {
  final now = DateTime.now();

  return TaskModel(
    id: 'task-1',
    houseId: 'house-1',
    title: 'Bulaşıkları yıka',
    description: 'Mutfaktaki bulaşıkları temizle.',
    weight: 3,

    dueDate: now.add(const Duration(days: 2)),

    createdBy: 'user-1',

    assignedTo: assignedTo,

    assignedAt: assignedTo == null
        ? null
        : now.subtract(const Duration(days: 2)),

    status: completed ? TaskStatus.completed : TaskStatus.pending,

    createdAt: now.subtract(const Duration(days: 3)),

    updatedAt: now,

    completedAt: completed ? now.subtract(const Duration(hours: 1)) : null,

    completedBy: completed ? assignedTo : null,
  );
}

// ==================================================
// 2. TEST UYGULAMASI
// ==================================================

Widget buildTestApp({
  required TaskModel task,
  List<HouseMemberModel>? members,
  Future<void> Function(String? userId)? onSave,
  ValueChanged<bool?>? onResult,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: Scaffold(
      body: Builder(
        builder: (context) {
          return Center(
            child: ElevatedButton(
              onPressed: () async {
                final result = await showDialog<bool>(
                  context: context,

                  barrierDismissible: false,

                  builder: (_) => TaskAssignmentDialog(
                    task: task,

                    members: members ?? createTestMembers(),

                    currentUserId: 'user-1',

                    onSave: onSave ?? (_) async {},
                  ),
                );

                onResult?.call(result);
              },

              child: const Text('Atama Penceresini Aç'),
            ),
          );
        },
      ),
    ),
  );
}

// ==================================================
// 3. TEST YARDIMCI FONKSIYONLARI
// ==================================================

Future<void> openAssignmentDialog(
  WidgetTester tester, {
  required TaskModel task,
  List<HouseMemberModel>? members,
  Future<void> Function(String? userId)? onSave,
  ValueChanged<bool?>? onResult,
}) async {
  // Islevsel testlerde genis ekran kullanilir.
  tester.view.physicalSize = const Size(800, 1400);

  tester.view.devicePixelRatio = 1.0;

  addTearDown(tester.view.resetPhysicalSize);

  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    buildTestApp(
      task: task,
      members: members,
      onSave: onSave,
      onResult: onResult,
    ),
  );

  await tester.tap(find.text('Atama Penceresini Aç'));

  await tester.pumpAndSettle();

  expect(find.byType(TaskAssignmentDialog), findsOneWidget);
}

Finder saveButton() {
  return find.widgetWithText(FilledButton, 'Atamayı Kaydet');
}

bool isSaveEnabled(WidgetTester tester) {
  final button = tester.widget<FilledButton>(saveButton());

  return button.onPressed != null;
}

Finder selectedOption(String label) {
  final option = find.ancestor(
    of: find.text(label),
    matching: find.byType(InkWell),
  );

  return find.descendant(
    of: option,
    matching: find.byIcon(Icons.radio_button_checked),
  );
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);

  await tester.ensureVisible(finder);

  await tester.pumpAndSettle();

  await tester.tap(finder);

  await tester.pumpAndSettle();
}

Future<void> selectMember(WidgetTester tester, String label) async {
  await tapVisible(tester, find.text(label));
}

// ==================================================
// 4. WIDGET TESTLERI
// ==================================================

void main() {
  // ==================================================
  // GRUP 1: BASLANGIC DEGERLERI VE UYE BILGILERI
  // ==================================================

  group('TaskAssignmentDialog baslangic degerleri', () {
    // TEST 1
    testWidgets('Mevcut gorev sorumlusu secili olarak gosterilir', (
      tester,
    ) async {
      await openAssignmentDialog(tester, task: createTestTask());

      expect(find.text('Atamayı Yönet'), findsOneWidget);

      expect(find.text('Bulaşıkları yıka'), findsOneWidget);

      expect(find.textContaining('Görev ağırlığı: 3 / 5'), findsOneWidget);

      expect(selectedOption('Zeynep'), findsOneWidget);

      expect(find.text('Mevcut atama'), findsOneWidget);

      // Degisiklik yapilmadigi icin kaydetme
      // butonu devre disi olmalidir.
      expect(isSaveEnabled(tester), isFalse);
    });

    // TEST 2
    testWidgets('Atanmamis gorevde atanmamis secenegi secili gelir', (
      tester,
    ) async {
      await openAssignmentDialog(
        tester,
        task: createTestTask(assignedTo: null),
      );

      expect(find.text('Görev Ata'), findsOneWidget);

      expect(selectedOption('Atanmamış'), findsOneWidget);

      expect(isSaveEnabled(tester), isFalse);
    });

    // TEST 3
    testWidgets('Baska eve ait ve tekrar eden uyeler listelenmez', (
      tester,
    ) async {
      final members = createTestMembers();

      // Ayni uye tekrar eklenir.
      members.add(members.first);

      // Baska eve ait uye eklenir.
      members.add(
        HouseMemberModel(
          userId: 'foreign-user',
          houseId: 'house-2',
          displayName: 'Başka Ev Üyesi',
          availableDays: [1, 2],
        ),
      );

      await openAssignmentDialog(
        tester,
        task: createTestTask(),
        members: members,
      );

      expect(find.text('İlayda (Siz)'), findsOneWidget);

      expect(find.text('Zeynep'), findsOneWidget);

      expect(find.text('Merve'), findsOneWidget);

      expect(find.text('Başka Ev Üyesi'), findsNothing);
    });

    // TEST 4
    testWidgets('Uye musaitlik gunleri dogru gosterilir', (tester) async {
      await openAssignmentDialog(tester, task: createTestTask());

      expect(find.text('İlayda (Siz)'), findsOneWidget);

      expect(find.text('Müsait: Pzt, Çar, Cum'), findsOneWidget);

      expect(find.text('Müsait: Sal, Per, Cmt'), findsOneWidget);

      expect(find.text('Müsaitlik günü belirtilmemiş'), findsOneWidget);
    });
  });

  // ==================================================
  // GRUP 2: GOREV ATAMA ISLEMLERI
  // ==================================================

  group('TaskAssignmentDialog atama islemleri', () {
    // TEST 5
    testWidgets('Atanmamis gorev secilen uyeye atanabilir', (tester) async {
      final savedIds = <String?>[];

      final results = <bool?>[];

      await openAssignmentDialog(
        tester,
        task: createTestTask(assignedTo: null),
        onSave: (userId) async {
          savedIds.add(userId);
        },
        onResult: results.add,
      );

      await selectMember(tester, 'Zeynep');

      expect(selectedOption('Zeynep'), findsOneWidget);

      expect(isSaveEnabled(tester), isTrue);

      await tapVisible(tester, saveButton());

      expect(savedIds, ['user-2']);

      expect(results, [true]);

      expect(find.byType(TaskAssignmentDialog), findsNothing);
    });

    // TEST 6
    testWidgets('Mevcut gorev baska bir uyeye yeniden atanabilir', (
      tester,
    ) async {
      final savedIds = <String?>[];

      final results = <bool?>[];

      await openAssignmentDialog(
        tester,
        task: createTestTask(assignedTo: 'user-2'),
        onSave: (userId) async {
          savedIds.add(userId);
        },
        onResult: results.add,
      );

      await selectMember(tester, 'İlayda (Siz)');

      expect(selectedOption('İlayda (Siz)'), findsOneWidget);

      expect(isSaveEnabled(tester), isTrue);

      await tapVisible(tester, saveButton());

      expect(savedIds, ['user-1']);

      expect(results, [true]);
    });

    // TEST 7
    testWidgets('Mevcut gorev atamasi kaldirilabilir', (tester) async {
      final savedIds = <String?>[];

      final results = <bool?>[];

      await openAssignmentDialog(
        tester,
        task: createTestTask(),
        onSave: (userId) async {
          savedIds.add(userId);
        },
        onResult: results.add,
      );

      await selectMember(tester, 'Atanmamış');

      expect(isSaveEnabled(tester), isTrue);

      await tapVisible(tester, saveButton());

      // Null deger atamanin kaldirilmasi demektir.
      expect(savedIds, [null]);

      expect(results, [true]);

      expect(find.byType(TaskAssignmentDialog), findsNothing);
    });

    // TEST 8
    testWidgets('Eski secime donuldugunde kaydetme yeniden engellenir', (
      tester,
    ) async {
      int saveCount = 0;

      await openAssignmentDialog(
        tester,
        task: createTestTask(assignedTo: 'user-2'),
        onSave: (_) async {
          saveCount++;
        },
      );

      expect(isSaveEnabled(tester), isFalse);

      await selectMember(tester, 'İlayda (Siz)');

      expect(isSaveEnabled(tester), isTrue);

      await selectMember(tester, 'Zeynep');

      expect(isSaveEnabled(tester), isFalse);

      await tester.tap(saveButton(), warnIfMissed: false);

      await tester.pump();

      expect(saveCount, 0);
    });
  });

  // ==================================================
  // GRUP 3: GECERSIZ VE OZEL DURUMLAR
  // ==================================================

  group('TaskAssignmentDialog ozel durumlar', () {
    // TEST 9
    testWidgets('Tamamlanmis gorevin atamasi degistirilemez', (tester) async {
      int saveCount = 0;

      await openAssignmentDialog(
        tester,
        task: createTestTask(completed: true),
        onSave: (_) async {
          saveCount++;
        },
      );

      expect(
        find.textContaining('Tamamlanmış görevlerin ataması'),
        findsOneWidget,
      );

      await tester.tap(find.text('İlayda (Siz)'), warnIfMissed: false);

      await tester.pump();

      expect(selectedOption('Zeynep'), findsOneWidget);

      expect(isSaveEnabled(tester), isFalse);

      expect(saveCount, 0);
    });

    // TEST 10
    testWidgets('Mevcut sorumlu listede yoksa yeni secim istenir', (
      tester,
    ) async {
      final savedIds = <String?>[];

      await openAssignmentDialog(
        tester,
        task: createTestTask(assignedTo: 'missing-user'),
        onSave: (userId) async {
          savedIds.add(userId);
        },
      );

      expect(
        find.textContaining(
          'Mevcut görev sorumlusu üye listesinde bulunamadı.',
        ),
        findsOneWidget,
      );

      expect(isSaveEnabled(tester), isFalse);

      await selectMember(tester, 'Zeynep');

      expect(isSaveEnabled(tester), isTrue);

      expect(
        find.textContaining(
          'Mevcut görev sorumlusu üye listesinde bulunamadı.',
        ),
        findsNothing,
      );

      await tapVisible(tester, saveButton());

      expect(savedIds, ['user-2']);
    });

    // TEST 11
    testWidgets('Ev uyesi yoksa bilgilendirme mesaji gosterilir', (
      tester,
    ) async {
      await openAssignmentDialog(
        tester,
        task: createTestTask(assignedTo: null),
        members: [],
      );

      expect(
        find.textContaining('Atama yapılabilecek ev üyesi bulunamadı.'),
        findsOneWidget,
      );

      expect(find.text('İlayda (Siz)'), findsNothing);

      expect(find.text('Zeynep'), findsNothing);

      expect(isSaveEnabled(tester), isFalse);
    });
  });

  // ==================================================
  // GRUP 4: KAYIT HATALARI
  // ==================================================

  group('TaskAssignmentDialog kayit hatalari', () {
    // TEST 12
    testWidgets('Kayit hatasinda secim korunur ve tekrar denenebilir', (
      tester,
    ) async {
      int saveCount = 0;

      final savedIds = <String?>[];

      final results = <bool?>[];

      await openAssignmentDialog(
        tester,
        task: createTestTask(),
        onSave: (userId) async {
          saveCount++;

          if (saveCount == 1) {
            throw StateError('Test atama hatası');
          }

          savedIds.add(userId);
        },
        onResult: results.add,
      );

      await selectMember(tester, 'İlayda (Siz)');

      await tapVisible(tester, saveButton());

      expect(saveCount, 1);

      expect(find.byType(TaskAssignmentDialog), findsOneWidget);

      expect(
        find.textContaining('Görev ataması kaydedilemedi.'),
        findsOneWidget,
      );

      expect(selectedOption('İlayda (Siz)'), findsOneWidget);

      expect(isSaveEnabled(tester), isTrue);

      expect(results, isEmpty);

      // Ikinci kayit denemesi basarili olur.
      await tapVisible(tester, saveButton());

      expect(saveCount, 2);

      expect(savedIds, ['user-1']);

      expect(results, [true]);

      expect(find.byType(TaskAssignmentDialog), findsNothing);
    });
  });

  // ==================================================
  // GRUP 5: ISLEM GUVENLIGI VE IPTAL
  // ==================================================

  group('TaskAssignmentDialog islem guvenligi', () {
    // TEST 13
    testWidgets(
      'Kayit sirasinda ikinci islem ve pencere kapanmasi engellenir',
      (tester) async {
        int saveCount = 0;

        final completer = Completer<void>();

        final savedIds = <String?>[];

        final results = <bool?>[];

        await openAssignmentDialog(
          tester,
          task: createTestTask(),
          onSave: (userId) {
            saveCount++;

            savedIds.add(userId);

            return completer.future;
          },
          onResult: results.add,
        );

        await selectMember(tester, 'İlayda (Siz)');

        await tester.ensureVisible(saveButton());

        await tester.pumpAndSettle();

        await tester.tap(saveButton());

        // Yuklenme animasyonu devam ettigi icin
        // burada pumpAndSettle kullanilmaz.
        await tester.pump();

        expect(saveCount, 1);

        final busyButton = find.widgetWithText(FilledButton, 'Kaydediliyor...');

        expect(busyButton, findsOneWidget);

        expect(tester.widget<FilledButton>(busyButton).onPressed, isNull);

        final cancelButton = find.widgetWithText(TextButton, 'İptal');

        expect(tester.widget<TextButton>(cancelButton).onPressed, isNull);

        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        await tester.tap(busyButton, warnIfMissed: false);

        await tester.pump();

        expect(saveCount, 1);

        // Kayit devam ederken uye secimi
        // degistirilememelidir.
        await tester.ensureVisible(find.text('Merve'));

        await tester.pump();

        await tester.tap(find.text('Merve'), warnIfMissed: false);

        await tester.pump();

        expect(selectedOption('İlayda (Siz)'), findsOneWidget);

        // Sistem geri tusu pencereyi kapatmamalidir.
        await tester.binding.handlePopRoute();

        await tester.pump();

        expect(find.byType(TaskAssignmentDialog), findsOneWidget);

        expect(results, isEmpty);

        // Kayit islemini tamamla.
        completer.complete();

        await tester.pumpAndSettle();

        expect(saveCount, 1);

        expect(savedIds, ['user-1']);

        expect(results, [true]);

        expect(find.byType(TaskAssignmentDialog), findsNothing);
      },
    );

    // TEST 14
    testWidgets('Iptal edildiginde atama kaydedilmez', (tester) async {
      int saveCount = 0;

      final results = <bool?>[];

      await openAssignmentDialog(
        tester,
        task: createTestTask(),
        onSave: (_) async {
          saveCount++;
        },
        onResult: results.add,
      );

      await selectMember(tester, 'İlayda (Siz)');

      expect(isSaveEnabled(tester), isTrue);

      await tapVisible(tester, find.text('İptal'));

      expect(saveCount, 0);

      expect(results, [false]);

      expect(find.byType(TaskAssignmentDialog), findsNothing);

      expect(find.text('Atama Penceresini Aç'), findsOneWidget);
    });
  });
}

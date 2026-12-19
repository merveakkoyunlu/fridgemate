import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/models/task_model.dart';
import 'package:fridgemate/screens/tasks/task_card.dart';

// ==================================================
// 1. TEST GOREVI OLUSTURMA
// ==================================================

TaskModel createTestTask({
  String id = 'task-1',
  String title = 'Bulaşıkları yıka',
  String description = 'Mutfaktaki bulaşıkları temizle.',
  int weight = 3,
  String createdBy = 'user-1',
  String? assignedTo = 'user-2',
  DateTime? dueDate,
  bool completed = false,
}) {
  final now = DateTime.now();

  return TaskModel(
    id: id,
    houseId: 'house-1',
    title: title,
    description: description,
    weight: weight,

    dueDate: dueDate ?? now.add(const Duration(days: 2)),

    createdBy: createdBy,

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
// 2. TEST UYGULAMASINI OLUSTURMA
// ==================================================

Widget buildTestApp({
  required TaskModel task,
  String currentUserId = 'user-1',
  bool isHouseOwner = false,
  String? assignedMemberName = 'Zeynep',
  bool isBusy = false,
  VoidCallback? onEdit,
  VoidCallback? onAssign,
  VoidCallback? onDelete,
  VoidCallback? onComplete,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),

        child: TaskCard(
          task: task,

          currentUserId: currentUserId,

          isHouseOwner: isHouseOwner,

          assignedMemberName: assignedMemberName,

          isBusy: isBusy,

          onEdit: onEdit ?? () {},

          onAssign: onAssign ?? () {},

          onDelete: onDelete ?? () {},

          onComplete: onComplete ?? () {},
        ),
      ),
    ),
  );
}

// ==================================================
// 3. TEST YARDIMCI FONKSIYONLARI
// ==================================================

Future<void> openTaskMenu(WidgetTester tester) async {
  final menu = find.byTooltip('Görev işlemleri');

  expect(menu, findsOneWidget);

  await tester.tap(menu);

  await tester.pumpAndSettle();
}

Finder findRichTextContaining(String text) {
  return find.textContaining(text, findRichText: true);
}

// ==================================================
// 4. WIDGET TESTLERI
// ==================================================

void main() {
  // ==================================================
  // GRUP 1: GOREV BILGILERININ GOSTERILMESI
  // ==================================================

  group('TaskCard gorev bilgileri', () {
    // TEST 1
    testWidgets('Gorev basligi aciklamasi ve agirligi gosterilir', (
      tester,
    ) async {
      final task = createTestTask();

      await tester.pumpWidget(buildTestApp(task: task));

      expect(find.text(task.title), findsOneWidget);

      expect(find.text(task.description), findsOneWidget);

      expect(find.textContaining('3 / 5'), findsOneWidget);

      expect(find.text('Bekliyor'), findsOneWidget);

      expect(findRichTextContaining('Son tarih:'), findsOneWidget);
    });

    // TEST 2
    testWidgets('Kullaniciya atanmis gorevde Siz ifadesi gosterilir', (
      tester,
    ) async {
      final task = createTestTask(assignedTo: 'user-1');

      await tester.pumpWidget(
        buildTestApp(
          task: task,
          currentUserId: 'user-1',
          assignedMemberName: 'İlayda',
        ),
      );

      expect(findRichTextContaining('İlayda (Siz)'), findsOneWidget);
    });

    // TEST 3
    testWidgets('Baska uyeye atanmis gorevin sorumlusu gosterilir', (
      tester,
    ) async {
      final task = createTestTask(assignedTo: 'user-2');

      await tester.pumpWidget(
        buildTestApp(
          task: task,
          currentUserId: 'user-1',
          assignedMemberName: 'Zeynep',
        ),
      );

      expect(findRichTextContaining('Zeynep'), findsOneWidget);

      expect(findRichTextContaining('Zeynep (Siz)'), findsNothing);
    });

    // TEST 4
    testWidgets('Atanmamis gorevin durumu dogru gosterilir', (tester) async {
      final task = createTestTask(assignedTo: null);

      await tester.pumpWidget(
        buildTestApp(task: task, assignedMemberName: null),
      );

      expect(find.text('Atanmamış'), findsOneWidget);

      expect(find.text('Tamamla'), findsNothing);
    });

    // TEST 5
    testWidgets('Son tarihi gecmis gorev gecikmis olarak gosterilir', (
      tester,
    ) async {
      final task = createTestTask(
        dueDate: DateTime.now().subtract(const Duration(days: 1)),
      );

      await tester.pumpWidget(buildTestApp(task: task));

      expect(find.text('Gecikmiş'), findsOneWidget);

      expect(find.text('Bekliyor'), findsNothing);
    });

    // TEST 6
    testWidgets('Tamamlanmis gorev bilgileri dogru gosterilir', (tester) async {
      final task = createTestTask(assignedTo: 'user-1', completed: true);

      await tester.pumpWidget(
        buildTestApp(
          task: task,
          isHouseOwner: true,
          assignedMemberName: 'İlayda',
        ),
      );

      expect(find.text('Tamamlandı'), findsOneWidget);

      await tester.tap(find.text(task.title));
      await tester.pumpAndSettle();

      expect(findRichTextContaining('Tamamlanma zamanı:'), findsOneWidget);

      expect(find.text('Tamamla'), findsNothing);

      expect(find.byTooltip('Görev işlemleri'), findsNothing);
    });
  });

  // ==================================================
  // GRUP 2: KULLANICI YETKILERI
  // ==================================================

  group('TaskCard kullanici yetkileri', () {
    // TEST 7
    testWidgets('Ev sahibi baskasinin gorevini yonetebilir', (tester) async {
      final task = createTestTask(createdBy: 'user-2', assignedTo: 'user-2');

      await tester.pumpWidget(
        buildTestApp(task: task, currentUserId: 'user-1', isHouseOwner: true),
      );

      await openTaskMenu(tester);

      expect(find.text('Düzenle'), findsOneWidget);

      expect(find.text('Atamayı yönet'), findsOneWidget);

      expect(find.text('Sil'), findsOneWidget);

      // Ev sahibi olsa bile baskasina atanmis
      // gorevi tamamlayamaz.
      expect(find.text('Tamamla'), findsNothing);
    });

    // TEST 8
    testWidgets('Normal uye kendi olusturdugu gorevi yonetebilir', (
      tester,
    ) async {
      final task = createTestTask(createdBy: 'user-1', assignedTo: null);

      await tester.pumpWidget(
        buildTestApp(task: task, currentUserId: 'user-1', isHouseOwner: false),
      );

      await openTaskMenu(tester);

      expect(find.text('Düzenle'), findsOneWidget);

      expect(find.text('Görev ata'), findsOneWidget);

      expect(find.text('Sil'), findsOneWidget);
    });

    // TEST 9
    testWidgets('Yetkisiz uye gorevi degistiremez veya tamamlayamaz', (
      tester,
    ) async {
      final task = createTestTask(createdBy: 'user-1', assignedTo: 'user-2');

      await tester.pumpWidget(
        buildTestApp(task: task, currentUserId: 'user-3', isHouseOwner: false),
      );

      expect(find.byTooltip('Görev işlemleri'), findsNothing);

      expect(find.text('Tamamla'), findsNothing);
    });

    // TEST 10
    testWidgets('Gorev sorumlusu gorevi tamamlayabilir', (tester) async {
      final task = createTestTask(createdBy: 'user-1', assignedTo: 'user-2');

      await tester.pumpWidget(
        buildTestApp(task: task, currentUserId: 'user-2', isHouseOwner: false),
      );

      expect(find.text('Tamamla'), findsOneWidget);

      // Gorevi tamamlayabilir ancak olusturan
      // veya ev sahibi olmadigi icin yonetemez.
      expect(find.byTooltip('Görev işlemleri'), findsNothing);
    });
  });

  // ==================================================
  // GRUP 3: BUTON VE MENU ISLEMLERI
  // ==================================================

  group('TaskCard kullanici islemleri', () {
    // TEST 11
    testWidgets('Duzenle secenegi dogru callback metodunu cagirir', (
      tester,
    ) async {
      int editCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          task: createTestTask(),
          onEdit: () {
            editCount++;
          },
        ),
      );

      await openTaskMenu(tester);

      await tester.tap(find.text('Düzenle'));

      await tester.pumpAndSettle();

      expect(editCount, 1);
    });

    // TEST 12
    testWidgets('Gorev ata secenegi dogru callback metodunu cagirir', (
      tester,
    ) async {
      int assignCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          task: createTestTask(assignedTo: null),
          onAssign: () {
            assignCount++;
          },
        ),
      );

      await openTaskMenu(tester);

      await tester.tap(find.text('Görev ata'));

      await tester.pumpAndSettle();

      expect(assignCount, 1);
    });

    // TEST 13
    testWidgets('Sil secenegi dogru callback metodunu cagirir', (tester) async {
      int deleteCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          task: createTestTask(),
          onDelete: () {
            deleteCount++;
          },
        ),
      );

      await openTaskMenu(tester);

      await tester.tap(find.text('Sil'));

      await tester.pumpAndSettle();

      expect(deleteCount, 1);
    });

    // TEST 14
    testWidgets('Tamamla butonu dogru callback metodunu cagirir', (
      tester,
    ) async {
      int completeCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          task: createTestTask(assignedTo: 'user-1'),
          currentUserId: 'user-1',
          assignedMemberName: 'İlayda',
          onComplete: () {
            completeCount++;
          },
        ),
      );

      await tester.tap(find.text('Tamamla'));

      await tester.pumpAndSettle();

      expect(completeCount, 1);
    });
  });

  // ==================================================
  // GRUP 4: ISLEM GUVENLIGI
  // ==================================================

  group('TaskCard islem guvenligi', () {
    // TEST 15
    testWidgets('Islem sirasinda tamamla butonu devre disi kalir', (
      tester,
    ) async {
      int completeCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          task: createTestTask(assignedTo: 'user-1'),
          currentUserId: 'user-1',
          assignedMemberName: 'İlayda',
          isBusy: true,

          onComplete: () {
            completeCount++;
          },
        ),
      );

      expect(find.text('İşlem yapılıyor...'), findsOneWidget);

      expect(find.text('Tamamla'), findsNothing);

      final buttonFinder = find.ancestor(
        of: find.text('İşlem yapılıyor...'),
        matching: find.byWidgetPredicate((widget) => widget is ElevatedButton),
      );

      expect(buttonFinder, findsOneWidget);

      final button = tester.widget<ElevatedButton>(buttonFinder);

      // Butonun gercekten devre disi oldugunu
      // kontrol eder.
      expect(button.onPressed, isNull);

      await tester.tap(buttonFinder, warnIfMissed: false);

      await tester.pump();

      expect(completeCount, 0);
    });
  });
}

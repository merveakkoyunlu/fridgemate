import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/models/task_model.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/screens/tasks/task_form_screen.dart';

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
  ];
}

DateTime createFutureDueDate() {
  final now = DateTime.now();

  return DateTime(now.year, now.month, now.day + 2, 14, 30);
}

TaskModel createExistingTask({DateTime? dueDate}) {
  final now = DateTime.now();

  return TaskModel(
    id: 'task-1',
    houseId: 'house-1',
    title: 'Bulaşıkları yıka',
    description: 'Mutfaktaki bulaşıkları temizle.',
    weight: 4,
    dueDate: dueDate ?? createFutureDueDate(),
    createdBy: 'user-1',
    assignedTo: 'user-2',
    assignedAt: now.subtract(const Duration(days: 2)),
    createdAt: now.subtract(const Duration(days: 3)),
    updatedAt: now,
  );
}

// ==================================================
// 2. TEST UYGULAMASI
// ==================================================

Widget buildTestApp({
  TaskModel? initialTask,
  Future<void> Function(TaskFormData data)? onSave,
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
                final result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute<bool>(
                    builder: (_) => TaskFormScreen(
                      initialTask: initialTask,
                      members: createTestMembers(),
                      currentUserId: 'user-1',
                      onSave: onSave ?? (_) async {},
                    ),
                  ),
                );

                onResult?.call(result);
              },
              child: const Text('Formu Aç'),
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

Finder titleField() {
  return find.byType(TextFormField).at(0);
}

Finder descriptionField() {
  return find.byType(TextFormField).at(1);
}

Finder weightChip(int weight) {
  return find.byType(ChoiceChip).at(weight - 1);
}

Finder saveButton({bool editing = false}) {
  return find.text(editing ? 'Değişiklikleri Kaydet' : 'Görevi Oluştur');
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);

  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();

  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openForm(
  WidgetTester tester, {
  TaskModel? initialTask,
  Future<void> Function(TaskFormData data)? onSave,
  ValueChanged<bool?>? onResult,
}) async {
  // Islevsel testlerde form alanlarina kolay erisim
  // icin genis bir test goruntusu kullanilir.
  tester.view.physicalSize = const Size(800, 1600);

  tester.view.devicePixelRatio = 1.0;

  addTearDown(tester.view.resetPhysicalSize);

  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    buildTestApp(initialTask: initialTask, onSave: onSave, onResult: onResult),
  );

  await tester.tap(find.text('Formu Aç'));

  await tester.pumpAndSettle();

  expect(find.byType(TaskFormScreen), findsOneWidget);
}

Future<void> enterTaskTitle(WidgetTester tester, String title) async {
  await tester.ensureVisible(titleField());

  await tester.enterText(titleField(), title);

  FocusManager.instance.primaryFocus?.unfocus();

  await tester.pumpAndSettle();
}

Future<void> enterDescription(WidgetTester tester, String description) async {
  await tester.ensureVisible(descriptionField());

  await tester.enterText(descriptionField(), description);

  FocusManager.instance.primaryFocus?.unfocus();

  await tester.pumpAndSettle();
}

// Tarih secicinin acildigini kontrol eder ve
// secilen tarihin forma donmesini simule eder.
Future<void> selectDate(WidgetTester tester, DateTime date) async {
  await tapVisible(tester, find.text('Tarih seçiniz'));

  final dialog = find.byType(DatePickerDialog);

  expect(dialog, findsOneWidget);

  Navigator.of(tester.element(dialog))
      .pop<DateTime>(DateTime(date.year, date.month, date.day));

  await tester.pumpAndSettle();
}

// Saat secicinin sonucunu forma iletir.
Future<void> selectTime(WidgetTester tester, TimeOfDay time) async {
  await tapVisible(tester, find.text('Saat seçiniz'));

  final dialog = find.byType(TimePickerDialog);

  expect(dialog, findsOneWidget);

  Navigator.of(tester.element(dialog)).pop<TimeOfDay>(time);

  await tester.pumpAndSettle();
}

Future<void> selectDueDate(WidgetTester tester, DateTime date) async {
  await selectDate(tester, date);

  await selectTime(tester, TimeOfDay(hour: date.hour, minute: date.minute));
}

// ==================================================
// 4. WIDGET TESTLERI
// ==================================================

void main() {
  // ==================================================
  // GRUP 1: FORM BASLANGIC DEGERLERI
  // ==================================================

  group('TaskFormScreen baslangic degerleri', () {
    // TEST 1
    testWidgets('Yeni gorev formu varsayilan degerlerle acilir', (
      tester,
    ) async {
      await openForm(tester);

      expect(
        tester.widget<TextFormField>(titleField()).controller?.text,
        isEmpty,
      );

      expect(
        tester.widget<TextFormField>(descriptionField()).controller?.text,
        isEmpty,
      );

      expect(find.byType(ChoiceChip), findsNWidgets(5));

      final defaultWeight = tester.widget<ChoiceChip>(weightChip(3));

      expect(defaultWeight.selected, isTrue);

      expect(find.text('Tarih seçiniz'), findsOneWidget);

      expect(find.text('Saat seçiniz'), findsOneWidget);

      expect(find.byType(DropdownButton<String>), findsOneWidget);

      expect(saveButton(), findsOneWidget);
    });

    // TEST 2
    testWidgets('Duzenleme formunda mevcut gorev bilgileri gosterilir', (
      tester,
    ) async {
      final task = createExistingTask();

      await openForm(tester, initialTask: task);

      expect(
        tester.widget<TextFormField>(titleField()).controller?.text,
        task.title,
      );

      expect(
        tester.widget<TextFormField>(descriptionField()).controller?.text,
        task.description,
      );

      expect(tester.widget<ChoiceChip>(weightChip(4)).selected, isTrue);

      expect(find.text('Tarih seçiniz'), findsNothing);

      expect(find.text('Saat seçiniz'), findsNothing);

      expect(saveButton(editing: true), findsOneWidget);

      // Duzenleme formunda atama ayri
      // pencereden yonetilmektedir.
      expect(find.byType(DropdownButton<String>), findsNothing);
    });
  });

  // ==================================================
  // GRUP 2: FORM DOGRULAMA
  // ==================================================

  group('TaskFormScreen form dogrulama', () {
    // TEST 3
    testWidgets('Bosluklardan olusan baslik kabul edilmez', (tester) async {
      int saveCount = 0;

      await openForm(
        tester,
        onSave: (_) async {
          saveCount++;
        },
      );

      await enterTaskTitle(tester, '   ');

      await tapVisible(tester, saveButton());

      final fieldState = tester.state<FormFieldState<String>>(titleField());

      expect(fieldState.hasError, isTrue);

      expect(saveCount, 0);

      expect(find.byType(TaskFormScreen), findsOneWidget);
    });

    // TEST 4
    testWidgets('Tarih ve saat secilmeden gorev kaydedilemez', (tester) async {
      int saveCount = 0;

      await openForm(
        tester,
        onSave: (_) async {
          saveCount++;
        },
      );

      await enterTaskTitle(tester, 'Evi temizle');

      await tapVisible(tester, saveButton());

      expect(saveCount, 0);

      expect(find.byType(TaskFormScreen), findsOneWidget);
    });

    // TEST 5
    testWidgets('Yalnizca tarih secilmesi kayit icin yeterli degildir', (
      tester,
    ) async {
      int saveCount = 0;

      await openForm(
        tester,
        onSave: (_) async {
          saveCount++;
        },
      );

      await enterTaskTitle(tester, 'Evi süpür');

      await selectDate(tester, createFutureDueDate());

      await tapVisible(tester, saveButton());

      expect(saveCount, 0);

      expect(find.byType(TaskFormScreen), findsOneWidget);
    });
  });

  // ==================================================
  // GRUP 3: GOREV AGIRLIGI SECIMI
  // ==================================================

  group('TaskFormScreen agirlik secimi', () {
    // TEST 6
    testWidgets('Farkli agirlik secildiginde secim guncellenir', (
      tester,
    ) async {
      await openForm(tester);

      expect(tester.widget<ChoiceChip>(weightChip(3)).selected, isTrue);

      await tapVisible(tester, weightChip(5));

      expect(tester.widget<ChoiceChip>(weightChip(5)).selected, isTrue);

      expect(tester.widget<ChoiceChip>(weightChip(3)).selected, isFalse);

      await tapVisible(tester, weightChip(1));

      expect(tester.widget<ChoiceChip>(weightChip(1)).selected, isTrue);

      expect(tester.widget<ChoiceChip>(weightChip(5)).selected, isFalse);
    });
  });

  // ==================================================
  // GRUP 4: YENI GOREV OLUSTURMA
  // ==================================================

  group('TaskFormScreen gorev olusturma', () {
    // TEST 7
    testWidgets('Gecerli form dogru verilerle kaydedilir', (tester) async {
      final savedData = <TaskFormData>[];

      final results = <bool?>[];

      final dueDate = createFutureDueDate();

      await openForm(
        tester,
        onSave: (data) async {
          savedData.add(data);
        },
        onResult: results.add,
      );

      await enterTaskTitle(tester, '  Mutfağı temizle  ');

      await enterDescription(tester, '  Tezgahı ve lavaboyu temizle.  ');

      await tapVisible(tester, weightChip(5));

      await selectDueDate(tester, dueDate);

      await tapVisible(tester, saveButton());

      expect(savedData, hasLength(1));

      final data = savedData.single;

      expect(data.title, 'Mutfağı temizle');

      expect(data.description, 'Tezgahı ve lavaboyu temizle.');

      expect(data.weight, 5);

      expect(data.dueDate, dueDate);

      expect(data.assignedTo, isNull);

      expect(results, [true]);

      expect(find.byType(TaskFormScreen), findsNothing);
    });

    // TEST 8
    testWidgets('Secilen ev uyesinin kimligi kayit verisine eklenir', (
      tester,
    ) async {
      final savedData = <TaskFormData>[];

      await openForm(
        tester,
        onSave: (data) async {
          savedData.add(data);
        },
      );

      await enterTaskTitle(tester, 'Çöpleri çıkar');

      await selectDueDate(tester, createFutureDueDate());

      final dropdown = find.byType(DropdownButton<String>);

      await tapVisible(tester, dropdown);

      await tester.tap(find.text('Zeynep').last);

      await tester.pumpAndSettle();

      await tapVisible(tester, saveButton());

      expect(savedData, hasLength(1));

      expect(savedData.single.assignedTo, 'user-2');

      expect(savedData.single.weight, 3);

      expect(savedData.single.description, isEmpty);
    });
  });

  // ==================================================
  // GRUP 5: MEVCUT GOREVI DUZENLEME
  // ==================================================

  group('TaskFormScreen gorev duzenleme', () {
    // TEST 9
    testWidgets('Duzenlemede yeni bilgiler kaydedilir ve eski tarih korunur', (
      tester,
    ) async {
      final originalDueDate = DateTime.now().subtract(const Duration(days: 1));

      final task = createExistingTask(dueDate: originalDueDate);

      final savedData = <TaskFormData>[];

      final results = <bool?>[];

      await openForm(
        tester,
        initialTask: task,
        onSave: (data) async {
          savedData.add(data);
        },
        onResult: results.add,
      );

      await enterTaskTitle(tester, 'Bulaşıkları düzenli yıka');

      await enterDescription(tester, 'Bulaşıkları yıka ve tezgahı temizle.');

      await tapVisible(tester, weightChip(2));

      await tapVisible(tester, saveButton(editing: true));

      expect(savedData, hasLength(1));

      final data = savedData.single;

      expect(data.title, 'Bulaşıkları düzenli yıka');

      expect(data.description, 'Bulaşıkları yıka ve tezgahı temizle.');

      expect(data.weight, 2);

      // Mevcut gecikmis gorevin son tarihi
      // degistirilmediyse aynen korunmalidir.
      expect(data.dueDate, originalDueDate);

      expect(results, [true]);
    });
  });

  // ==================================================
  // GRUP 6: KAYIT HATALARI
  // ==================================================

  group('TaskFormScreen kayit hatalari', () {
    // TEST 10
    testWidgets('Kayit hatasinda form kapanmaz ve tekrar kaydedilebilir', (
      tester,
    ) async {
      int saveCount = 0;

      final results = <bool?>[];

      await openForm(
        tester,
        initialTask: createExistingTask(),
        onSave: (_) async {
          saveCount++;

          if (saveCount == 1) {
            throw StateError('Test kayıt hatası');
          }
        },
        onResult: results.add,
      );

      await tapVisible(tester, saveButton(editing: true));

      expect(saveCount, 1);

      expect(find.byType(TaskFormScreen), findsOneWidget);

      expect(find.textContaining('Görev kaydedilemedi.'), findsOneWidget);

      expect(results, isEmpty);

      expect(
        tester.widget<TextFormField>(titleField()).controller?.text,
        'Bulaşıkları yıka',
      );

      // Ikinci denemede kayit basarili olur.
      await tapVisible(tester, saveButton(editing: true));

      expect(saveCount, 2);

      expect(results, [true]);

      expect(find.byType(TaskFormScreen), findsNothing);
    });
  });

  // ==================================================
  // GRUP 7: ISLEM GUVENLIGI VE IPTAL
  // ==================================================

  group('TaskFormScreen islem guvenligi', () {
    // TEST 11
    testWidgets('Kayit devam ederken ikinci kayit engellenir', (tester) async {
      int saveCount = 0;

      final completer = Completer<void>();

      final results = <bool?>[];

      await openForm(
        tester,
        initialTask: createExistingTask(),
        onSave: (_) {
          saveCount++;

          return completer.future;
        },
        onResult: results.add,
      );

      final saveFinder = saveButton(editing: true);

      await tester.ensureVisible(saveFinder);

      await tester.pumpAndSettle();

      await tester.tap(saveFinder);

      // Kayit surerken pumpAndSettle kullanilmaz.
      await tester.pump();

      expect(saveCount, 1);

      expect(find.text('Kaydediliyor...'), findsOneWidget);

      expect(results, isEmpty);

      await tester.tap(find.text('Kaydediliyor...'), warnIfMissed: false);

      await tester.pump();

      expect(saveCount, 1);

      // Kayit devam ederken geri tusu da
      // formu kapatmamalidir.
      await tester.binding.handlePopRoute();

      await tester.pump();

      expect(find.byType(TaskFormScreen), findsOneWidget);

      // Kayit islemini tamamla.
      completer.complete();

      await tester.pumpAndSettle();

      expect(results, [true]);

      expect(saveCount, 1);

      expect(find.byType(TaskFormScreen), findsNothing);
    });

    // TEST 12
    testWidgets('Kaydetmeden geri donuldugunde kayit yapilmaz', (tester) async {
      int saveCount = 0;

      final results = <bool?>[];

      await openForm(
        tester,
        onSave: (_) async {
          saveCount++;
        },
        onResult: results.add,
      );

      await enterTaskTitle(tester, 'Kaydedilmeyecek görev');

      await tester.binding.handlePopRoute();

      await tester.pumpAndSettle();

      expect(saveCount, 0);

      expect(results, hasLength(1));

      expect(results.single, isNot(true));

      expect(find.byType(TaskFormScreen), findsNothing);

      expect(find.text('Formu Aç'), findsOneWidget);
    });
  });
}

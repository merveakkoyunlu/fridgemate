import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';

import 'package:fridgemate/algorithms/smart_task_assignment.dart';

import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/models/task_model.dart';

import 'package:fridgemate/services/task_service.dart';

import 'package:fridgemate/screens/tasks/task_card.dart';
import 'package:fridgemate/screens/tasks/task_list_view.dart';
import 'package:fridgemate/screens/tasks/smart_assignment_dialog.dart';

import 'task_card_test.dart' as card_helpers;
import 'task_list_view_test.dart' as list_helpers;
import 'tasks_screen_test.dart' as screen_helpers;

// ==================================================
// 1. TEST VERILERI
// ==================================================

const _houseId = 'house-1';
const _ownerId = 'user-1';
const _memberId = 'user-2';

const _allDays = [1, 2, 3, 4, 5, 6, 7];

List<HouseMemberModel> _createMembers({bool available = true}) {
  return [
    HouseMemberModel(
      userId: _ownerId,
      houseId: _houseId,
      displayName: 'İlayda',
      role: HouseMemberRole.owner,
      availableDays: available ? _allDays : const <int>[],
    ),
    HouseMemberModel(
      userId: _memberId,
      houseId: _houseId,
      displayName: 'Zeynep',
      availableDays: available ? _allDays : const <int>[],
    ),
  ];
}

SmartAssignmentPreview _createPreview({bool available = true}) {
  final referenceTime = DateTime(2026, 12, 10, 12);

  final dueDate = DateTime(2026, 12, 13, 18);

  final assignedAt = DateTime(2026, 12, 8, 10);

  final target = TaskModel(
    id: 'smart-target',
    houseId: _houseId,
    title: 'Mutfağı temizle',
    description: 'Tezgâhı ve lavaboyu temizle.',
    weight: 3,
    dueDate: dueDate,
    createdBy: _ownerId,
  );

  final tasks = [
    target,
    TaskModel(
      id: 'owner-workload',
      houseId: _houseId,
      title: 'Yönetici görevi',
      weight: 5,
      dueDate: dueDate,
      createdBy: _ownerId,
      assignedTo: _ownerId,
      assignedAt: assignedAt,
    ),
    TaskModel(
      id: 'member-workload',
      houseId: _houseId,
      title: 'Üye görevi',
      weight: 2,
      dueDate: dueDate,
      createdBy: _ownerId,
      assignedTo: _memberId,
      assignedAt: assignedAt,
    ),
  ];

  return SmartAssignmentPreview(
    task: target,
    result: SmartTaskAssignment.recommend(
      task: target,
      members: _createMembers(available: available),
      tasks: tasks,
      referenceTime: referenceTime,
    ),
  );
}

// ==================================================
// 2. TEST YARDIMCILARI
// ==================================================

Widget _testApp(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: Scaffold(body: child),
  );
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required TaskModel task,
  String currentUserId = _ownerId,
  bool isHouseOwner = false,
  bool isBusy = false,
  VoidCallback? onSmartAssign,
}) async {
  await tester.pumpWidget(
    _testApp(
      SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: TaskCard(
          task: task,
          currentUserId: currentUserId,
          isHouseOwner: isHouseOwner,
          isBusy: isBusy,
          onSmartAssign: onSmartAssign,
        ),
      ),
    ),
  );

  await tester.pump();
}

Future<void> _openDialog(
  WidgetTester tester, {
  required Future<SmartAssignmentPreview> Function() onLoad,
  required Future<void> Function(SmartAssignmentPreview) onConfirm,
  String currentUserId = _ownerId,
  ValueChanged<bool?>? onClosed,
}) async {
  await tester.pumpWidget(
    _testApp(
      Builder(
        builder: (context) {
          return Center(
            child: ElevatedButton(
              onPressed: () async {
                final result = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => SmartAssignmentDialog(
                    currentUserId: currentUserId,
                    onLoad: onLoad,
                    onConfirm: onConfirm,
                  ),
                );

                onClosed?.call(result);
              },
              child: const Text('Test penceresini aç'),
            ),
          );
        },
      ),
    ),
  );

  await tester.tap(find.text('Test penceresini aç'));

  await tester.pump();

  // Yuklenme animasyonu devam edebileceginden
  // burada pumpAndSettle kullanilmaz.
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);

  await tester.ensureVisible(finder);

  await tester.pump();

  await tester.tap(finder);

  await tester.pumpAndSettle();
}

Finder _confirmButton() {
  return find.widgetWithText(FilledButton, 'Atamayı Onayla');
}

Finder _cancelButton() {
  return find.widgetWithText(TextButton, 'İptal');
}

Finder _retryButton() {
  return find.widgetWithText(FilledButton, 'Yeni Öneri Al');
}

// ==================================================
// 3. SAHTE AKILLI ATAMA SERVISI
// ==================================================

class _FakeSmartTaskService extends screen_helpers.FakeTaskService {
  bool failPreview = false;
  bool failConfirmation = false;
  bool noAvailableMembers = false;

  SmartAssignmentPreview? lastPreview;

  int previewCount = 0;
  int confirmationCount = 0;

  @override
  Future<SmartAssignmentPreview> previewSmartAssignment({
    required String houseId,
    required String taskId,
  }) async {
    expect(houseId, _houseId);

    previewCount++;

    calls.add('smart-preview:$taskId');

    if (failPreview) {
      throw const TaskServiceException('Test öneri hatası.');
    }

    final task = taskById(taskId);

    final preview = SmartAssignmentPreview(
      task: task,
      result: SmartTaskAssignment.recommend(
        task: task,
        members: _createMembers(available: !noAvailableMembers),
        tasks: tasks,
        referenceTime: DateTime.now(),
      ),
    );

    lastPreview = preview;

    return preview;
  }

  @override
  Future<void> confirmSmartAssignment({
    required SmartAssignmentPreview preview,
  }) async {
    confirmationCount++;

    calls.add('smart-confirm:${preview.task.id}');

    expect(preview, same(lastPreview));

    if (failConfirmation) {
      throw const TaskServiceException(
        'Atama önerisi güncellendi. '
        'Lütfen yeni öneriyi inceleyin.',
      );
    }

    final userId = preview.result.recommendedUserId;

    if (userId == null) {
      throw const TaskServiceException('Onaylanabilecek öneri yok.');
    }

    final now = DateTime.now();

    replaceTasks(
      tasks.map((task) {
        if (task.id != preview.task.id) {
          return task;
        }

        return task.copyWith(
          assignedTo: userId,
          assignedAt: now,
          updatedAt: now,
        );
      }).toList(),
    );
  }
}

// ==================================================
// 4. WIDGET TESTLERI
// ==================================================

void main() {
  // ==================================================
  // GRUP 1: GOREV KARTI VE YETKILER
  // ==================================================

  group('TaskCard akilli atama', () {
    // TEST 1
    testWidgets('Gorevi olusturan uye akilli atama yapabilir', (tester) async {
      int callCount = 0;

      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(assignedTo: null),
        onSmartAssign: () {
          callCount++;
        },
      );

      expect(find.text('Akıllı Ata'), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('smart-assign-task-1')));

      expect(callCount, 1);
    });

    // TEST 2
    testWidgets('Ev sahibi baskasinin atanmamis gorevini yonetebilir', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(
          createdBy: _memberId,
          assignedTo: null,
        ),
        isHouseOwner: true,
        onSmartAssign: () {},
      );

      expect(find.text('Akıllı Ata'), findsOneWidget);
    });

    // TEST 3
    testWidgets('Yetkisiz uye akilli atama butonunu goremez', (tester) async {
      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(
          createdBy: _memberId,
          assignedTo: null,
        ),
        onSmartAssign: () {},
      );

      expect(find.text('Akıllı Ata'), findsNothing);
    });

    // TEST 4
    testWidgets('Atanmis gorevde akilli atama gosterilmez', (tester) async {
      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(assignedTo: _memberId),
        isHouseOwner: true,
        onSmartAssign: () {},
      );

      expect(find.text('Akıllı Ata'), findsNothing);
    });

    // TEST 5
    testWidgets('Tamamlanan gorevde akilli atama gosterilmez', (tester) async {
      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(
          assignedTo: _ownerId,
          completed: true,
        ),
        isHouseOwner: true,
        onSmartAssign: () {},
      );

      expect(find.text('Akıllı Ata'), findsNothing);
      expect(find.text('Tamamlandı'), findsOneWidget);
    });

    // TEST 6
    testWidgets('Gecikmis gorevde akilli atama gosterilmez', (tester) async {
      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(
          assignedTo: null,
          dueDate: DateTime.now().subtract(const Duration(days: 1)),
        ),
        onSmartAssign: () {},
      );

      expect(find.text('Akıllı Ata'), findsNothing);
      expect(find.text('Gecikmiş'), findsOneWidget);
    });

    // TEST 7
    testWidgets('Mesgul gorevde akilli atama butonu devre disidir', (
      tester,
    ) async {
      int callCount = 0;

      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(assignedTo: null),
        isBusy: true,
        onSmartAssign: () {
          callCount++;
        },
      );

      final finder = find.byKey(const ValueKey('smart-assign-task-1'));

      expect(finder, findsOneWidget);

      final button = tester.widget<OutlinedButton>(finder);

      expect(button.onPressed, isNull);

      await tester.tap(finder, warnIfMissed: false);

      await tester.pump();

      expect(callCount, 0);
    });

    // TEST 8
    testWidgets('Callback yoksa akilli atama butonu gosterilmez', (
      tester,
    ) async {
      await _pumpCard(
        tester,
        task: card_helpers.createTestTask(assignedTo: null),
      );

      expect(find.text('Akıllı Ata'), findsNothing);
    });
  });

  // ==================================================
  // GRUP 2: GOREV LISTESI BAGLANTILARI
  // ==================================================

  group('TaskListView akilli atama', () {
    // TEST 9
    testWidgets('Akilli atama dogru gorevi ust ekrana iletir', (tester) async {
      list_helpers.configureTestScreen(tester);

      final receivedTasks = <TaskModel>[];

      await tester.pumpWidget(
        _testApp(
          TaskListView(
            tasks: list_helpers.createTestTasks(),
            members: list_helpers.createTestMembers(),
            currentUserId: _ownerId,
            isHouseOwner: true,
            onCreateTask: () {},
            onEditTask: (_) {},
            onAssignTask: (_) {},
            onSmartAssignTask: receivedTasks.add,
            onDeleteTask: (_) {},
            onCompleteTask: (_) {},
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Akıllı Ata'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(const ValueKey('smart-assign-task-unassigned')),
      );

      expect(receivedTasks, hasLength(1));

      expect(receivedTasks.single.id, 'task-unassigned');

      expect(receivedTasks.single.isUnassigned, isTrue);
    });

    // TEST 10
    testWidgets('Atanmamis gorev atandiginda akilli atama butonu kaybolur', (
      tester,
    ) async {
      list_helpers.configureTestScreen(tester);

      final tasks = list_helpers.createTestTasks();

      Widget buildList(List<TaskModel> currentTasks) {
        return _testApp(
          TaskListView(
            tasks: currentTasks,
            members: list_helpers.createTestMembers(),
            currentUserId: _ownerId,
            isHouseOwner: true,
            onCreateTask: () {},
            onEditTask: (_) {},
            onAssignTask: (_) {},
            onSmartAssignTask: (_) {},
            onDeleteTask: (_) {},
            onCompleteTask: (_) {},
          ),
        );
      }

      await tester.pumpWidget(buildList(tasks));

      await tester.pumpAndSettle();

      expect(find.text('Akıllı Ata'), findsOneWidget);

      final now = DateTime.now();

      final updatedTasks = tasks.map((task) {
        if (task.id != 'task-unassigned') {
          return task;
        }

        return task.copyWith(
          assignedTo: _memberId,
          assignedAt: now,
          updatedAt: now,
        );
      }).toList();

      await tester.pumpWidget(buildList(updatedTasks));

      await tester.pumpAndSettle();

      expect(find.text('Akıllı Ata'), findsNothing);

      expect(find.text('Atanmamış (0)'), findsOneWidget);
    });
  });

  // ==================================================
  // GRUP 3: AKILLI ATAMA ONERI PENCERESI
  // ==================================================

  group('SmartAssignmentDialog', () {
    // TEST 11
    testWidgets('Yuklenme ve onerilen uye bilgileri dogru gosterilir', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final completer = Completer<SmartAssignmentPreview>();

      await _openDialog(
        tester,
        onLoad: () => completer.future,
        onConfirm: (_) async {},
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      expect(_confirmButton(), findsNothing);

      completer.complete(_createPreview());

      await tester.pumpAndSettle();

      expect(find.text('Akıllı Görev Atama'), findsOneWidget);

      expect(find.text('Mutfağı temizle'), findsOneWidget);

      expect(find.text('Önerilen üye'), findsOneWidget);

      expect(find.text('Zeynep'), findsWidgets);

      expect(find.text('2 puan'), findsWidgets);
      expect(find.text('5 puan'), findsWidgets);

      expect(find.text('Bekleyen görev yükü: 2 puan'), findsOneWidget);

      expect(find.text('Tamamlanan görev yükü: 0 puan'), findsOneWidget);

      expect(find.textContaining('İlk uygun gün:'), findsOneWidget);

      expect(find.text('Uygun üyeler (2)'), findsOneWidget);

      expect(_confirmButton(), findsOneWidget);

      expect(tester.takeException(), isNull);
    });

    // TEST 12
    testWidgets('Uygun uye yoksa onay butonu gosterilmez', (tester) async {
      int confirmCount = 0;

      await _openDialog(
        tester,
        onLoad: () async => _createPreview(available: false),
        onConfirm: (_) async {
          confirmCount++;
        },
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Görevin son tarihine kadar uygun üye bulunamadı.'),
        findsOneWidget,
      );

      expect(_confirmButton(), findsNothing);
      expect(_retryButton(), findsOneWidget);
      expect(confirmCount, 0);
    });

    // TEST 13
    testWidgets('Oneri yukleme hatasinda yeni oneri alinabilir', (
      tester,
    ) async {
      int loadCount = 0;

      await _openDialog(
        tester,
        onLoad: () async {
          loadCount++;

          if (loadCount == 1) {
            throw const TaskServiceException('Öneri yüklenemedi.');
          }

          return _createPreview();
        },
        onConfirm: (_) async {},
      );

      await tester.pumpAndSettle();

      expect(find.text('Öneri yüklenemedi.'), findsOneWidget);

      expect(_confirmButton(), findsNothing);

      await _tap(tester, _retryButton());

      expect(loadCount, 2);

      expect(_confirmButton(), findsOneWidget);

      expect(find.text('Öneri yüklenemedi.'), findsNothing);
    });

    // TEST 14
    testWidgets('Iptal edilirse onay islemi yapilmaz', (tester) async {
      int confirmCount = 0;

      bool? dialogResult;

      await _openDialog(
        tester,
        onLoad: () async => _createPreview(),
        onConfirm: (_) async {
          confirmCount++;
        },
        onClosed: (result) {
          dialogResult = result;
        },
      );

      await tester.pumpAndSettle();

      await _tap(tester, _cancelButton());

      expect(confirmCount, 0);
      expect(dialogResult, isFalse);

      expect(find.byType(SmartAssignmentDialog), findsNothing);
    });

    // TEST 15
    testWidgets('Onaylanan oneri callback ile aynen iletilir', (tester) async {
      final preview = _createPreview();

      final confirmed = <SmartAssignmentPreview>[];

      bool? dialogResult;

      await _openDialog(
        tester,
        onLoad: () async => preview,
        onConfirm: (value) async {
          confirmed.add(value);
        },
        onClosed: (result) {
          dialogResult = result;
        },
      );

      await tester.pumpAndSettle();

      expect(confirmed, isEmpty);

      await _tap(tester, _confirmButton());

      expect(confirmed, hasLength(1));
      expect(confirmed.single, same(preview));

      expect(dialogResult, isTrue);

      expect(find.byType(SmartAssignmentDialog), findsNothing);
    });

    // TEST 16
    testWidgets('Kaydetme sirasinda cift onay ve iptal engellenir', (
      tester,
    ) async {
      final completer = Completer<void>();

      int confirmCount = 0;

      await _openDialog(
        tester,
        onLoad: () async => _createPreview(),
        onConfirm: (_) {
          confirmCount++;

          return completer.future;
        },
      );

      await tester.pumpAndSettle();

      await tester.tap(_confirmButton());

      await tester.pump();

      final savingButton = find.widgetWithText(FilledButton, 'Atanıyor...');

      expect(savingButton, findsOneWidget);

      expect(tester.widget<FilledButton>(savingButton).onPressed, isNull);

      expect(tester.widget<TextButton>(_cancelButton()).onPressed, isNull);

      await tester.tap(savingButton, warnIfMissed: false);

      await tester.pump();

      expect(confirmCount, 1);

      completer.complete();

      await tester.pumpAndSettle();

      expect(find.byType(SmartAssignmentDialog), findsNothing);
    });

    // TEST 17
    testWidgets('Gecersiz oneri tekrar onaylanamaz ve yenilenebilir', (
      tester,
    ) async {
      int loadCount = 0;
      int confirmCount = 0;

      await _openDialog(
        tester,
        onLoad: () async {
          loadCount++;

          return _createPreview();
        },
        onConfirm: (_) async {
          confirmCount++;

          if (confirmCount == 1) {
            throw const TaskServiceException('Atama önerisi güncellendi.');
          }
        },
      );

      await tester.pumpAndSettle();

      await _tap(tester, _confirmButton());

      expect(find.text('Atama önerisi güncellendi.'), findsOneWidget);

      expect(_confirmButton(), findsNothing);
      expect(_retryButton(), findsOneWidget);

      expect(find.byType(SmartAssignmentDialog), findsOneWidget);

      await _tap(tester, _retryButton());

      expect(loadCount, 2);
      expect(_confirmButton(), findsOneWidget);

      await _tap(tester, _confirmButton());

      expect(confirmCount, 2);

      expect(find.byType(SmartAssignmentDialog), findsNothing);
    });

    // TEST 18
    testWidgets('Yuklenirken kapatilan pencereye gec sonuc yazilmaz', (
      tester,
    ) async {
      final completer = Completer<SmartAssignmentPreview>();

      int confirmCount = 0;

      await _openDialog(
        tester,
        onLoad: () => completer.future,
        onConfirm: (_) async {
          confirmCount++;
        },
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(_cancelButton());

      await tester.pumpAndSettle();

      expect(find.byType(SmartAssignmentDialog), findsNothing);

      completer.complete(_createPreview());

      await tester.pumpAndSettle();

      expect(confirmCount, 0);

      expect(tester.takeException(), isNull);
    });
  });

  // ==================================================
  // GRUP 4: ANA EKRAN VE SERVIS BAGLANTISI
  // ==================================================

  group('TasksScreen akilli atama', () {
    // TEST 19
    testWidgets('Oneri onaylaninca gorev serviste ve listede guncellenir', (
      tester,
    ) async {
      final service = _FakeSmartTaskService();

      await screen_helpers.pumpTasksScreen(tester, taskService: service);

      await screen_helpers.tapVisible(
        tester,
        find.byKey(const ValueKey('smart-assign-task-3')),
      );

      expect(find.byType(SmartAssignmentDialog), findsOneWidget);

      expect(service.calls, ['smart-preview:task-3']);

      expect(service.taskById('task-3').isUnassigned, isTrue);

      final expectedUserId = service.lastPreview!.result.recommendedUserId;

      expect(expectedUserId, isNotNull);

      await _tap(tester, _confirmButton());

      expect(service.calls, ['smart-preview:task-3', 'smart-confirm:task-3']);

      final task = service.taskById('task-3');

      expect(task.assignedTo, expectedUserId);
      expect(task.assignedAt, isNotNull);
      expect(task.isPending, isTrue);

      expect(find.byType(SmartAssignmentDialog), findsNothing);

      expect(find.text('Atanmamış (0)'), findsOneWidget);

      expect(find.byKey(const ValueKey('smart-assign-task-3')), findsNothing);

      expect(
        find.text('Görev akıllı atama ile başarıyla atandı.'),
        findsOneWidget,
      );

      expect(service.watchCount, 1);
    });

    // TEST 20
    testWidgets('Akilli atama iptal edilince gorev degismez', (tester) async {
      final service = _FakeSmartTaskService();

      await screen_helpers.pumpTasksScreen(tester, taskService: service);

      final originalTask = service.taskById('task-3');

      await screen_helpers.tapVisible(
        tester,
        find.byKey(const ValueKey('smart-assign-task-3')),
      );

      await _tap(tester, _cancelButton());

      expect(service.previewCount, 1);
      expect(service.confirmationCount, 0);

      expect(service.taskById('task-3'), same(originalTask));

      expect(find.byType(SmartAssignmentDialog), findsNothing);

      expect(find.text('Akıllı Ata'), findsOneWidget);
    });

    // TEST 21
    testWidgets('Servis onay hatasinda gorev korunur ve yeniden denenir', (
      tester,
    ) async {
      final service = _FakeSmartTaskService();

      service.failConfirmation = true;

      await screen_helpers.pumpTasksScreen(tester, taskService: service);

      await screen_helpers.tapVisible(
        tester,
        find.byKey(const ValueKey('smart-assign-task-3')),
      );

      await _tap(tester, _confirmButton());

      expect(service.confirmationCount, 1);

      expect(service.taskById('task-3').isUnassigned, isTrue);

      expect(
        find.text(
          'Atama önerisi güncellendi. '
          'Lütfen yeni öneriyi inceleyin.',
        ),
        findsOneWidget,
      );

      expect(_confirmButton(), findsNothing);

      service.failConfirmation = false;

      await _tap(tester, _retryButton());

      expect(service.previewCount, 2);

      await _tap(tester, _confirmButton());

      expect(service.confirmationCount, 2);

      expect(service.taskById('task-3').isAssigned, isTrue);

      expect(find.byType(SmartAssignmentDialog), findsNothing);
    });

    // TEST 22
    testWidgets('Uygun uye olmadiginda servis atama yapmaz', (tester) async {
      final service = _FakeSmartTaskService();

      service.noAvailableMembers = true;

      await screen_helpers.pumpTasksScreen(tester, taskService: service);

      await screen_helpers.tapVisible(
        tester,
        find.byKey(const ValueKey('smart-assign-task-3')),
      );

      expect(service.previewCount, 1);

      expect(
        find.text('Görevin son tarihine kadar uygun üye bulunamadı.'),
        findsOneWidget,
      );

      expect(_confirmButton(), findsNothing);

      await _tap(tester, _cancelButton());

      expect(service.confirmationCount, 0);

      expect(service.taskById('task-3').isUnassigned, isTrue);
    });
  });
}

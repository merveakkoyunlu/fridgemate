import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';

import 'package:fridgemate/models/house_model.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/models/task_model.dart';

import 'package:fridgemate/services/house_service.dart';
import 'package:fridgemate/services/task_service.dart';

import 'package:fridgemate/screens/house/house_screen.dart';

import 'package:fridgemate/screens/tasks/tasks_screen.dart';
import 'package:fridgemate/screens/tasks/task_card.dart';
import 'package:fridgemate/screens/tasks/task_list_view.dart';
import 'package:fridgemate/screens/tasks/task_form_screen.dart';
import 'package:fridgemate/screens/tasks/task_assignment_dialog.dart';

// ==================================================
// 1. TEST VERILERININ HAZIRLANMASI
// ==================================================

const testHouseId = 'house-1';
const testUserId = 'user-1';

HouseModel createTestHouse() {
  return HouseModel(
    id: testHouseId,
    name: 'Test Evi',
    ownerId: testUserId,
    inviteCode: 'ABCDEF1234',
  );
}

List<HouseMemberModel> createTestMembers() {
  return [
    HouseMemberModel(
      userId: testUserId,
      houseId: testHouseId,
      displayName: 'İlayda',
      role: HouseMemberRole.owner,
      availableDays: [1, 3, 5],
    ),
    HouseMemberModel(
      userId: 'user-2',
      houseId: testHouseId,
      displayName: 'Zeynep',
      availableDays: [2, 4, 6],
    ),
  ];
}

DateTime createFutureDueDate() {
  final now = DateTime.now();

  return DateTime(now.year, now.month, now.day + 3, 14, 30);
}

TaskModel createTestTask({
  required String id,
  required String title,
  String? assignedTo,
  int weight = 3,
}) {
  final now = DateTime.now();

  return TaskModel(
    id: id,
    houseId: testHouseId,
    title: title,
    description: '',
    weight: weight,
    dueDate: createFutureDueDate(),
    createdBy: testUserId,
    assignedTo: assignedTo,

    assignedAt: assignedTo == null
        ? null
        : now.subtract(const Duration(days: 1)),

    createdAt: now.subtract(const Duration(days: 2)),

    updatedAt: now,
  );
}

List<TaskModel> createTestTasks() {
  return [
    createTestTask(
      id: 'task-1',
      title: 'Bulaşıkları yıka',
      assignedTo: testUserId,
    ),
    createTestTask(
      id: 'task-2',
      title: 'Evi süpür',
      assignedTo: 'user-2',
      weight: 4,
    ),
    createTestTask(id: 'task-3', title: 'Çöpleri çıkar', weight: 1),
  ];
}

// ==================================================
// 2. SAHTE EV SERVISI
// ==================================================

class FakeHouseService implements HouseService {
  String? currentHouseId;

  HouseModel? house;

  List<HouseMemberModel> members;

  bool failMembership = false;

  Future<String?>? pendingMembership;

  int membershipWatchCount = 0;

  FakeHouseService({
    this.currentHouseId = testHouseId,
    List<HouseMemberModel>? members,
  }) : house = createTestHouse(),
       members = members ?? createTestMembers();

  @override
  Stream<String?> watchCurrentHouseId() {
    membershipWatchCount++;

    if (failMembership) {
      return Stream<String?>.error(StateError('Test ev uyeligi hatasi'));
    }

    final pending = pendingMembership;

    if (pending != null) {
      return pending.asStream();
    }

    return Stream<String?>.value(currentHouseId);
  }

  @override
  Stream<HouseModel?> watchHouse(String houseId) {
    expect(houseId, testHouseId);

    return Stream<HouseModel?>.value(house);
  }

  @override
  Stream<List<HouseMemberModel>> watchMembers(String houseId) {
    expect(houseId, testHouseId);

    return Stream<List<HouseMemberModel>>.value(
      List<HouseMemberModel>.of(members),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

// ==================================================
// 3. SAHTE GOREV SERVISI
// ==================================================

class FakeTaskService implements TaskService {
  List<TaskModel> tasks;

  final _changes = StreamController<List<TaskModel>>.broadcast();

  final List<String> calls = [];

  bool failWatch = false;
  bool failWrites = false;

  int watchCount = 0;
  int _nextId = 1;

  FakeTaskService({List<TaskModel>? initialTasks})
    : tasks = List<TaskModel>.of(initialTasks ?? createTestTasks());

  // Testlerde servise gelen ev kimligini dogrular.
  void _checkHouse(String houseId) {
    expect(houseId, testHouseId);
  }

  void _checkWrite() {
    if (failWrites) {
      throw const TaskServiceException('Test görev işlemi başarısız.');
    }
  }

  TaskModel taskById(String taskId) {
    return tasks.firstWhere((task) => task.id == taskId);
  }

  // Yeni liste verisini dinleyicilere iletir.
  void replaceTasks(List<TaskModel> newTasks) {
    tasks = List<TaskModel>.of(newTasks);

    _changes.add(List<TaskModel>.unmodifiable(tasks));
  }

  void _replaceTask(TaskModel updatedTask) {
    replaceTasks(
      tasks.map((task) {
        if (task.id == updatedTask.id) {
          return updatedTask;
        }

        return task;
      }).toList(),
    );
  }

  // --------------------------------------------------
  // GOREVLERI ANLIK DINLEME
  // --------------------------------------------------

  @override
  Stream<List<TaskModel>> watchTasks(String houseId) async* {
    _checkHouse(houseId);

    watchCount++;

    if (failWatch) {
      throw StateError('Test gorev listesi hatasi');
    }

    // Ilk gorev listesi.
    yield List<TaskModel>.unmodifiable(tasks);

    // Sonraki degisiklikler.
    yield* _changes.stream;
  }

  // --------------------------------------------------
  // GOREV OLUSTURMA
  // --------------------------------------------------

  @override
  Future<String> createTask({
    required String houseId,
    required String title,
    String description = '',
    required int weight,
    required DateTime dueDate,
    String? assignedTo,
  }) async {
    _checkHouse(houseId);

    calls.add('create');

    _checkWrite();

    final now = DateTime.now();

    final taskId = 'new-task-${_nextId++}';

    final task = TaskModel(
      id: taskId,
      houseId: houseId,
      title: title,
      description: description,
      weight: weight,
      dueDate: dueDate,
      createdBy: testUserId,
      assignedTo: assignedTo,
      assignedAt: assignedTo == null ? null : now,
      createdAt: now,
      updatedAt: now,
    );

    replaceTasks([...tasks, task]);

    return taskId;
  }

  // --------------------------------------------------
  // GOREV DUZENLEME
  // --------------------------------------------------

  @override
  Future<void> updateTask({
    required String houseId,
    required String taskId,
    required String title,
    String description = '',
    required int weight,
    required DateTime dueDate,
  }) async {
    _checkHouse(houseId);

    calls.add('update:$taskId');

    _checkWrite();

    final task = taskById(taskId);

    _replaceTask(
      task.copyWith(
        title: title,
        description: description,
        weight: weight,
        dueDate: dueDate,
        updatedAt: DateTime.now(),
      ),
    );
  }

  // --------------------------------------------------
  // GOREV ATAMA
  // --------------------------------------------------

  @override
  Future<void> assignTask({
    required String houseId,
    required String taskId,
    required String userId,
  }) async {
    _checkHouse(houseId);

    calls.add('assign:$taskId:$userId');

    _checkWrite();

    final now = DateTime.now();

    _replaceTask(
      taskById(taskId)
          .copyWith(assignedTo: userId, assignedAt: now, updatedAt: now),
    );
  }

  // --------------------------------------------------
  // GOREV ATAMASINI KALDIRMA
  // --------------------------------------------------

  @override
  Future<void> unassignTask({
    required String houseId,
    required String taskId,
  }) async {
    _checkHouse(houseId);

    calls.add('unassign:$taskId');

    _checkWrite();

    _replaceTask(
      taskById(
        taskId,
      ).copyWith(assignedTo: null, assignedAt: null, updatedAt: DateTime.now()),
    );
  }

  // --------------------------------------------------
  // GOREV TAMAMLAMA
  // --------------------------------------------------

  @override
  Future<void> completeTask({
    required String houseId,
    required String taskId,
  }) async {
    _checkHouse(houseId);

    calls.add('complete:$taskId');

    _checkWrite();

    final now = DateTime.now();

    _replaceTask(
      taskById(taskId).copyWith(
        status: TaskStatus.completed,
        completedAt: now,
        completedBy: testUserId,
        updatedAt: now,
      ),
    );
  }

  // --------------------------------------------------
  // GOREV SILME
  // --------------------------------------------------

  @override
  Future<void> deleteTask({
    required String houseId,
    required String taskId,
  }) async {
    _checkHouse(houseId);

    calls.add('delete:$taskId');

    _checkWrite();

    replaceTasks(tasks.where((task) => task.id != taskId).toList());
  }

  Future<void> dispose() async {
    await _changes.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

// ==================================================
// 4. TEST UYGULAMASI
// ==================================================

Widget buildTestApp({
  required FakeHouseService houseService,
  required FakeTaskService taskService,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: TasksScreen(
      houseService: houseService,
      taskService: taskService,
      currentUserId: testUserId,
    ),
  );
}

// ==================================================
// 5. TEST YARDIMCI FONKSIYONLARI
// ==================================================

Future<FakeTaskService> pumpTasksScreen(
  WidgetTester tester, {
  FakeHouseService? houseService,
  FakeTaskService? taskService,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(800, 1800);

  tester.view.devicePixelRatio = 1.0;

  addTearDown(tester.view.resetPhysicalSize);

  addTearDown(tester.view.resetDevicePixelRatio);

  final fakeHouseService = houseService ?? FakeHouseService();

  final fakeTaskService = taskService ?? FakeTaskService();

  addTearDown(fakeTaskService.dispose);

  await tester.pumpWidget(
    buildTestApp(houseService: fakeHouseService, taskService: fakeTaskService),
  );

  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }

  return fakeTaskService;
}

Finder taskCard(String taskId) {
  return find.byKey(ValueKey('task-card-$taskId'));
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);

  await tester.ensureVisible(finder);

  await tester.pumpAndSettle();

  await tester.tap(finder);

  await tester.pumpAndSettle();
}

Future<void> openTaskMenu(WidgetTester tester, String taskId) async {
  final menu = find.descendant(
    of: taskCard(taskId),
    matching: find.byTooltip('Görev işlemleri'),
  );

  await tapVisible(tester, menu);
}

Future<void> selectMenuAction(
  WidgetTester tester, {
  required String taskId,
  required String action,
}) async {
  await openTaskMenu(tester, taskId);

  await tapVisible(tester, find.text(action));
}

Future<void> enterTitle(WidgetTester tester, String title) async {
  final field = find.byType(TextFormField).first;

  await tester.ensureVisible(field);

  await tester.enterText(field, title);

  FocusManager.instance.primaryFocus?.unfocus();

  await tester.pumpAndSettle();
}

Future<void> selectDueDate(WidgetTester tester, DateTime dueDate) async {
  await tapVisible(tester, find.text('Tarih seçiniz'));

  final dateDialog = find.byType(DatePickerDialog);

  expect(dateDialog, findsOneWidget);

  Navigator.of(tester.element(dateDialog))
      .pop<DateTime>(DateTime(dueDate.year, dueDate.month, dueDate.day));

  await tester.pumpAndSettle();

  await tapVisible(tester, find.text('Saat seçiniz'));

  final timeDialog = find.byType(TimePickerDialog);

  expect(timeDialog, findsOneWidget);

  Navigator.of(tester.element(timeDialog))
      .pop<TimeOfDay>(TimeOfDay(hour: dueDate.hour, minute: dueDate.minute));

  await tester.pumpAndSettle();
}

Future<void> selectAssignment(WidgetTester tester, String memberName) async {
  expect(find.byType(TaskAssignmentDialog), findsOneWidget);

  await tapVisible(
    tester,
    find.descendant(
      of: find.byType(TaskAssignmentDialog),
      matching: find.text(memberName),
    ),
  );

  await tapVisible(tester, find.widgetWithText(FilledButton, 'Atamayı Kaydet'));
}

// ==================================================
// 6. ANA GOREV EKRANI WIDGET TESTLERI
// ==================================================

void main() {
  // ==================================================
  // GRUP 1: EV UYELIGI VE YUKLENME
  // ==================================================

  group('TasksScreen ev uyeligi', () {
    // TEST 1
    testWidgets('Ev uyeligi yuklenirken yuklenme gostergesi gosterilir', (
      tester,
    ) async {
      final houseService = FakeHouseService();

      final completer = Completer<String?>();

      houseService.pendingMembership = completer.future;

      final taskService = await pumpTasksScreen(
        tester,
        houseService: houseService,
        settle: false,
      );

      expect(find.text('Ev üyeliği kontrol ediliyor...'), findsOneWidget);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      expect(taskService.watchCount, 0);

      completer.complete(testHouseId);

      await tester.pumpAndSettle();

      expect(find.byType(TaskListView), findsOneWidget);

      expect(taskService.watchCount, 1);
    });

    // TEST 2
    testWidgets('Evi olmayan kullanici ev yonetimine yonlendirilir', (
      tester,
    ) async {
      final houseService = FakeHouseService(currentHouseId: null);

      final taskService = await pumpTasksScreen(
        tester,
        houseService: houseService,
      );

      expect(find.text('Henüz bir eviniz yok'), findsOneWidget);

      expect(find.text('Ev Yönetimine Git'), findsOneWidget);

      expect(find.byType(TaskListView), findsNothing);

      expect(find.text('Yeni Görev'), findsNothing);

      expect(taskService.watchCount, 0);

      await tapVisible(tester, find.text('Ev Yönetimine Git'));

      expect(find.byType(HouseScreen), findsOneWidget);

      expect(find.text('Ev Yönetimi'), findsOneWidget);

      await tester.pageBack();

      await tester.pumpAndSettle();

      expect(find.text('Henüz bir eviniz yok'), findsOneWidget);
    });

    // TEST 3
    testWidgets('Ev uyeligi hatasinda tekrar deneme calisir', (tester) async {
      final houseService = FakeHouseService();

      houseService.failMembership = true;

      await pumpTasksScreen(tester, houseService: houseService);

      expect(find.text('Ev üyeliği alınamadı'), findsOneWidget);

      expect(find.text('Tekrar Dene'), findsOneWidget);

      expect(houseService.membershipWatchCount, 1);

      houseService.failMembership = false;

      await tapVisible(tester, find.text('Tekrar Dene'));

      expect(houseService.membershipWatchCount, 2);

      expect(find.byType(TaskListView), findsOneWidget);
    });

    // TEST 4
    testWidgets('Ev belgesi bulunamazsa gorev listesi acilmaz', (tester) async {
      final houseService = FakeHouseService();

      houseService.house = null;

      await pumpTasksScreen(tester, houseService: houseService);

      expect(find.text('Ev bilgileri bulunamadı.'), findsOneWidget);

      expect(find.byType(TaskListView), findsNothing);

      expect(find.text('Yeni Görev'), findsNothing);
    });

    // TEST 5
    testWidgets('Kullanici uye listesinde yoksa gorevler gosterilmez', (
      tester,
    ) async {
      final houseService = FakeHouseService(
        members: [
          HouseMemberModel(
            userId: 'user-2',
            houseId: testHouseId,
            displayName: 'Zeynep',
          ),
        ],
      );

      await pumpTasksScreen(tester, houseService: houseService);

      expect(find.text('Ev üyeliğiniz doğrulanamadı.'), findsOneWidget);

      expect(find.byType(TaskListView), findsNothing);

      expect(find.text('Yeni Görev'), findsNothing);
    });
  });

  // ==================================================
  // GRUP 2: GOREV LISTESI VE SERVIS AKISI
  // ==================================================

  group('TasksScreen gorev listesi', () {
    // TEST 6
    testWidgets('Gorev yukleme hatasinda tekrar deneme calisir', (
      tester,
    ) async {
      final taskService = FakeTaskService();

      taskService.failWatch = true;

      await pumpTasksScreen(tester, taskService: taskService);

      expect(find.text('Görevler yüklenemedi.'), findsOneWidget);

      expect(find.text('Tekrar Dene'), findsOneWidget);

      expect(find.byType(TaskListView), findsNothing);

      taskService.failWatch = false;

      await tapVisible(tester, find.text('Tekrar Dene'));

      expect(find.byType(TaskListView), findsOneWidget);

      expect(find.byType(TaskCard), findsNWidgets(3));

      expect(taskService.watchCount, 2);
    });

    // TEST 7
    testWidgets('Hic gorev yoksa bos liste gosterilir', (tester) async {
      await pumpTasksScreen(
        tester,
        taskService: FakeTaskService(initialTasks: []),
      );

      expect(find.text('Henüz görev yok'), findsOneWidget);

      expect(find.text('Yeni Görev'), findsOneWidget);

      expect(find.text('İlk Görevi Oluştur'), findsOneWidget);

      expect(find.byType(TaskCard), findsNothing);
    });

    // TEST 8
    testWidgets('Ev gorevleri ve yeni gorev butonu gosterilir', (tester) async {
      await pumpTasksScreen(tester);

      expect(find.byType(TaskListView), findsOneWidget);

      expect(find.text('Evimizin görevleri'), findsOneWidget);

      expect(find.text('Tümü (3)'), findsOneWidget);

      expect(find.text('Bulaşıkları yıka'), findsOneWidget);

      expect(find.text('Evi süpür'), findsOneWidget);

      expect(find.text('Çöpleri çıkar'), findsOneWidget);

      expect(find.byType(TaskCard), findsNWidgets(3));

      expect(find.text('Yeni Görev'), findsOneWidget);
    });

    // TEST 9
    testWidgets('Servisten yeni veri geldiginde gorev listesi guncellenir', (
      tester,
    ) async {
      final taskService = await pumpTasksScreen(tester);

      expect(find.text('Tümü (3)'), findsOneWidget);

      taskService.replaceTasks([
        ...taskService.tasks,
        createTestTask(id: 'external-task', title: 'Banyoyu temizle'),
      ]);

      await tester.pumpAndSettle();

      expect(find.text('Tümü (4)'), findsOneWidget);

      expect(find.text('Banyoyu temizle'), findsOneWidget);

      expect(taskCard('external-task'), findsOneWidget);

      // Liste icin yeni bir abonelik acilmaz.
      expect(taskService.watchCount, 1);
    });
  });

  // ==================================================
  // GRUP 3: GOREV OLUSTURMA VE DUZENLEME
  // ==================================================

  group('TasksScreen gorev kaydetme', () {
    // TEST 10
    testWidgets('Yeni gorev formu servise dogru verileri iletir', (
      tester,
    ) async {
      final taskService = await pumpTasksScreen(tester);

      final dueDate = createFutureDueDate();

      await tapVisible(tester, find.text('Yeni Görev'));

      expect(find.byType(TaskFormScreen), findsOneWidget);

      await enterTitle(tester, 'Yeni temizlik görevi');

      await selectDueDate(tester, dueDate);

      await tapVisible(tester, find.byType(ChoiceChip).at(4));

      await tapVisible(tester, find.text('Görevi Oluştur'));

      expect(taskService.calls, ['create']);

      final task = taskService.tasks.last;

      expect(task.title, 'Yeni temizlik görevi');

      expect(task.weight, 5);

      expect(task.dueDate, dueDate);

      expect(task.houseId, testHouseId);

      expect(task.assignedTo, isNull);

      expect(find.byType(TaskFormScreen), findsNothing);

      expect(find.text('Tümü (4)'), findsOneWidget);

      expect(find.text('Yeni temizlik görevi'), findsOneWidget);
    });

    // TEST 11
    testWidgets('Gorev duzenlemesi dogru gorev kimligiyle servise iletilir', (
      tester,
    ) async {
      final taskService = await pumpTasksScreen(tester);

      await selectMenuAction(tester, taskId: 'task-1', action: 'Düzenle');

      expect(find.byType(TaskFormScreen), findsOneWidget);

      await enterTitle(tester, 'Bulaşıkları düzenli yıka');

      await tapVisible(tester, find.text('Değişiklikleri Kaydet'));

      expect(taskService.calls, ['update:task-1']);

      expect(taskService.taskById('task-1').title, 'Bulaşıkları düzenli yıka');

      expect(taskService.taskById('task-1').assignedTo, testUserId);

      expect(find.byType(TaskFormScreen), findsNothing);

      expect(find.text('Bulaşıkları düzenli yıka'), findsOneWidget);

      expect(find.text('Bulaşıkları yıka'), findsNothing);
    });
  });

  // ==================================================
  // GRUP 4: ATAMA ISLEMLERI
  // ==================================================

  group('TasksScreen gorev atama', () {
    // TEST 12
    testWidgets('Atanmamis gorevin atamasi servise iletilir', (tester) async {
      final taskService = await pumpTasksScreen(tester);

      await selectMenuAction(tester, taskId: 'task-3', action: 'Görev ata');

      await selectAssignment(tester, 'Zeynep');

      expect(taskService.calls, ['assign:task-3:user-2']);

      expect(taskService.taskById('task-3').assignedTo, 'user-2');

      expect(find.byType(TaskAssignmentDialog), findsNothing);

      expect(find.text('Atanmamış (0)'), findsOneWidget);
    });

    // TEST 13
    testWidgets('Yeniden atama ve atamayi kaldirma servise iletilir', (
      tester,
    ) async {
      final taskService = await pumpTasksScreen(tester);

      await selectMenuAction(tester, taskId: 'task-2', action: 'Atamayı yönet');

      await selectAssignment(tester, 'İlayda (Siz)');

      expect(taskService.taskById('task-2').assignedTo, testUserId);

      expect(find.text('Görevlerim (2)'), findsOneWidget);

      await selectMenuAction(tester, taskId: 'task-2', action: 'Atamayı yönet');

      await selectAssignment(tester, 'Atanmamış');

      expect(taskService.calls, ['assign:task-2:user-1', 'unassign:task-2']);

      final task = taskService.taskById('task-2');

      expect(task.assignedTo, isNull);

      expect(task.assignedAt, isNull);

      expect(find.text('Atanmamış (2)'), findsOneWidget);

      expect(find.text('Görevlerim (1)'), findsOneWidget);
    });
  });

  // ==================================================
  // GRUP 5: SILME VE TAMAMLAMA
  // ==================================================

  group('TasksScreen gorev onaylari', () {
    // TEST 14
    testWidgets('Silme iptal edilirse servis cagrilmaz', (tester) async {
      final taskService = await pumpTasksScreen(tester);

      await selectMenuAction(tester, taskId: 'task-3', action: 'Sil');

      expect(find.text('Görevi Sil'), findsOneWidget);

      await tapVisible(tester, find.widgetWithText(TextButton, 'İptal'));

      expect(taskService.calls, isEmpty);

      expect(taskService.tasks, hasLength(3));

      expect(taskCard('task-3'), findsOneWidget);
    });

    // TEST 15
    testWidgets('Silme onaylanirsa dogru gorev silinir', (tester) async {
      final taskService = await pumpTasksScreen(tester);

      await selectMenuAction(tester, taskId: 'task-3', action: 'Sil');

      await tapVisible(tester, find.widgetWithText(FilledButton, 'Sil'));

      expect(taskService.calls, ['delete:task-3']);

      expect(taskService.tasks, hasLength(2));

      expect(taskCard('task-3'), findsNothing);

      expect(find.text('Tümü (2)'), findsOneWidget);
    });

    // TEST 16
    testWidgets('Tamamlama onayi gorev durumunu gunceller', (tester) async {
      final taskService = await pumpTasksScreen(tester);

      final completeButton = find.descendant(
        of: taskCard('task-1'),
        matching: find.text('Tamamla'),
      );

      await tapVisible(tester, completeButton);

      expect(find.text('Görevi Tamamla'), findsOneWidget);

      // Ilk denemede iptal edilir.
      await tapVisible(tester, find.widgetWithText(TextButton, 'İptal'));

      expect(taskService.calls, isEmpty);

      expect(taskService.taskById('task-1').isPending, isTrue);

      // Ikinci denemede onaylanir.
      await tapVisible(tester, completeButton);

      await tapVisible(tester, find.widgetWithText(FilledButton, 'Tamamla'));

      expect(taskService.calls, ['complete:task-1']);

      final task = taskService.taskById('task-1');

      expect(task.isCompleted, isTrue);

      expect(task.completedBy, testUserId);

      expect(task.completedAt, isNotNull);

      expect(find.text('Tamamlanan görevler'), findsOneWidget);

      expect(find.text('%33'), findsOneWidget);

      expect(completeButton, findsNothing);
    });
  });

  // ==================================================
  // GRUP 6: SERVIS HATALARI
  // ==================================================

  group('TasksScreen servis hatalari', () {
    // TEST 17
    testWidgets(
      'Basarisiz servis isleminde gorev korunur ve tekrar denenebilir',
      (tester) async {
        final taskService = FakeTaskService();

        taskService.failWrites = true;

        await pumpTasksScreen(tester, taskService: taskService);

        await selectMenuAction(tester, taskId: 'task-3', action: 'Sil');

        await tapVisible(tester, find.widgetWithText(FilledButton, 'Sil'));

        expect(taskService.calls, ['delete:task-3']);

        expect(find.text('Test görev işlemi başarısız.'), findsOneWidget);

        expect(taskService.tasks, hasLength(3));

        expect(taskCard('task-3'), findsOneWidget);

        final card = tester.widget<TaskCard>(taskCard('task-3'));

        // Basarisiz islemden sonra kart
        // yeniden kullanilabilir olmalidir.
        expect(card.isBusy, isFalse);

        // Ikinci denemede servis basarili olur.
        taskService.failWrites = false;

        await selectMenuAction(tester, taskId: 'task-3', action: 'Sil');

        await tapVisible(tester, find.widgetWithText(FilledButton, 'Sil'));

        expect(taskService.calls, ['delete:task-3', 'delete:task-3']);

        expect(taskCard('task-3'), findsNothing);

        expect(taskService.tasks, hasLength(2));
      },
    );
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/theme/app_theme.dart';
import 'package:fridgemate/models/task_model.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/screens/tasks/task_card.dart';
import 'package:fridgemate/screens/tasks/task_list_view.dart';

// ==================================================
// 1. TEST EV UYELERININ OLUSTURULMASI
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
      availableDays: [1, 7],
    ),
  ];
}

// ==================================================
// 2. TEST GOREVLERININ OLUSTURULMASI
// ==================================================

TaskModel createTestTask({
  required String id,
  required String title,
  required DateTime dueDate,
  String createdBy = 'user-1',
  String? assignedTo,
  int weight = 3,
  bool completed = false,
}) {
  final now = DateTime.now();

  return TaskModel(
    id: id,
    houseId: 'house-1',
    title: title,
    description: '',
    weight: weight,
    dueDate: dueDate,
    createdBy: createdBy,

    assignedTo: assignedTo,

    assignedAt: assignedTo == null
        ? null
        : now.subtract(const Duration(days: 4)),

    status: completed ? TaskStatus.completed : TaskStatus.pending,

    createdAt: now.subtract(const Duration(days: 5)),

    updatedAt: now,

    completedAt: completed ? now.subtract(const Duration(hours: 1)) : null,

    completedBy: completed ? assignedTo : null,
  );
}

List<TaskModel> createTestTasks() {
  final now = DateTime.now();

  return [
    // Gorev 1: Gecikmis ve baska uyeye atanmis.
    createTestTask(
      id: 'task-overdue',
      title: 'Evi süpür',
      assignedTo: 'user-2',
      weight: 4,
      dueDate: now.subtract(const Duration(days: 1)),
    ),

    // Gorev 2: Mevcut kullaniciya atanmis.
    createTestTask(
      id: 'task-mine',
      title: 'Bulaşıkları yıka',
      assignedTo: 'user-1',
      weight: 3,
      dueDate: now.add(const Duration(days: 1)),
    ),

    // Gorev 3: Atanmamis gorev.
    createTestTask(
      id: 'task-unassigned',
      title: 'Çöpleri çıkar',
      weight: 1,
      dueDate: now.add(const Duration(days: 2)),
    ),

    // Gorev 4: Tamamlanmis gorev.
    // Son tarihi gecmis olsa bile gecikmis sayilmaz.
    createTestTask(
      id: 'task-completed',
      title: 'Mutfağı temizle',
      assignedTo: 'user-1',
      weight: 5,
      dueDate: now.subtract(const Duration(days: 2)),
      completed: true,
    ),
  ];
}

// ==================================================
// 3. TEST UYGULAMASININ OLUSTURULMASI
// ==================================================

Widget buildTestApp({
  required List<TaskModel> tasks,
  List<HouseMemberModel>? members,
  String currentUserId = 'user-1',
  bool isHouseOwner = true,
  Set<String> busyTaskIds = const <String>{},
  VoidCallback? onCreateTask,
  ValueChanged<TaskModel>? onEditTask,
  ValueChanged<TaskModel>? onAssignTask,
  ValueChanged<TaskModel>? onDeleteTask,
  ValueChanged<TaskModel>? onCompleteTask,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,

    home: Scaffold(
      body: TaskListView(
        tasks: tasks,

        members: members ?? createTestMembers(),

        currentUserId: currentUserId,

        isHouseOwner: isHouseOwner,

        busyTaskIds: busyTaskIds,

        onCreateTask: onCreateTask ?? () {},

        onEditTask: onEditTask ?? (_) {},

        onAssignTask: onAssignTask ?? (_) {},

        onDeleteTask: onDeleteTask ?? (_) {},

        onCompleteTask: onCompleteTask ?? (_) {},
      ),
    ),
  );
}

// ==================================================
// 4. TEST YARDIMCI FONKSIYONLARI
// ==================================================

void configureTestScreen(WidgetTester tester) {
  // Tum test gorevlerinin ekranda gorunebilmesi
  // icin genis bir test alani kullanilir.
  tester.view.physicalSize = const Size(800, 2200);

  tester.view.devicePixelRatio = 1.0;

  addTearDown(tester.view.resetPhysicalSize);

  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder taskCard(String taskId) {
  return find.byKey(ValueKey('task-card-$taskId'));
}

Finder taskFilter(String filterName) {
  return find.byKey(ValueKey('task-filter-$filterName'));
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  expect(finder, findsOneWidget);

  await tester.ensureVisible(finder);

  await tester.pumpAndSettle();

  await tester.tap(finder);

  await tester.pumpAndSettle();
}

Future<void> selectFilter(WidgetTester tester, String filterName) async {
  await tapVisible(tester, taskFilter(filterName));
}

Future<void> openTaskMenu(WidgetTester tester, String taskId) async {
  final menu = find.descendant(
    of: taskCard(taskId),
    matching: find.byTooltip('Görev işlemleri'),
  );

  await tapVisible(tester, menu);
}

bool isFilterSelected(WidgetTester tester, String filterName) {
  final chip = tester.widget<ChoiceChip>(taskFilter(filterName));

  return chip.selected;
}

Future<void> pumpTaskList(
  WidgetTester tester, {
  List<TaskModel>? tasks,
  List<HouseMemberModel>? members,
  String currentUserId = 'user-1',
  bool isHouseOwner = true,
  Set<String> busyTaskIds = const <String>{},
  VoidCallback? onCreateTask,
  ValueChanged<TaskModel>? onEditTask,
  ValueChanged<TaskModel>? onAssignTask,
  ValueChanged<TaskModel>? onDeleteTask,
  ValueChanged<TaskModel>? onCompleteTask,
}) async {
  configureTestScreen(tester);

  await tester.pumpWidget(
    buildTestApp(
      tasks: tasks ?? createTestTasks(),
      members: members,
      currentUserId: currentUserId,
      isHouseOwner: isHouseOwner,
      busyTaskIds: busyTaskIds,
      onCreateTask: onCreateTask,
      onEditTask: onEditTask,
      onAssignTask: onAssignTask,
      onDeleteTask: onDeleteTask,
      onCompleteTask: onCompleteTask,
    ),
  );

  await tester.pump();

  final completedHeader = find.text('Tamamlanan görevler');

  if (completedHeader.evaluate().isNotEmpty) {
    final pendingCount = (tasks ?? createTestTasks())
        .where((task) => task.isPending)
        .length;

    expect(find.byType(TaskCard), findsNWidgets(pendingCount));

    await tester.ensureVisible(completedHeader);
    await tester.pump();

    await tester.tap(completedHeader);
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 250));
  }
}

// ==================================================
// 5. WIDGET TESTLERI
// ==================================================

void main() {
  // ==================================================
  // GRUP 1: GOREV ISTATISTIKLERI VE SIRALAMA
  // ==================================================

  group('TaskListView istatistikler', () {
    // TEST 1
    testWidgets('Gorev sayilari ve tamamlanma orani dogru hesaplanir', (
      tester,
    ) async {
      await pumpTaskList(tester);

      expect(find.text('Evimizin görevleri'), findsOneWidget);

      expect(find.text('Toplam'), findsOneWidget);

      expect(find.text('Bekleyen'), findsOneWidget);

      expect(find.text('Tamamlanan'), findsOneWidget);

      expect(find.text('Tümü (4)'), findsOneWidget);

      expect(find.text('Görevlerim (2)'), findsOneWidget);

      expect(find.text('Atanmamış (1)'), findsOneWidget);

      expect(find.text('Gecikmiş (1)'), findsOneWidget);

      expect(find.text('%25'), findsOneWidget);

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('task-stat-Toplam')))
            .data,
        '4',
      );

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('task-stat-Tamamlanan')))
            .data,
        '1',
      );

      final progress = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );

      expect(progress.value, closeTo(0.25, 0.0001));

      expect(find.byType(TaskCard), findsNWidgets(4));
    });

    // TEST 2
    testWidgets('Bekleyen ve tamamlanan gorevler ayri bolumlerde siralanir', (
      tester,
    ) async {
      await pumpTaskList(tester);

      expect(find.text('Bekleyen görevler'), findsOneWidget);

      expect(find.text('Tamamlanan görevler'), findsOneWidget);

      final pendingHeaderY = tester
          .getTopLeft(find.text('Bekleyen görevler'))
          .dy;

      final completedHeaderY = tester
          .getTopLeft(find.text('Tamamlanan görevler'))
          .dy;

      final overdueY = tester.getTopLeft(taskCard('task-overdue')).dy;

      final mineY = tester.getTopLeft(taskCard('task-mine')).dy;

      final unassignedY = tester.getTopLeft(taskCard('task-unassigned')).dy;

      final completedY = tester.getTopLeft(taskCard('task-completed')).dy;

      expect(pendingHeaderY, lessThan(overdueY));

      // Servisten gelen siralama korunmalidir.
      expect(overdueY, lessThan(mineY));

      expect(mineY, lessThan(unassignedY));

      expect(unassignedY, lessThan(completedHeaderY));

      expect(completedHeaderY, lessThan(completedY));
    });
  });

  // ==================================================
  // GRUP 2: GOREV FILTRELEME
  // ==================================================

  group('TaskListView filtreleme', () {
    // TEST 3
    testWidgets(
      'Gorevlerim filtresi yalnizca kullaniciya ait gorevleri gosterir',
      (tester) async {
        await pumpTaskList(tester);

        expect(isFilterSelected(tester, 'all'), isTrue);

        await selectFilter(tester, 'mine');

        expect(isFilterSelected(tester, 'mine'), isTrue);

        expect(isFilterSelected(tester, 'all'), isFalse);

        expect(taskCard('task-mine'), findsOneWidget);

        // Kullanicinin tamamlanmis gorevi de
        // Gorevlerim filtresinde gosterilir.
        expect(taskCard('task-completed'), findsOneWidget);

        expect(taskCard('task-overdue'), findsNothing);

        expect(taskCard('task-unassigned'), findsNothing);

        expect(find.byType(TaskCard), findsNWidgets(2));
      },
    );

    // TEST 4
    testWidgets('Atanmamis filtresi yalnizca atanmamis gorevleri gosterir', (
      tester,
    ) async {
      await pumpTaskList(tester);

      await selectFilter(tester, 'unassigned');

      expect(isFilterSelected(tester, 'unassigned'), isTrue);

      expect(taskCard('task-unassigned'), findsOneWidget);

      expect(taskCard('task-mine'), findsNothing);

      expect(taskCard('task-overdue'), findsNothing);

      expect(taskCard('task-completed'), findsNothing);

      expect(find.text('Bekleyen görevler'), findsOneWidget);

      expect(find.text('Tamamlanan görevler'), findsNothing);

      expect(find.byType(TaskCard), findsOneWidget);
    });

    // TEST 5
    testWidgets('Gecikmis filtresi tamamlanmis gorevleri disarida birakir', (
      tester,
    ) async {
      await pumpTaskList(tester);

      await selectFilter(tester, 'overdue');

      expect(isFilterSelected(tester, 'overdue'), isTrue);

      expect(taskCard('task-overdue'), findsOneWidget);

      expect(taskCard('task-mine'), findsNothing);

      expect(taskCard('task-unassigned'), findsNothing);

      // Tamamlanmis gorevin son tarihi gecmis
      // olsa bile gecikmis sayilmamalidir.
      expect(taskCard('task-completed'), findsNothing);

      expect(find.byType(TaskCard), findsOneWidget);
    });

    // TEST 6
    testWidgets('Filtre degisince genel istatistikler korunur', (tester) async {
      await pumpTaskList(tester);

      for (final filter in ['mine', 'unassigned', 'overdue']) {
        await selectFilter(tester, filter);

        expect(find.text('%25'), findsOneWidget);

        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('task-stat-Toplam')))
              .data,
          '4',
        );

        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('task-stat-Tamamlanan')))
              .data,
          '1',
        );

        expect(find.text('Tümü (4)'), findsOneWidget);
      }

      // Tumu filtresine geri don.
      await selectFilter(tester, 'all');

      expect(isFilterSelected(tester, 'all'), isTrue);

      expect(find.byType(TaskCard), findsNWidgets(4));
    });
  });

  // ==================================================
  // GRUP 3: BOS LISTE DURUMLARI
  // ==================================================

  group('TaskListView bos liste', () {
    // TEST 7
    testWidgets('Filtre sonucu bossa mesaj gosterilir ve tum listeye donulur', (
      tester,
    ) async {
      await pumpTaskList(tester, currentUserId: 'user-3', isHouseOwner: false);

      expect(find.text('Görevlerim (0)'), findsOneWidget);

      await selectFilter(tester, 'mine');

      expect(find.text('Size atanmış görev yok'), findsOneWidget);

      expect(find.byType(TaskCard), findsNothing);

      expect(find.text('Tüm Görevleri Göster'), findsOneWidget);

      await tapVisible(tester, find.text('Tüm Görevleri Göster'));

      expect(isFilterSelected(tester, 'all'), isTrue);

      expect(find.byType(TaskCard), findsNWidgets(4));

      expect(find.text('Size atanmış görev yok'), findsNothing);
    });

    // TEST 8
    testWidgets('Hic gorev yoksa bos liste ve olusturma butonu gosterilir', (
      tester,
    ) async {
      int createCount = 0;

      await pumpTaskList(
        tester,
        tasks: [],
        onCreateTask: () {
          createCount++;
        },
      );

      expect(find.text('Henüz görev yok'), findsOneWidget);

      expect(find.text('Tümü (0)'), findsOneWidget);

      expect(find.text('Görevlerim (0)'), findsOneWidget);

      expect(find.text('Atanmamış (0)'), findsOneWidget);

      expect(find.text('Gecikmiş (0)'), findsOneWidget);

      expect(
        find.text('Henüz tamamlanma oranı hesaplanamıyor.'),
        findsOneWidget,
      );

      expect(find.text('%0'), findsNothing);

      expect(find.byType(TaskCard), findsNothing);

      expect(find.text('Bekleyen görevler'), findsNothing);

      expect(find.text('Tamamlanan görevler'), findsNothing);

      final progress = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );

      expect(progress.value, 0.0);

      await tapVisible(tester, find.text('İlk Görevi Oluştur'));

      expect(createCount, 1);
    });
  });

  // ==================================================
  // GRUP 4: GOREV KARTI VERILERININ BAGLANMASI
  // ==================================================

  group('TaskListView gorev karti baglantilari', () {
    // TEST 9
    testWidgets('Gorev kartlarina dogru uye ve kullanici bilgileri aktarilir', (
      tester,
    ) async {
      final members = createTestMembers();

      // Ayni kullanici kimligine sahip ancak
      // baska eve ait olan kayit dikkate alinmaz.
      members.insert(
        0,
        HouseMemberModel(
          userId: 'user-2',
          houseId: 'house-2',
          displayName: 'Yanlış Üye',
          availableDays: [1],
        ),
      );

      await pumpTaskList(tester, members: members);

      final mineCard = tester.widget<TaskCard>(taskCard('task-mine'));

      final overdueCard = tester.widget<TaskCard>(taskCard('task-overdue'));

      final unassignedCard = tester.widget<TaskCard>(
        taskCard('task-unassigned'),
      );

      expect(mineCard.assignedMemberName, 'İlayda');

      expect(overdueCard.assignedMemberName, 'Zeynep');

      expect(unassignedCard.assignedMemberName, isNull);

      expect(mineCard.currentUserId, 'user-1');

      expect(mineCard.isHouseOwner, isTrue);

      expect(
        find.textContaining('Yanlış Üye', findRichText: true),
        findsNothing,
      );
    });
  });

  // ==================================================
  // GRUP 5: GOREV ISLEMLERININ BAGLANMASI
  // ==================================================

  group('TaskListView gorev islemleri', () {
    // TEST 10
    testWidgets('Duzenle islemi dogru gorevi ust ekrana iletir', (
      tester,
    ) async {
      final editedTasks = <TaskModel>[];

      await pumpTaskList(tester, onEditTask: editedTasks.add);

      await openTaskMenu(tester, 'task-mine');

      await tapVisible(tester, find.text('Düzenle'));

      expect(editedTasks, hasLength(1));

      expect(editedTasks.single.id, 'task-mine');

      expect(editedTasks.single.title, 'Bulaşıkları yıka');
    });

    // TEST 11
    testWidgets('Atama islemi dogru gorevi ust ekrana iletir', (tester) async {
      final assignedTasks = <TaskModel>[];

      await pumpTaskList(tester, onAssignTask: assignedTasks.add);

      await openTaskMenu(tester, 'task-unassigned');

      await tapVisible(tester, find.text('Görev ata'));

      expect(assignedTasks, hasLength(1));

      expect(assignedTasks.single.id, 'task-unassigned');

      expect(assignedTasks.single.isUnassigned, isTrue);
    });

    // TEST 12
    testWidgets('Silme islemi dogru gorevi ust ekrana iletir', (tester) async {
      final deletedTasks = <TaskModel>[];

      await pumpTaskList(tester, onDeleteTask: deletedTasks.add);

      await openTaskMenu(tester, 'task-overdue');

      await tapVisible(tester, find.text('Sil'));

      expect(deletedTasks, hasLength(1));

      expect(deletedTasks.single.id, 'task-overdue');

      // Liste kendi basina gorev silmez.
      // Silme islemi ust ekran ve servise aittir.
      expect(taskCard('task-overdue'), findsOneWidget);
    });

    // TEST 13
    testWidgets('Tamamlama islemi dogru gorevi ust ekrana iletir', (
      tester,
    ) async {
      final completedTasks = <TaskModel>[];

      await pumpTaskList(tester, onCompleteTask: completedTasks.add);

      final completeButton = find.descendant(
        of: taskCard('task-mine'),
        matching: find.text('Tamamla'),
      );

      await tapVisible(tester, completeButton);

      expect(completedTasks, hasLength(1));

      expect(completedTasks.single.id, 'task-mine');

      expect(completedTasks.single.assignedTo, 'user-1');

      // Liste gorevin durumunu kendisi degistirmez.
      // Yeni durum ust ekrandan gelmelidir.
      expect(completedTasks.single.isPending, isTrue);
    });
  });

  // ==================================================
  // GRUP 6: ISLEM GUVENLIGI VE LISTE GUNCELLEMESI
  // ==================================================

  group('TaskListView durum yonetimi', () {
    // TEST 14
    testWidgets('Yalnizca islem yapilan gorev mesgul olarak isaretlenir', (
      tester,
    ) async {
      int completeCount = 0;

      await pumpTaskList(
        tester,
        busyTaskIds: {'task-mine'},
        onCompleteTask: (_) {
          completeCount++;
        },
      );

      final busyCard = tester.widget<TaskCard>(taskCard('task-mine'));

      final otherCard = tester.widget<TaskCard>(taskCard('task-overdue'));

      final unassignedCard = tester.widget<TaskCard>(
        taskCard('task-unassigned'),
      );

      expect(busyCard.isBusy, isTrue);

      expect(otherCard.isBusy, isFalse);

      expect(unassignedCard.isBusy, isFalse);

      final busyButton = find.descendant(
        of: taskCard('task-mine'),
        matching: find.text('İşlem yapılıyor...'),
      );

      expect(busyButton, findsOneWidget);

      await tester.ensureVisible(busyButton);

      await tester.pump();

      await tester.tap(busyButton, warnIfMissed: false);

      // Islem animasyonu nedeniyle
      // pumpAndSettle kullanilmaz.
      await tester.pump();

      expect(completeCount, 0);
    });

    // TEST 15
    testWidgets('Yeni gorev verilerinde liste ve istatistikler guncellenir', (
      tester,
    ) async {
      final tasks = createTestTasks();

      await pumpTaskList(tester, tasks: tasks);

      await selectFilter(tester, 'mine');

      expect(find.byType(TaskCard), findsNWidgets(2));

      expect(find.text('%25'), findsOneWidget);

      // Bekleyen gorevin tamamlandigi yeni
      // veri listesi ust ekrandan gelir.
      final updatedTasks = tasks.map((task) {
        if (task.id != 'task-mine') {
          return task;
        }

        final now = DateTime.now();

        return task.copyWith(
          status: TaskStatus.completed,
          completedAt: now,
          completedBy: 'user-1',
          updatedAt: now,
        );
      }).toList();

      await tester.pumpWidget(buildTestApp(tasks: updatedTasks));

      await tester.pumpAndSettle();

      // Secili filtre veri guncellemesinde korunur.
      expect(isFilterSelected(tester, 'mine'), isTrue);

      expect(find.text('%50'), findsOneWidget);

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('task-stat-Toplam')))
            .data,
        '4',
      );

      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('task-stat-Tamamlanan')))
            .data,
        '2',
      );

      expect(find.byType(TaskCard), findsNWidgets(2));

      expect(find.text('Bekleyen görevler'), findsNothing);

      expect(find.text('Tamamlanan görevler'), findsOneWidget);

      final updatedCard = tester.widget<TaskCard>(taskCard('task-mine'));

      expect(updatedCard.task.isCompleted, isTrue);

      final completeButton = find.descendant(
        of: taskCard('task-mine'),
        matching: find.text('Tamamla'),
      );

      expect(completeButton, findsNothing);

      final progress = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );

      expect(progress.value, closeTo(0.50, 0.0001));
    });
  });
}

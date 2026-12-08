import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/models/task_model.dart';
import 'package:fridgemate/services/house_service.dart';
import 'package:fridgemate/services/task_service.dart';

import 'main_emulator_update.dart' as helpers;

// =========================================
// 1. FIREBASE TEST ORTAMININ BASLATILMASI
// =========================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kDebugMode ||
      kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android) {
    throw StateError(
      'Bu test yalnızca Android debug ortamında çalıştırılabilir.',
    );
  }

  final testApp = await Firebase.initializeApp(
    name: 'fridgemate-emulator',
    options: const FirebaseOptions(
      apiKey: 'AIzaSyAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
      appId: '1:1234567890:android:1234567890abcdef',
      messagingSenderId: '1234567890',
      projectId: 'demo-fridgemate',
    ),
  );

  if (testApp.options.projectId != 'demo-fridgemate') {
    throw StateError('Yanlış Firebase projesi!');
  }

  final auth = FirebaseAuth.instanceFor(app: testApp);

  await auth.useAuthEmulator('10.0.2.2', 9099);

  final firestore = FirebaseFirestore.instanceFor(app: testApp);

  firestore.settings = const Settings(persistenceEnabled: false);

  firestore.useFirestoreEmulator('10.0.2.2', 8080);

  final houseService = HouseService(firestore: firestore, auth: auth);

  final taskService = TaskService(firestore: firestore, auth: auth);

  debugPrint('FIREBASE TEST ORTAMI HAZIR');
  debugPrint('Proje: ${testApp.options.projectId}');

  runApp(
    TaskIntegrationTestApp(
      testResult: runTaskIntegrationTests(
        auth,
        firestore,
        houseService,
        taskService,
      ),
    ),
  );
}

// =========================================
// 2. TEST YARDIMCI FONKSIYONLARI
// =========================================

void verify(bool condition, String message) {
  if (!condition) {
    throw StateError(message);
  }
}

// Servis seviyesindeki reddetmeleri kontrol eder.
Future<void> expectServiceRejection(
  Future<void> Function() action, {
  bool allowPermissionDenied = false,
}) async {
  try {
    await action();
  } on TaskServiceException catch (error) {
    debugPrint('[BEKLENEN] Servis işlemi reddetti: $error');
    return;
  } on FirebaseException catch (error) {
    if (allowPermissionDenied && error.code == 'permission-denied') {
      debugPrint('[BEKLENEN] Yetkisiz işlem engellendi.');
      return;
    }

    rethrow;
  }

  throw StateError('Reddedilmesi gereken işleme izin verildi!');
}

// Model dogrulama hatalarini kontrol eder.
Future<void> expectFormatRejection(Future<void> Function() action) async {
  try {
    await action();
  } on FormatException catch (error) {
    debugPrint('[BEKLENEN] Geçersiz veri reddedildi: $error');
    return;
  }

  throw StateError('Geçersiz görev verisi kabul edildi!');
}

// Gorevin mevcut oldugunu dogrular.
Future<TaskModel> requireTask(
  TaskService taskService,
  String houseId,
  String taskId,
) async {
  final task = await taskService.getTask(houseId: houseId, taskId: taskId);

  if (task == null) {
    throw StateError('Görev bulunamadı: $taskId');
  }

  return task;
}

// Stream uzerinde beklenen gorev durumunu bekler.
Future<List<TaskModel>> waitForTasks(
  StreamIterator<List<TaskModel>> iterator,
  bool Function(List<TaskModel>) predicate,
) async {
  return (() async {
    while (await iterator.moveNext()) {
      final tasks = iterator.current;

      if (predicate(tasks)) {
        return tasks;
      }
    }

    throw StateError('Görev akışı beklenen sonucu vermeden kapandı.');
  })().timeout(const Duration(seconds: 30));
}

// =========================================
// 3. GOREV SERVISI ENTEGRASYON TESTLERI
// =========================================

Future<String> runTaskIntegrationTests(
  FirebaseAuth auth,
  FirebaseFirestore firestore,
  HouseService houseService,
  TaskService taskService,
) async {
  var passedTests = 0;

  const totalTests = 16;

  void pass(String message) {
    passedTests++;

    debugPrint('[BASARILI $passedTests/$totalTests] $message');
  }

  debugPrint('========================================');
  debugPrint('GOREV SERVISI ENTEGRASYON TESTLERI');
  debugPrint('========================================');

  try {
    // =====================================
    // TEST ORTAMININ HAZIRLANMASI
    // =====================================

    final uniqueId = DateTime.now().microsecondsSinceEpoch;

    final ownerEmail = 'task_owner_$uniqueId@example.com';

    final memberEmail = 'task_member_$uniqueId@example.com';

    final outsiderEmail = 'task_outsider_$uniqueId@example.com';

    final earlyDueDate = DateTime.utc(2030, 1, 10, 18);

    final lateDueDate = earlyDueDate.add(const Duration(days: 2));

    // Ev yoneticisi olusturulur.
    final owner = await helpers.createTestUser(
      auth: auth,
      firestore: firestore,
      email: ownerEmail,
      firstName: 'Test',
      lastName: 'Yönetici',
      availableDays: [1, 3, 5],
    );

    final houseId = await houseService.createHouse(
      name: 'Görev Entegrasyon Test Evi',
    );

    final house = await houseService.getHouse(houseId);

    if (house == null) {
      throw StateError('Test evi oluşturulamadı.');
    }

    // Normal ev uyesi olusturulur.
    final member = await helpers.createTestUser(
      auth: auth,
      firestore: firestore,
      email: memberEmail,
      firstName: 'Test',
      lastName: 'Üye',
      availableDays: [2, 4, 6],
    );

    final joinedHouseId = await houseService.joinHouse(
      inviteCode: house.inviteCode,
    );

    verify(joinedHouseId == houseId, 'Normal üye yanlış eve katıldı.');

    final tasksCollection = firestore
        .collection('houses')
        .doc(houseId)
        .collection('tasks');

    Future<void> signInOwner() {
      return helpers.signInTestUser(
        auth: auth,
        email: ownerEmail,
        expectedUid: owner.uid,
      );
    }

    Future<void> signInMember() {
      return helpers.signInTestUser(
        auth: auth,
        email: memberEmail,
        expectedUid: member.uid,
      );
    }

    await signInOwner();

    debugPrint('[HAZIR] Test evi oluşturuldu.');
    debugPrint('[HAZIR] İki ev üyesi hazır.');
    debugPrint('Ev ID: $houseId');

    // =====================================
    // TEST 1 - ATANMAMIS GOREV OLUSTURMA
    // =====================================

    final taskAId = await taskService.createTask(
      houseId: houseId,
      title: '  Bulaşıkları yıka  ',
      description: '  Mutfaktaki bulaşıkları temizle.  ',
      weight: 3,
      dueDate: lateDueDate,
    );

    final taskA = await requireTask(taskService, houseId, taskAId);

    verify(
      taskA.title == 'Bulaşıkları yıka',
      'Görev başlığı doğru kaydedilmedi.',
    );

    verify(
      taskA.description == 'Mutfaktaki bulaşıkları temizle.',
      'Görev açıklaması doğru kaydedilmedi.',
    );

    verify(taskA.houseId == houseId, 'Görevin ev kimliği hatalı.');

    verify(taskA.createdBy == owner.uid, 'Görevi oluşturan kullanıcı hatalı.');

    verify(
      taskA.isPending && taskA.isUnassigned,
      'Yeni görev bekleyen ve atanmamış olmalıdır.',
    );

    verify(
      taskA.createdAt != null && taskA.updatedAt != null,
      'Sunucu tarihleri kaydedilmedi.',
    );

    verify(
      taskA.dueDate.isAtSameMomentAs(lateDueDate),
      'Görevin son teslim tarihi hatalı.',
    );

    // Firestore belgesi dogrudan kontrol edilir.
    final rawTaskA = await tasksCollection
        .doc(taskAId)
        .get(const GetOptions(source: Source.server));

    final rawData = rawTaskA.data();

    verify(
      rawData != null &&
          rawData['createdAt'] is Timestamp &&
          rawData['updatedAt'] is Timestamp &&
          rawData['assignedTo'] == null &&
          rawData['assignedAt'] == null,
      'Firestore görev belgesi tutarsız.',
    );

    pass('Atanmamış görev oluşturuldu.');

    // =====================================
    // TEST 2 - ATANMIS GOREV OLUSTURMA
    // =====================================

    await signInMember();

    final taskBId = await taskService.createTask(
      houseId: houseId,
      title: 'Evi süpür',
      description: 'Bütün odaları süpür.',
      weight: 4,
      dueDate: earlyDueDate,
      assignedTo: member.uid,
    );

    final taskB = await requireTask(taskService, houseId, taskBId);

    verify(
      taskB.createdBy == member.uid,
      'Normal üyenin oluşturduğu görev hatalı.',
    );

    verify(taskB.assignedTo == member.uid, 'Atanan kullanıcı hatalı.');

    verify(
      taskB.assignedAt != null && taskB.createdAt != null,
      'Atama veya oluşturma tarihi eksik.',
    );

    verify(
      taskB.assignedAt!.isAtSameMomentAs(taskB.createdAt!),
      'İlk atama tarihi oluşturma tarihiyle eşleşmiyor.',
    );

    verify(taskB.isPending, 'Yeni görev bekliyor durumunda olmalıdır.');

    pass('Normal üye atanmış görev oluşturdu.');

    // =====================================
    // TEST 3 - OKUMA, LISTELEME VE SIRALAMA
    // =====================================

    await signInOwner();

    final taskCId = await taskService.createTask(
      houseId: houseId,
      title: 'Çöpleri çıkar',
      weight: 2,
      dueDate: earlyDueDate,
    );

    final allTasks = await taskService.getTasks(houseId);

    verify(allTasks.length == 3, 'Görev listesinde üç görev bulunmalıdır.');

    verify(
      listEquals(allTasks.map((task) => task.id).toList(), [
        taskBId,
        taskCId,
        taskAId,
      ]),
      'Görev sıralaması hatalı.',
    );

    final missingTask = await taskService.getTask(
      houseId: houseId,
      taskId: 'nonexistent-task-$uniqueId',
    );

    verify(missingTask == null, 'Bulunmayan görev null döndürmelidir.');

    pass('Görevler okundu ve doğru sıralandı.');

    // =====================================
    // TEST 4 - ANLIK GOREV TAKIBI
    // =====================================

    final iterator = StreamIterator<List<TaskModel>>(
      taskService.watchTasks(houseId),
    );

    try {
      final initialTasks = await waitForTasks(
        iterator,
        (tasks) => tasks.length == 3,
      );

      verify(
        initialTasks.any((task) => task.id == taskAId),
        'İlk görev akışı eksik.',
      );

      await taskService.updateTask(
        houseId: houseId,
        taskId: taskAId,
        title: 'Bulaşıkları düzenli yıka',
        description: taskA.description,
        weight: taskA.weight,
        dueDate: taskA.dueDate,
      );

      final updatedTasks = await waitForTasks(
        iterator,
        (tasks) => tasks.any(
          (task) =>
              task.id == taskAId && task.title == 'Bulaşıkları düzenli yıka',
        ),
      );

      verify(
        updatedTasks.length == 3,
        'Anlık güncellemede görev sayısı bozuldu.',
      );
    } finally {
      await iterator.cancel();
    }

    pass('Görev değişikliği anlık olarak izlendi.');

    // =====================================
    // TEST 5 - GOREV DUZENLEME
    // =====================================

    final newDueDate = earlyDueDate.add(const Duration(hours: 2));

    // Yonetici normal uyenin gorevini duzenler.
    await taskService.updateTask(
      houseId: houseId,
      taskId: taskBId,
      title: '  Evi detaylı süpür  ',
      description: 'Salon ve bütün odalar.',
      weight: 5,
      dueDate: newDueDate,
    );

    final updatedTaskB = await requireTask(taskService, houseId, taskBId);

    verify(
      updatedTaskB.title == 'Evi detaylı süpür',
      'Güncellenen görev başlığı hatalı.',
    );

    verify(
      updatedTaskB.description == 'Salon ve bütün odalar.',
      'Güncellenen açıklama hatalı.',
    );

    verify(updatedTaskB.weight == 5, 'Görev ağırlığı güncellenmedi.');

    verify(
      updatedTaskB.dueDate.isAtSameMomentAs(newDueDate),
      'Son teslim tarihi güncellenmedi.',
    );

    verify(
      updatedTaskB.createdBy == member.uid &&
          updatedTaskB.assignedTo == member.uid,
      'Görevin kullanıcı bilgileri bozuldu.',
    );

    verify(
      updatedTaskB.createdAt!.isAtSameMomentAs(taskB.createdAt!),
      'Oluşturma tarihi değişti.',
    );

    verify(
      updatedTaskB.assignedAt!.isAtSameMomentAs(taskB.assignedAt!),
      'Düzenleme sırasında atama tarihi değişti.',
    );

    pass('Görev bilgileri güvenli şekilde düzenlendi.');

    // =====================================
    // TEST 6 - MANUEL GOREV ATAMA
    // =====================================

    await taskService.assignTask(
      houseId: houseId,
      taskId: taskAId,
      userId: member.uid,
    );

    final assignedTask = await requireTask(taskService, houseId, taskAId);

    verify(
      assignedTask.isAssignedTo(member.uid),
      'Görev normal üyeye atanmadı.',
    );

    verify(assignedTask.assignedAt != null, 'Atama tarihi kaydedilmedi.');

    verify(
      assignedTask.assignedAt!.isAtSameMomentAs(assignedTask.updatedAt!),
      'Atama ve güncelleme zamanları tutarsız.',
    );

    pass('Manuel görev atama başarılı.');

    // =====================================
    // TEST 7 - YENIDEN ATAMA
    // =====================================

    // Ayni kisi secildiginde tarih korunmalidir.
    await taskService.assignTask(
      houseId: houseId,
      taskId: taskAId,
      userId: member.uid,
    );

    final sameAssignment = await requireTask(taskService, houseId, taskAId);

    verify(
      sameAssignment.assignedAt!.isAtSameMomentAs(assignedTask.assignedAt!),
      'Aynı kişiye atamada tarih değişti.',
    );

    verify(
      sameAssignment.updatedAt!.isAtSameMomentAs(assignedTask.updatedAt!),
      'Gereksiz güncelleme yapıldı.',
    );

    // Gorev baska bir uyeye atanir.
    await taskService.assignTask(
      houseId: houseId,
      taskId: taskAId,
      userId: owner.uid,
    );

    final reassignedTask = await requireTask(taskService, houseId, taskAId);

    verify(reassignedTask.isAssignedTo(owner.uid), 'Yeniden atama başarısız.');

    verify(
      !reassignedTask.assignedAt!.isBefore(assignedTask.assignedAt!),
      'Yeni atama tarihi eski tarihten önce.',
    );

    verify(
      reassignedTask.assignedAt!.isAtSameMomentAs(reassignedTask.updatedAt!),
      'Yeniden atama tarihleri tutarsız.',
    );

    pass('Yeniden atama ve tarih kontrolü başarılı.');

    // =====================================
    // TEST 8 - GOREV ATAMASINI KALDIRMA
    // =====================================

    await taskService.unassignTask(houseId: houseId, taskId: taskAId);

    final unassignedTask = await requireTask(taskService, houseId, taskAId);

    verify(
      unassignedTask.isUnassigned &&
          unassignedTask.assignedTo == null &&
          unassignedTask.assignedAt == null,
      'Atama bilgileri tamamen kaldırılmadı.',
    );

    verify(
      unassignedTask.isPending,
      'Atama kaldırılırken görev durumu değişti.',
    );

    // Zaten atanmamis gorevde tekrar yazim olmamali.
    await taskService.unassignTask(houseId: houseId, taskId: taskAId);

    final stillUnassigned = await requireTask(taskService, houseId, taskAId);

    verify(
      stillUnassigned.updatedAt!.isAtSameMomentAs(unassignedTask.updatedAt!),
      'Gereksiz atama kaldırma işlemi yapıldı.',
    );

    pass('Görev ataması başarıyla kaldırıldı.');

    // =====================================
    // TEST 9 - NORMAL UYE YETKILERI
    // =====================================

    // Sonraki testler icin gorevi normal uyeye ata.
    await taskService.assignTask(
      houseId: houseId,
      taskId: taskAId,
      userId: member.uid,
    );

    await signInMember();

    await expectServiceRejection(() async {
      await taskService.updateTask(
        houseId: houseId,
        taskId: taskAId,
        title: 'Yetkisiz değişiklik',
        description: '',
        weight: 1,
        dueDate: earlyDueDate,
      );
    });

    await expectServiceRejection(() async {
      await taskService.assignTask(
        houseId: houseId,
        taskId: taskAId,
        userId: owner.uid,
      );
    });

    await expectServiceRejection(() async {
      await taskService.unassignTask(houseId: houseId, taskId: taskAId);
    });

    await expectServiceRejection(() async {
      await taskService.deleteTask(houseId: houseId, taskId: taskAId);
    });

    // Normal uye kendi olusturdugu gorevi
    // duzenleyebilmelidir.
    await taskService.updateTask(
      houseId: houseId,
      taskId: taskBId,
      title: 'Kendi oluşturduğum görev',
      description: updatedTaskB.description,
      weight: updatedTaskB.weight,
      dueDate: updatedTaskB.dueDate,
    );

    final ownTask = await requireTask(taskService, houseId, taskBId);

    verify(
      ownTask.title == 'Kendi oluşturduğum görev',
      'Normal üye kendi görevini düzenleyemedi.',
    );

    pass('Normal üyenin yönetim yetkileri doğrulandı.');

    // =====================================
    // TEST 10 - BASKASININ GOREVINI TAMAMLAMA
    // =====================================

    await signInOwner();

    await expectServiceRejection(() async {
      await taskService.completeTask(houseId: houseId, taskId: taskAId);
    });

    // Atanmamis gorev de tamamlanamamali.
    await expectServiceRejection(() async {
      await taskService.completeTask(houseId: houseId, taskId: taskCId);
    });

    final protectedTask = await requireTask(taskService, houseId, taskAId);

    verify(
      protectedTask.isPending &&
          protectedTask.completedAt == null &&
          protectedTask.completedBy == null,
      'Yetkisiz işlem görev durumunu değiştirdi.',
    );

    pass('Yetkisiz görev tamamlama engellendi.');

    // =====================================
    // TEST 11 - KENDI GOREVINI TAMAMLAMA
    // =====================================

    await signInMember();

    await taskService.completeTask(houseId: houseId, taskId: taskAId);

    final completedTask = await requireTask(taskService, houseId, taskAId);

    verify(
      completedTask.isCompleted && !completedTask.isPending,
      'Görev tamamlandı durumuna geçmedi.',
    );

    verify(
      completedTask.completedBy == member.uid,
      'Görevi tamamlayan kullanıcı hatalı.',
    );

    verify(
      completedTask.completedAt != null && completedTask.assignedAt != null,
      'Tamamlama veya atama zamanı eksik.',
    );

    verify(
      !completedTask.completedAt!.isBefore(completedTask.assignedAt!),
      'Tamamlama tarihi atama tarihinden önce.',
    );

    verify(
      completedTask.completedAt!.isAtSameMomentAs(completedTask.updatedAt!),
      'Tamamlama ve güncelleme tarihleri tutarsız.',
    );

    verify(
      !completedTask.isOverdue,
      'Tamamlanmış görev gecikmiş gösteriliyor.',
    );

    final tasksAfterCompletion = await taskService.getTasks(houseId);

    verify(
      tasksAfterCompletion.last.id == taskAId,
      'Tamamlanan görev listenin sonunda değil.',
    );

    pass('Atanan üye kendi görevini tamamladı.');

    // =====================================
    // TEST 12 - TAMAMLANMIS GOREVLERIN KORUNMASI
    // =====================================

    await expectServiceRejection(() async {
      await taskService.completeTask(houseId: houseId, taskId: taskAId);
    });

    await signInOwner();

    await expectServiceRejection(() async {
      await taskService.updateTask(
        houseId: houseId,
        taskId: taskAId,
        title: 'Geçmiş görev değişikliği',
        description: '',
        weight: 5,
        dueDate: earlyDueDate,
      );
    });

    await expectServiceRejection(() async {
      await taskService.assignTask(
        houseId: houseId,
        taskId: taskAId,
        userId: owner.uid,
      );
    });

    await expectServiceRejection(() async {
      await taskService.unassignTask(houseId: houseId, taskId: taskAId);
    });

    await expectServiceRejection(() async {
      await taskService.deleteTask(houseId: houseId, taskId: taskAId);
    });

    final preservedTask = await requireTask(taskService, houseId, taskAId);

    verify(
      mapEquals(preservedTask.toMap(), completedTask.toMap()),
      'Tamamlanan görevin geçmiş bilgileri değişti.',
    );

    pass('Tamamlanmış görevün geçmiş bilgileri korundu.');

    // =====================================
    // TEST 13 - BEKLEYEN GOREVI SILME
    // =====================================

    await taskService.deleteTask(houseId: houseId, taskId: taskCId);

    final deletedTask = await taskService.getTask(
      houseId: houseId,
      taskId: taskCId,
    );

    verify(deletedTask == null, 'Silinen görev hâlâ okunabiliyor.');

    final deletedSnapshot = await tasksCollection
        .doc(taskCId)
        .get(const GetOptions(source: Source.server));

    verify(!deletedSnapshot.exists, 'Görev Firestore üzerinden silinmedi.');

    final remainingTasks = await taskService.getTasks(houseId);

    verify(remainingTasks.length == 2, 'Silme sonrasında görev sayısı hatalı.');

    pass('Bekleyen görev başarıyla silindi.');

    // =====================================
    // TEST 14 - GECERSIZ VERILER
    // =====================================

    await expectFormatRejection(() async {
      await taskService.createTask(
        houseId: houseId,
        title: '   ',
        weight: 3,
        dueDate: earlyDueDate,
      );
    });

    await expectFormatRejection(() async {
      await taskService.createTask(
        houseId: houseId,
        title: 'Geçersiz ağırlık',
        weight: 6,
        dueDate: earlyDueDate,
      );
    });

    await expectFormatRejection(() async {
      await taskService.updateTask(
        houseId: houseId,
        taskId: taskBId,
        title: 'Geçersiz güncelleme',
        description: '',
        weight: 0,
        dueDate: earlyDueDate,
      );
    });

    await expectServiceRejection(() async {
      await taskService.getTask(houseId: houseId, taskId: '../invalid-task');
    });

    await expectServiceRejection(() async {
      await taskService.assignTask(
        houseId: houseId,
        taskId: taskBId,
        userId: 'nonexistent-user-$uniqueId',
      );
    });

    final tasksAfterInvalidOperations = await taskService.getTasks(houseId);

    verify(
      tasksAfterInvalidOperations.length == 2,
      'Geçersiz işlem görev oluşturdu.',
    );

    final unchangedTaskB = await requireTask(taskService, houseId, taskBId);

    verify(
      unchangedTaskB.weight == 5 && unchangedTaskB.assignedTo == member.uid,
      'Geçersiz işlem mevcut görevi değiştirdi.',
    );

    pass('Geçersiz görev verileri engellendi.');

    // =====================================
    // TEST 15 - EV DISINDAKI KULLANICI
    // =====================================

    final outsider = await helpers.createTestUser(
      auth: auth,
      firestore: firestore,
      email: outsiderEmail,
      firstName: 'Test',
      lastName: 'Dış Kullanıcı',
      availableDays: [1, 2],
    );

    verify(
      outsider.uid != owner.uid && outsider.uid != member.uid,
      'Dış kullanıcı kimliği hatalı.',
    );

    final outsiderHouseId = await houseService.getCurrentHouseId();

    verify(outsiderHouseId == null, 'Dış kullanıcı zaten bir eve üye.');

    await expectServiceRejection(() async {
      await taskService.getTasks(houseId);
    }, allowPermissionDenied: true);

    await expectServiceRejection(() async {
      await taskService.getTask(houseId: houseId, taskId: taskBId);
    }, allowPermissionDenied: true);

    await expectServiceRejection(() async {
      await taskService.createTask(
        houseId: houseId,
        title: 'İzinsiz görev',
        weight: 3,
        dueDate: earlyDueDate,
      );
    }, allowPermissionDenied: true);

    await expectServiceRejection(() async {
      await taskService.deleteTask(houseId: houseId, taskId: taskBId);
    }, allowPermissionDenied: true);

    // Yonetici kendi evindeki gorevi dis kullaniciya
    // atayamamalidir.
    await signInOwner();

    await expectServiceRejection(() async {
      await taskService.assignTask(
        houseId: houseId,
        taskId: taskBId,
        userId: outsider.uid,
      );
    });

    final finalTaskB = await requireTask(taskService, houseId, taskBId);

    verify(
      finalTaskB.assignedTo == member.uid,
      'Dış kullanıcı nedeniyle atama bilgisi değişti.',
    );

    pass('Ev dışındaki kullanıcı erişimi engellendi.');

    // =====================================
    // TEST 16 - GIRIS YAPMAMIS KULLANICI
    // =====================================

    await auth.signOut();

    verify(
      auth.currentUser == null,
      'Test kullanıcısının oturumu kapatılmadı.',
    );

    await expectServiceRejection(() async {
      await taskService.getTasks(houseId);
    });

    await expectServiceRejection(() async {
      await taskService.getTask(houseId: houseId, taskId: taskBId);
    });

    await expectServiceRejection(() async {
      await taskService.createTask(
        houseId: houseId,
        title: 'Oturumsuz görev',
        weight: 2,
        dueDate: earlyDueDate,
      );
    });

    await expectServiceRejection(() async {
      await taskService.completeTask(houseId: houseId, taskId: taskBId);
    });

    pass('Giriş yapmamış kullanıcı engellendi.');

    // =====================================
    // NIHAI TEST SONUCU
    // =====================================

    verify(passedTests == totalTests, 'Bütün testler tamamlanmadı.');

    debugPrint('========================================');
    debugPrint('$passedTests/$totalTests TEST BASARILI');
    debugPrint('GOREV SERVISI ENTEGRASYONU BASARILI');
    debugPrint('Ev ID: $houseId');
    debugPrint('Tamamlanan görev ID: $taskAId');
    debugPrint('Bekleyen görev ID: $taskBId');
    debugPrint('Silinen görev ID: $taskCId');
    debugPrint('========================================');

    return '$passedTests/$totalTests görev entegrasyon testi başarılı!';
  } catch (error, stackTrace) {
    debugPrint('========================================');
    debugPrint('GOREV ENTEGRASYON TESTI BASARISIZ');
    debugPrint('Başarılı test: $passedTests/$totalTests');
    debugPrint('Hata: $error');
    debugPrint('$stackTrace');
    debugPrint('========================================');

    rethrow;
  }
}

// =========================================
// 4. TEST SONUC EKRANI
// =========================================

class TaskIntegrationTestApp extends StatelessWidget {
  final Future<String> testResult;

  const TaskIntegrationTestApp({super.key, required this.testResult});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        appBar: AppBar(title: const Text('FridgeMate Görev Testleri')),
        body: FutureBuilder<String>(
          future: testResult,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 20),
                    Text(
                      'Görev entegrasyon testleri çalışıyor...',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 64,
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Görev entegrasyon testi başarısız.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      SelectableText(
                        '${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Colors.green,
                      size: 72,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      snapshot.data ?? '',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    const Text('Proje: demo-fridgemate'),
                    const SizedBox(height: 16),
                    const Text('Görev oluşturma ve okuma başarılı'),
                    const Text('Anlık görev takibi başarılı'),
                    const Text('Görev düzenleme başarılı'),
                    const Text('Görev atama başarılı'),
                    const Text('Görev tamamlama başarılı'),
                    const Text('Görev silme başarılı'),
                    const Text('Yetkisiz işlemler engellendi'),
                    const Text('Geçmiş görevler korundu'),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

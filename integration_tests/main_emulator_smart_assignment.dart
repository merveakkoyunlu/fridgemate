import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/algorithms/smart_task_assignment.dart';
import 'package:fridgemate/models/task_model.dart';
import 'package:fridgemate/services/house_service.dart';
import 'package:fridgemate/services/task_service.dart';

import 'main_emulator_update.dart' as helpers;

// =========================================
// 1. FIREBASE TEST ORTAMI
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
    SmartAssignmentTestApp(
      testResult: runSmartAssignmentTests(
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

Future<TaskModel> requireTask(
  TaskService service,
  String houseId,
  String taskId,
) async {
  final task = await service.getTask(houseId: houseId, taskId: taskId);

  if (task == null) {
    throw StateError('Görev bulunamadı: $taskId');
  }

  return task;
}

Future<void> expectRejection(
  Future<void> Function() action, {
  bool allowPermissionDenied = false,
}) async {
  try {
    await action();
  } on TaskServiceException catch (error) {
    debugPrint('[BEKLENEN RED] $error');
    return;
  } on FirebaseException catch (error) {
    if (allowPermissionDenied && error.code == 'permission-denied') {
      debugPrint('[BEKLENEN RED] Yetkisiz Firebase erişimi.');
      return;
    }

    rethrow;
  }

  throw StateError('Reddedilmesi gereken işleme izin verildi.');
}

Future<bool> tryConcurrentConfirmation(
  TaskService service,
  SmartAssignmentPreview preview,
) async {
  try {
    await service.confirmSmartAssignment(preview: preview);

    return true;
  } on TaskServiceException catch (error) {
    debugPrint('[BEKLENEN CAKISMA] $error');
    return false;
  } on FirebaseException catch (error) {
    if (error.code == 'aborted') {
      debugPrint('[TRANSACTION CAKISMASI] $error');
      return false;
    }

    rethrow;
  }
}

// =========================================
// 3. AKILLI ATAMA ENTEGRASYON TESTLERI
// =========================================

Future<String> runSmartAssignmentTests(
  FirebaseAuth auth,
  FirebaseFirestore firestore,
  HouseService houseService,
  TaskService taskService,
) async {
  var passedTests = 0;

  const totalTests = 22;

  void pass(String message) {
    passedTests++;

    debugPrint('[BASARILI $passedTests/$totalTests] $message');
  }

  debugPrint('========================================');
  debugPrint('AKILLI GOREV ATAMA ENTEGRASYON TESTLERI');
  debugPrint('========================================');

  try {
    // =====================================
    // TEST ORTAMININ HAZIRLANMASI
    // =====================================

    final uniqueId = DateTime.now().microsecondsSinceEpoch;

    final ownerEmail = 'smart_owner_$uniqueId@example.com';

    final memberEmail = 'smart_member_$uniqueId@example.com';

    final outsiderEmail = 'smart_outsider_$uniqueId@example.com';

    const allDays = [1, 2, 3, 4, 5, 6, 7];

    final dueDate = DateTime.now().add(const Duration(days: 10));

    final owner = await helpers.createTestUser(
      auth: auth,
      firestore: firestore,
      email: ownerEmail,
      firstName: 'Akıllı Atama',
      lastName: 'Yönetici',
      availableDays: allDays,
    );

    final houseId = await houseService.createHouse(
      name: 'Akıllı Atama Test Evi',
    );

    final house = await houseService.getHouse(houseId);

    verify(house != null, 'Test evi oluşturulamadı.');

    final member = await helpers.createTestUser(
      auth: auth,
      firestore: firestore,
      email: memberEmail,
      firstName: 'Akıllı Atama',
      lastName: 'Üye',
      availableDays: allDays,
    );

    final joinedHouseId = await houseService.joinHouse(
      inviteCode: house!.inviteCode,
    );

    verify(joinedHouseId == houseId, 'Üye yanlış eve katıldı.');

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

    Future<void> updateAvailability(List<int> days) {
      return houseService.updateAvailability(
        houseId: houseId,
        availableDays: days,
      );
    }

    Future<String> createTask(
      String title, {
      int weight = 3,
      String? assignedTo,
      DateTime? deadline,
    }) {
      return taskService.createTask(
        houseId: houseId,
        title: title,
        description: 'Akıllı atama entegrasyon testi.',
        weight: weight,
        dueDate: deadline ?? dueDate,
        assignedTo: assignedTo,
      );
    }

    Future<TaskModel> readTask(String taskId) {
      return requireTask(taskService, houseId, taskId);
    }

    Future<SmartAssignmentPreview> previewTask(String taskId) {
      return taskService.previewSmartAssignment(
        houseId: houseId,
        taskId: taskId,
      );
    }

    Future<void> confirm(SmartAssignmentPreview preview) {
      return taskService.confirmSmartAssignment(preview: preview);
    }

    Future<void> verifyUnassigned(String taskId) async {
      final task = await readTask(taskId);

      verify(
        task.isPending && task.isUnassigned && task.assignedAt == null,
        'Görev atanmamış durumda kalmalıydı.',
      );
    }

    await signInOwner();

    debugPrint('[HAZIR] Test evi oluşturuldu.');
    debugPrint('[HAZIR] İki test üyesi hazır.');
    debugPrint('Ev ID: $houseId');

    // =====================================
    // TEST 1 - ATAMA ONERISI OLUSTURMA
    // =====================================

    await createTask('Yönetici iş yükü 1', weight: 5, assignedTo: owner.uid);

    await createTask('Yönetici iş yükü 2', weight: 3, assignedTo: owner.uid);

    await createTask('Üye iş yükü 1', weight: 2, assignedTo: member.uid);

    final targetId = await createTask('Akıllı atanacak görev', weight: 3);

    final beforePreview = await readTask(targetId);

    final initialPreview = await previewTask(targetId);

    verify(
      initialPreview.result.hasRecommendation,
      'Atama önerisi oluşturulamadı.',
    );

    verify(initialPreview.task.id == targetId, 'Öneri yanlış göreve ait.');

    verify(
      initialPreview.result.status == SmartAssignmentStatus.recommended,
      'Öneri durumu hatalı.',
    );

    pass('Akıllı atama önerisi oluşturuldu.');

    // =====================================
    // TEST 2 - ONERI VERITABANINA YAZMAZ
    // =====================================

    final afterPreview = await readTask(targetId);

    verify(
      mapEquals(beforePreview.toMap(), afterPreview.toMap()),
      'Öneri sırasında görev belgesi değiştirildi.',
    );

    await verifyUnassigned(targetId);

    pass('Öneri sırasında Firestore verisi değişmedi.');

    // =====================================
    // TEST 3 - EN DUSUK IS YUKUNU SECME
    // =====================================

    verify(
      initialPreview.result.recommendedUserId == member.uid,
      'En düşük iş yüküne sahip üye seçilmedi.',
    );

    verify(
      initialPreview.result.recommendation!.totalWeight == 2,
      'Üyenin haftalık iş yükü hatalı.',
    );

    verify(
      initialPreview.result.candidates.length == 2,
      'Uygun aday sayısı hatalı.',
    );

    verify(
      initialPreview.result.candidates.last.totalWeight == 8,
      'Yöneticinin haftalık iş yükü hatalı.',
    );

    pass('En düşük ağırlıklı iş yüküne sahip üye seçildi.');

    // =====================================
    // TEST 4 - MUSAIT OLMAYAN UYEYI ELEME
    // =====================================

    await signInMember();

    await updateAvailability([]);

    await signInOwner();

    final availabilityPreview = await previewTask(targetId);

    verify(
      availabilityPreview.result.recommendedUserId == owner.uid,
      'Müsait olmayan üye elenmedi.',
    );

    verify(
      availabilityPreview.result.candidates.length == 1,
      'Müsait olmayan üye aday listesinde bulundu.',
    );

    await signInMember();

    await updateAvailability(allDays);

    await signInOwner();

    pass('Müsait olmayan üye aday listesinden çıkarıldı.');

    // =====================================
    // TEST 5 - ONAYLANAN ONERIYI KAYDETME
    // =====================================

    final approvedPreview = await previewTask(targetId);

    verify(
      approvedPreview.result.recommendedUserId == member.uid,
      'Onay öncesi öneri hatalı.',
    );

    await confirm(approvedPreview);

    final assignedTask = await readTask(targetId);

    verify(
      assignedTask.assignedTo == member.uid,
      'Onaylanan öneri kaydedilmedi.',
    );

    verify(assignedTask.isPending, 'Atama sırasında görev durumu değişti.');

    verify(
      assignedTask.weight == beforePreview.weight &&
          assignedTask.title == beforePreview.title &&
          assignedTask.description == beforePreview.description &&
          assignedTask.createdBy == beforePreview.createdBy &&
          assignedTask.dueDate.isAtSameMomentAs(beforePreview.dueDate),
      'Atama sırasında diğer görev alanları değişti.',
    );

    pass('Onaylanan görev ataması Firestore’a kaydedildi.');

    // =====================================
    // TEST 6 - SUNUCU ATAMA TARIHI
    // =====================================

    final rawAssignedTask = await firestore
        .collection('houses')
        .doc(houseId)
        .collection('tasks')
        .doc(targetId)
        .get(const GetOptions(source: Source.server));

    final rawData = rawAssignedTask.data();

    verify(
      rawData != null &&
          rawData['assignedAt'] is Timestamp &&
          rawData['updatedAt'] is Timestamp,
      'Sunucu atama zamanı kaydedilmedi.',
    );

    verify(
      rawData!['assignedAt'] == rawData['updatedAt'],
      'Atama ve güncelleme zamanları tutarsız.',
    );

    verify(
      assignedTask.assignedAt != null &&
          assignedTask.createdAt != null &&
          !assignedTask.assignedAt!.isBefore(assignedTask.createdAt!),
      'Atama tarihi oluşturma tarihinden önce.',
    );

    pass('Sunucu tarafından kaydedilen atama tarihi doğrulandı.');

    // =====================================
    // TEST 7 - YENI ATAMANIN IS YUKUNE ETKISI
    // =====================================

    final nextTaskId = await createTask('Sonraki akıllı görev', weight: 4);

    final nextPreview = await previewTask(nextTaskId);

    verify(
      nextPreview.result.recommendedUserId == member.uid,
      'Sonraki görev için yanlış üye seçildi.',
    );

    verify(
      nextPreview.result.recommendation!.totalWeight == 5,
      'Yeni atama haftalık iş yüküne eklenmedi.',
    );

    pass('Yeni atama haftalık iş yüküne eklendi.');

    // =====================================
    // TEST 8 - GUNCEL IS YUKUNE GORE SECIM
    // =====================================

    await confirm(nextPreview);

    final thirdTaskId = await createTask('Üçüncü akıllı görev', weight: 2);

    final thirdPreview = await previewTask(thirdTaskId);

    verify(
      thirdPreview.result.recommendedUserId == owner.uid,
      'Güncel iş yüküne göre seçim yapılmadı.',
    );

    verify(
      thirdPreview.result.recommendation!.totalWeight == 8,
      'Yöneticinin iş yükü hatalı.',
    );

    pass('Artan iş yüküne göre sonraki öneri değişti.');

    // =====================================
    // TEST 9 - UYGUN UYE BULUNAMAMASI
    // =====================================

    await updateAvailability([]);

    await signInMember();

    await updateAvailability([]);

    await signInOwner();

    final noAvailablePreview = await previewTask(thirdTaskId);

    verify(
      noAvailablePreview.result.status ==
          SmartAssignmentStatus.noAvailableMembers,
      'Uygun üye bulunamadığında sonuç hatalı.',
    );

    verify(
      !noAvailablePreview.result.hasRecommendation,
      'Uygun olmayan üyeye atama önerildi.',
    );

    await expectRejection(() async {
      await confirm(noAvailablePreview);
    });

    await verifyUnassigned(thirdTaskId);

    await updateAvailability(allDays);

    await signInMember();

    await updateAvailability(allDays);

    await signInOwner();

    pass('Uygun üye yokken atama yapılmadı.');

    // =====================================
    // TEST 10 - GECIKMIS GOREV
    // =====================================

    final overdueTaskId = await createTask(
      'Gecikmiş görev',
      deadline: DateTime.now().subtract(const Duration(days: 1)),
    );

    final overduePreview = await previewTask(overdueTaskId);

    verify(
      overduePreview.result.status == SmartAssignmentStatus.deadlinePassed,
      'Gecikmiş görev durumu doğru belirlenmedi.',
    );

    await expectRejection(() async {
      await confirm(overduePreview);
    });

    await verifyUnassigned(overdueTaskId);

    pass('Gecikmiş göreve akıllı atama yapılmadı.');

    // =====================================
    // TEST 11 - MANUEL ATAMAYI KORUMA
    // =====================================

    final manualTaskId = await createTask(
      'Manuel atanmış görev',
      weight: 1,
      assignedTo: owner.uid,
    );

    final manualBefore = await readTask(manualTaskId);

    final manualPreview = await previewTask(manualTaskId);

    verify(
      manualPreview.result.status == SmartAssignmentStatus.taskAlreadyAssigned,
      'Mevcut atama doğru belirlenmedi.',
    );

    await expectRejection(() async {
      await confirm(manualPreview);
    });

    final manualAfter = await readTask(manualTaskId);

    verify(
      mapEquals(manualBefore.toMap(), manualAfter.toMap()),
      'Manuel atama değiştirildi.',
    );

    pass('Mevcut manuel atama korundu.');

    // =====================================
    // TEST 12 - TAMAMLANMIS GOREVI KORUMA
    // =====================================

    await signInMember();

    await taskService.completeTask(houseId: houseId, taskId: targetId);

    final completedBefore = await readTask(targetId);

    verify(completedBefore.isCompleted, 'Test görevi tamamlanamadı.');

    await signInOwner();

    await expectRejection(() async {
      await previewTask(targetId);
    });

    await expectRejection(() async {
      await confirm(approvedPreview);
    });

    final completedAfter = await readTask(targetId);

    verify(
      mapEquals(completedBefore.toMap(), completedAfter.toMap()),
      'Tamamlanan görev değiştirildi.',
    );

    pass('Tamamlanan görevin geçmiş bilgileri korundu.');

    // =====================================
    // TEST 13 - ONERIDEN SONRA GOREV DEGISIKLIGI
    // =====================================

    final editTaskId = await createTask('Düzenlenecek akıllı görev');

    final staleTaskPreview = await previewTask(editTaskId);

    await taskService.updateTask(
      houseId: houseId,
      taskId: editTaskId,
      title: 'Güncellenmiş akıllı görev',
      description: 'Öneriden sonra değiştirildi.',
      weight: 5,
      dueDate: dueDate,
    );

    await expectRejection(() async {
      await confirm(staleTaskPreview);
    });

    final editedTask = await readTask(editTaskId);

    verify(
      editedTask.title == 'Güncellenmiş akıllı görev' &&
          editedTask.weight == 5 &&
          editedTask.isUnassigned,
      'Eski öneri güncel görevi değiştirdi.',
    );

    pass('Görev değişince eski atama önerisi reddedildi.');

    // =====================================
    // TEST 14 - ONERIDEN SONRA MUSAITLIK DEGISIMI
    // =====================================

    final availabilityTaskId = await createTask('Müsaitlik değişikliği testi');

    final staleAvailabilityPreview = await previewTask(availabilityTaskId);

    final selectedUid = staleAvailabilityPreview.result.recommendedUserId;

    verify(selectedUid != null, 'Müsaitlik testi için öneri bulunamadı.');

    if (selectedUid == owner.uid) {
      await updateAvailability([]);
    } else {
      await signInMember();
      await updateAvailability([]);
    }

    await signInOwner();

    await expectRejection(() async {
      await confirm(staleAvailabilityPreview);
    });

    await verifyUnassigned(availabilityTaskId);

    final refreshedAvailabilityPreview = await previewTask(availabilityTaskId);

    verify(
      refreshedAvailabilityPreview.result.recommendedUserId != selectedUid,
      'Müsaitliği kaldırılan üye tekrar önerildi.',
    );

    await updateAvailability(allDays);

    await signInMember();

    await updateAvailability(allDays);

    await signInOwner();

    pass('Müsaitlik değişince eski öneri geçersiz oldu.');

    // =====================================
    // TEST 15 - ONERIDEN SONRA IS YUKU DEGISIMI
    // =====================================

    final workloadTaskId = await createTask('İş yükü değişikliği testi');

    final staleWorkloadPreview = await previewTask(workloadTaskId);

    final previousSelected = staleWorkloadPreview.result.recommendation!;

    final workloadChangeId = await createTask(
      'Yeni iş yükü oluşturan görev',
      weight: 5,
      assignedTo: previousSelected.member.userId,
    );

    await expectRejection(() async {
      await confirm(staleWorkloadPreview);
    });

    await verifyUnassigned(workloadTaskId);

    final refreshedWorkloadPreview = await previewTask(workloadTaskId);

    final refreshedSelected = refreshedWorkloadPreview.result.recommendation!;

    verify(
      refreshedSelected.member.userId != previousSelected.member.userId ||
          refreshedSelected.totalWeight != previousSelected.totalWeight,
      'Güncel iş yükü öneriyi etkilemedi.',
    );

    // Gecici is yuku sonraki testleri etkilemesin.
    await taskService.deleteTask(houseId: houseId, taskId: workloadChangeId);

    pass('İş yükü değişince öneri yeniden değerlendirildi.');

    // =====================================
    // TEST 16 - AYNI ONERIYI IKI KEZ ONAYLAMA
    // =====================================

    final duplicateTaskId = await createTask('Tekrar onay testi', weight: 1);

    final duplicatePreview = await previewTask(duplicateTaskId);

    await confirm(duplicatePreview);

    final firstConfirmation = await readTask(duplicateTaskId);

    await expectRejection(() async {
      await confirm(duplicatePreview);
    });

    final secondConfirmation = await readTask(duplicateTaskId);

    verify(
      mapEquals(firstConfirmation.toMap(), secondConfirmation.toMap()),
      'Tekrar onay atama bilgilerini değiştirdi.',
    );

    pass('Aynı önerinin ikinci kez onaylanması engellendi.');

    // =====================================
    // TEST 17 - YETKISIZ EV UYESI
    // =====================================

    final protectedTaskId = await createTask('Yetki kontrolü görevi');

    final protectedPreview = await previewTask(protectedTaskId);

    await signInMember();

    await expectRejection(() async {
      await previewTask(protectedTaskId);
    });

    await expectRejection(() async {
      await confirm(protectedPreview);
    });

    await verifyUnassigned(protectedTaskId);

    pass('Yetkisiz ev üyesi akıllı atama yapamadı.');

    // =====================================
    // TEST 18 - NORMAL UYENIN KENDI GOREVI
    // =====================================

    final ownTaskId = await createTask('Normal üyenin kendi görevi', weight: 2);

    final ownPreview = await previewTask(ownTaskId);

    verify(
      ownPreview.result.hasRecommendation,
      'Normal üye kendi görevi için öneri alamadı.',
    );

    await confirm(ownPreview);

    final ownTask = await readTask(ownTaskId);

    verify(
      ownTask.createdBy == member.uid &&
          ownTask.isAssigned &&
          ownTask.assignedTo == ownPreview.result.recommendedUserId,
      'Normal üyenin kendi görevine atama başarısız.',
    );

    pass('Normal üye kendi oluşturduğu göreve akıllı atama yaptı.');

    // =====================================
    // TEST 19 - FARKLI EVE AIT KULLANICI
    // =====================================

    await helpers.createTestUser(
      auth: auth,
      firestore: firestore,
      email: outsiderEmail,
      firstName: 'Akıllı Atama',
      lastName: 'Dış Kullanıcı',
      availableDays: allDays,
    );

    final outsiderHouseId = await houseService.createHouse(
      name: 'Akıllı Atama Dış Test Evi',
    );

    verify(
      outsiderHouseId != houseId,
      'Dış kullanıcı farklı bir eve ait olmalıdır.',
    );

    await expectRejection(() async {
      await previewTask(protectedTaskId);
    }, allowPermissionDenied: true);

    await expectRejection(() async {
      await confirm(protectedPreview);
    }, allowPermissionDenied: true);

    await signInOwner();

    await verifyUnassigned(protectedTaskId);

    pass('Farklı eve ait kullanıcının erişimi engellendi.');

    // =====================================
    // TEST 20 - OTURUM ACMAMIS KULLANICI
    // =====================================

    await auth.signOut();

    verify(
      auth.currentUser == null,
      'Test kullanıcısının oturumu kapatılamadı.',
    );

    await expectRejection(() async {
      await previewTask(protectedTaskId);
    });

    await expectRejection(() async {
      await confirm(protectedPreview);
    });

    await signInOwner();

    await verifyUnassigned(protectedTaskId);

    pass('Oturum açmamış kullanıcı engellendi.');

    // =====================================
    // TEST 21 - ES ZAMANLI ONAY ISLEMLERI
    // =====================================

    final concurrentTaskId = await createTask(
      'Eş zamanlı atama testi',
      weight: 3,
    );

    final concurrentPreview = await previewTask(concurrentTaskId);

    verify(
      concurrentPreview.result.hasRecommendation,
      'Eş zamanlı işlem için öneri oluşturulamadı.',
    );

    final results = await Future.wait<bool>([
      tryConcurrentConfirmation(taskService, concurrentPreview),
      tryConcurrentConfirmation(taskService, concurrentPreview),
    ]);

    final successCount = results.where((result) => result).length;

    verify(
      successCount == 1,
      'Aynı göreve iki eş zamanlı atama onaylandı '
      'veya hiçbir atama başarılı olmadı.',
    );

    final concurrentTask = await readTask(concurrentTaskId);

    verify(
      concurrentTask.assignedTo == concurrentPreview.result.recommendedUserId &&
          concurrentTask.assignedAt != null &&
          concurrentTask.isPending,
      'Eş zamanlı işlemler görev verisini bozdu.',
    );

    pass('Aynı göreve eş zamanlı çift onay engellendi.');

    // =====================================
    // TEST 22 - MANUEL ATAMA REGRESYONU
    // =====================================

    final regressionTaskId = await createTask(
      'Manuel atama regresyon testi',
      weight: 2,
    );

    await taskService.assignTask(
      houseId: houseId,
      taskId: regressionTaskId,
      userId: owner.uid,
    );

    final firstManual = await readTask(regressionTaskId);

    verify(
      firstManual.assignedTo == owner.uid,
      'Manuel görev atama artık çalışmıyor.',
    );

    await taskService.assignTask(
      houseId: houseId,
      taskId: regressionTaskId,
      userId: member.uid,
    );

    final reassigned = await readTask(regressionTaskId);

    verify(
      reassigned.assignedTo == member.uid,
      'Manuel yeniden atama artık çalışmıyor.',
    );

    await taskService.unassignTask(houseId: houseId, taskId: regressionTaskId);

    await verifyUnassigned(regressionTaskId);

    await taskService.deleteTask(houseId: houseId, taskId: regressionTaskId);

    final deletedTask = await taskService.getTask(
      houseId: houseId,
      taskId: regressionTaskId,
    );

    verify(deletedTask == null, 'Manuel işlem sonrası görev silinemedi.');

    pass('Mevcut manuel görev yönetimi işlevleri korundu.');

    // =====================================
    // NIHAI SONUC
    // =====================================

    verify(passedTests == totalTests, 'Bütün testler tamamlanmadı.');

    final finalTasks = await taskService.getTasks(houseId);

    debugPrint('========================================');
    debugPrint('$passedTests/$totalTests TEST BASARILI');
    debugPrint('AKILLI GOREV ATAMA ENTEGRASYONU BASARILI');
    debugPrint('Ev ID: $houseId');
    debugPrint('Test evindeki görev sayısı: ${finalTasks.length}');
    debugPrint('Proje: demo-fridgemate');
    debugPrint('========================================');

    await auth.signOut();

    return '$passedTests/$totalTests '
        'akıllı görev atama entegrasyon testi başarılı!';
  } catch (error, stackTrace) {
    debugPrint('========================================');
    debugPrint('AKILLI ATAMA ENTEGRASYON TESTI BASARISIZ');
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

class SmartAssignmentTestApp extends StatelessWidget {
  final Future<String> testResult;

  const SmartAssignmentTestApp({super.key, required this.testResult});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        appBar: AppBar(title: const Text('FridgeMate Akıllı Atama Testleri')),
        body: FutureBuilder<String>(
          future: testResult,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 24),
                      Text(
                        'Akıllı görev atama '
                        'entegrasyon testleri çalışıyor...',
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Ayrıntılı sonuçlar terminalde '
                        'görüntülenmektedir.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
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
                        size: 72,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Akıllı atama entegrasyon '
                        'testi başarısız.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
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
                      size: 80,
                      color: Colors.green,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      snapshot.data ?? '',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    const Text('Proje: demo-fridgemate'),
                    const SizedBox(height: 20),
                    const Text(
                      'Haftalık iş yükü hesaplaması başarılı',
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Müsaitlik kontrolü başarılı',
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Akıllı atama önerisi başarılı',
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Onaylı atama başarılı',
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Eski öneriler engellendi',
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Yetki kontrolleri başarılı',
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Aynı göreve çift onay engellendi',
                      textAlign: TextAlign.center,
                    ),
                    const Text(
                      'Manuel atama işlevleri korundu',
                      textAlign: TextAlign.center,
                    ),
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

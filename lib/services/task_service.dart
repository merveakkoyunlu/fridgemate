import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../algorithms/smart_task_assignment.dart';
import '../models/house_member_model.dart';
import '../models/task_model.dart';

// Gorev yonetimi islemlerine ozel hata sinifi.
class TaskServiceException implements Exception {
  final String message;

  const TaskServiceException(this.message);

  @override
  String toString() => message;
}

// Kullanici onayina sunulan gorev ve atama onerisi.
class SmartAssignmentPreview {
  final TaskModel task;
  final SmartAssignmentResult result;

  const SmartAssignmentPreview({required this.task, required this.result});
}

class TaskService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  // Firebase bagimliliklari testlerde degistirilebilir.
  TaskService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // ==================================================
  // 1. FIRESTORE KOLEKSIYON REFERANSLARI
  // ==================================================

  CollectionReference<Map<String, dynamic>> get _houses =>
      _firestore.collection('houses');

  CollectionReference<Map<String, dynamic>> _tasks(String houseId) {
    return _houses.doc(houseId).collection('tasks');
  }

  CollectionReference<Map<String, dynamic>> _members(String houseId) {
    return _houses.doc(houseId).collection('members');
  }

  // ==================================================
  // 2. KULLANICI VE KIMLIK DOGRULAMA
  // ==================================================

  // Giris yapmis kullanicinin UID bilgisini alir.
  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const TaskServiceException(
        'Bu işlemi yapabilmek için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  // Firestore belge kimliklerini dogrular.
  String _validateDocumentId(String value, String fieldName) {
    if (value.trim().isEmpty ||
        value != value.trim() ||
        value.contains('/') ||
        value == '.' ||
        value == '..') {
      throw TaskServiceException('Geçersiz $fieldName.');
    }

    return value;
  }

  String _validateHouseId(String houseId) {
    return _validateDocumentId(houseId, 'ev kimliği');
  }

  String _validateTaskId(String taskId) {
    return _validateDocumentId(taskId, 'görev kimliği');
  }

  String _validateUserId(String userId) {
    return _validateDocumentId(userId, 'kullanıcı kimliği');
  }

  // Islem sirasinda kullanici oturumu degismemelidir.
  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const TaskServiceException(
        'Kullanıcı oturumu değişti. Lütfen tekrar deneyin.',
      );
    }
  }

  // ==================================================
  // 3. UYELIK VE YETKI KONTROLLERI
  // ==================================================

  // Kullanicinin ilgili evdeki uyeligini dogrular.
  Future<void> _ensureMember(
    Transaction transaction,
    String houseId,
    String userId,
  ) async {
    final memberRef = _members(houseId).doc(userId);

    final snapshot = await transaction.get(memberRef);

    if (!snapshot.exists) {
      throw const TaskServiceException('Kullanıcı bu evin üyesi değil.');
    }
  }

  // Gorevi yalnizca olusturan kisi veya ev yoneticisi
  // duzenleyebilir, atayabilir ve silebilir.
  Future<void> _ensureCanManage(
    Transaction transaction,
    TaskModel task,
    String uid,
  ) async {
    // Gorevi olusturan kisi yonetim yetkisine sahiptir.
    if (task.isCreatedBy(uid)) {
      return;
    }

    final houseRef = _houses.doc(task.houseId);

    final snapshot = await transaction.get(houseRef);

    final data = snapshot.data();

    if (!snapshot.exists || data == null) {
      throw const TaskServiceException('Ev bilgisi bulunamadı.');
    }

    if (data['ownerId'] != uid) {
      throw const TaskServiceException(
        'Bu görevi yönetme yetkiniz bulunmuyor.',
      );
    }
  }

  // ==================================================
  // 4. GOREV VERISINI OKUMA VE SIRALAMA
  // ==================================================

  TaskModel _requireTask(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    String houseId,
  ) {
    if (!snapshot.exists || snapshot.data() == null) {
      throw const TaskServiceException('Görev bulunamadı.');
    }

    return TaskModel.fromDocument(snapshot, houseId: houseId);
  }

  // Tamamlanan gorevler degistirilemez veya silinemez.
  void _ensurePending(TaskModel task) {
    if (!task.isPending) {
      throw const TaskServiceException(
        'Tamamlanmış görev üzerinde bu işlem yapılamaz.',
      );
    }
  }

  // Gorevleri arayuz icin tutarli sekilde siralar.
  List<TaskModel> _sortTasks(List<TaskModel> tasks) {
    final sortedTasks = List<TaskModel>.of(tasks);

    sortedTasks.sort((first, second) {
      // Bekleyen gorevler tamamlananlardan once gelir.
      if (first.isPending != second.isPending) {
        return first.isPending ? -1 : 1;
      }

      // Son teslim tarihi daha yakin olan once gelir.
      final dueDateComparison = first.dueDate.compareTo(second.dueDate);

      if (dueDateComparison != 0) {
        return dueDateComparison;
      }

      // Tarihler esit ise agirligi yuksek olan once gelir.
      final weightComparison = second.weight.compareTo(first.weight);

      if (weightComparison != 0) {
        return weightComparison;
      }

      // Son olarak benzersiz kimlige gore siralanir.
      return first.id.compareTo(second.id);
    });

    return List<TaskModel>.unmodifiable(sortedTasks);
  }

  // Firestore sorgu sonucunu gorev listesine donusturur.
  List<TaskModel> _parseTasks(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String houseId,
  ) {
    final tasks = snapshot.docs
        .map((document) => TaskModel.fromDocument(document, houseId: houseId))
        .toList();

    return _sortTasks(tasks);
  }

  // ==================================================
  // 5. ORTAK TRANSACTION YARDIMCISI
  // ==================================================

  // Bekleyen gorevlerde yapilacak islemlerin ortak
  // uyelik, durum ve yetki kontrollerini gerceklestirir.
  Future<void> _withPendingTask({
    required String houseId,
    required String taskId,
    required bool requireManager,
    required Future<void> Function(
      Transaction transaction,
      DocumentReference<Map<String, dynamic>> taskRef,
      TaskModel task,
      String uid,
    )
    action,
  }) async {
    final uid = _requireUid();

    final validatedHouseId = _validateHouseId(houseId);
    final validatedTaskId = _validateTaskId(taskId);

    final taskRef = _tasks(validatedHouseId).doc(validatedTaskId);

    // Kontrollu dogrulama hatalari transaction
    // disinda yeniden firlatilmak uzere saklanir.
    final failure = await _firestore.runTransaction<(Object, StackTrace)?>((
      transaction,
    ) async {
      try {
        _ensureSameUser(uid);

        // Kullanici uyeligi dogrulanir.
        await _ensureMember(transaction, validatedHouseId, uid);

        // Gorevin mevcut durumu okunur.
        final snapshot = await transaction.get(taskRef);

        final task = _requireTask(snapshot, validatedHouseId);

        // Tamamlanmis gorevler korunur.
        _ensurePending(task);

        // Gerekli durumlarda yonetim yetkisi kontrol edilir.
        if (requireManager) {
          await _ensureCanManage(transaction, task, uid);
        }

        _ensureSameUser(uid);

        // Butun kontrollerden sonra islem uygulanir.
        await action(transaction, taskRef, task, uid);

        return null;
      } on TaskServiceException catch (error, stackTrace) {
        return (error, stackTrace);
      } on FormatException catch (error, stackTrace) {
        return (error, stackTrace);
      }
    });

    // Beklenen uygulama hatalari Firebase transaction
    // mekanizmasinin disinda firlatilir.
    if (failure != null) {
      Error.throwWithStackTrace(failure.$1, failure.$2);
    }
  }

  // ==================================================
  // 6. YENI GOREV OLUSTURMA
  // ==================================================

  Future<String> createTask({
    required String houseId,
    required String title,
    String description = '',
    required int weight,
    required DateTime dueDate,
    String? assignedTo,
  }) async {
    final uid = _requireUid();

    final validatedHouseId = _validateHouseId(houseId);

    final validatedAssignedTo = assignedTo == null
        ? null
        : _validateUserId(assignedTo);

    // Firestore otomatik olarak benzersiz kimlik uretir.
    final taskRef = _tasks(validatedHouseId).doc();

    // Once temel gorev bilgileri model ile dogrulanir.
    //
    // Atama tarihi sunucudan gelecegi icin model ilk
    // asamada atanmamis olarak olusturulur.
    final task = TaskModel(
      id: taskRef.id,
      houseId: validatedHouseId,
      title: title,
      description: description,
      weight: weight,
      dueDate: dueDate,
      createdBy: uid,
    );

    return _firestore.runTransaction<String>((transaction) async {
      _ensureSameUser(uid);

      // Gorevi olusturan kisi evin uyesi olmalidir.
      await _ensureMember(transaction, validatedHouseId, uid);

      // Gorev olusturulurken bir uye atanabilir.
      if (validatedAssignedTo != null && validatedAssignedTo != uid) {
        await _ensureMember(transaction, validatedHouseId, validatedAssignedTo);
      }

      _ensureSameUser(uid);

      // Tarihler telefon saati yerine sunucudan alinir.
      transaction.set(taskRef, {
        ...task.toMap(),

        'assignedTo': validatedAssignedTo,

        'assignedAt': validatedAssignedTo == null
            ? null
            : FieldValue.serverTimestamp(),

        'createdAt': FieldValue.serverTimestamp(),

        'updatedAt': FieldValue.serverTimestamp(),
      });

      return taskRef.id;
    });
  }

  // ==================================================
  // 7. TEK GOREV GETIRME
  // ==================================================

  Future<TaskModel?> getTask({
    required String houseId,
    required String taskId,
  }) async {
    final uid = _requireUid();

    final validatedHouseId = _validateHouseId(houseId);
    final validatedTaskId = _validateTaskId(taskId);

    final snapshot = await _tasks(validatedHouseId)
        .doc(validatedTaskId)
        .get(const GetOptions(source: Source.server));

    _ensureSameUser(uid);

    // Sunucu tarafinda henuz onaylanmamis yazimlar
    // tarih alanlarinda gecici null degerler uretebilir.
    if (snapshot.metadata.hasPendingWrites) {
      throw const TaskServiceException('Görev henüz sunucu ile eşitlenmedi.');
    }

    if (!snapshot.exists) {
      return null;
    }

    return TaskModel.fromDocument(snapshot, houseId: validatedHouseId);
  }

  // ==================================================
  // 8. EVIN TUM GOREVLERINI GETIRME
  // ==================================================

  Future<List<TaskModel>> getTasks(String houseId) async {
    final uid = _requireUid();

    final validatedHouseId = _validateHouseId(houseId);

    final snapshot = await _tasks(validatedHouseId)
        .get(const GetOptions(source: Source.server));

    _ensureSameUser(uid);

    if (snapshot.metadata.hasPendingWrites) {
      throw const TaskServiceException(
        'Görevler henüz sunucu ile eşitlenmedi.',
      );
    }

    return _parseTasks(snapshot, validatedHouseId);
  }

  // ==================================================
  // 9. GOREVLERI ANLIK OLARAK IZLEME
  // ==================================================

  Stream<List<TaskModel>> watchTasks(String houseId) {
    final uid = _requireUid();

    final validatedHouseId = _validateHouseId(houseId);

    return _tasks(validatedHouseId)
        .snapshots(includeMetadataChanges: true)
        // Yalnizca sunucu tarafindan onaylanan veriler
        // modele donusturulur.
        .where(
          (snapshot) =>
              !snapshot.metadata.hasPendingWrites &&
              !snapshot.metadata.isFromCache,
        )
        .map((snapshot) {
          _ensureSameUser(uid);

          return _parseTasks(snapshot, validatedHouseId);
        });
  }

  // ==================================================
  // 10. GOREV BILGILERINI GUNCELLEME
  // ==================================================

  Future<void> updateTask({
    required String houseId,
    required String taskId,
    required String title,
    required String description,
    required int weight,
    required DateTime dueDate,
  }) async {
    await _withPendingTask(
      houseId: houseId,
      taskId: taskId,
      requireManager: true,
      action: (transaction, taskRef, task, uid) async {
        // Yeni bilgiler model kurallariyla dogrulanir.
        final updatedTask = task.copyWith(
          title: title,
          description: description,
          weight: weight,
          dueDate: dueDate,
        );

        // Hicbir bilgi degismediyse yazim yapilmaz.
        if (updatedTask.title == task.title &&
            updatedTask.description == task.description &&
            updatedTask.weight == task.weight &&
            updatedTask.dueDate.isAtSameMomentAs(task.dueDate)) {
          return;
        }

        _ensureSameUser(uid);

        // Yalnizca duzenlenebilir alanlar guncellenir.
        // Atama ve olusturma bilgileri korunur.
        transaction.update(taskRef, {
          'title': updatedTask.title,
          'description': updatedTask.description,
          'weight': updatedTask.weight,

          'dueDate': Timestamp.fromDate(updatedTask.dueDate),

          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
    );
  }

  // ==================================================
  // 11. MANUEL GOREV ATAMA VE YENIDEN ATAMA
  // ==================================================

  Future<void> assignTask({
    required String houseId,
    required String taskId,
    required String userId,
  }) async {
    final validatedUserId = _validateUserId(userId);

    await _withPendingTask(
      houseId: houseId,
      taskId: taskId,
      requireManager: true,
      action: (transaction, taskRef, task, uid) async {
        // Gorev yalnizca ayni evin uyesine atanabilir.
        if (validatedUserId != uid) {
          await _ensureMember(transaction, task.houseId, validatedUserId);
        }

        // Ayni kisi yeniden secildiyse mevcut
        // atama tarihi korunur.
        if (task.isAssignedTo(validatedUserId)) {
          return;
        }

        _ensureSameUser(uid);

        transaction.update(taskRef, {
          'assignedTo': validatedUserId,

          'assignedAt': FieldValue.serverTimestamp(),

          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
    );
  }

  // ==================================================
  // 12. GOREV ATAMASINI KALDIRMA
  // ==================================================

  Future<void> unassignTask({
    required String houseId,
    required String taskId,
  }) async {
    await _withPendingTask(
      houseId: houseId,
      taskId: taskId,
      requireManager: true,
      action: (transaction, taskRef, task, uid) async {
        // Gorev zaten atanmamissa islem yapilmaz.
        if (task.isUnassigned) {
          return;
        }

        _ensureSameUser(uid);

        // Atama tarihi ve kullanici birlikte temizlenir.
        transaction.update(taskRef, {
          'assignedTo': null,
          'assignedAt': null,

          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
    );
  }

  // ==================================================
  // 13. GOREVI TAMAMLAMA
  // ==================================================

  Future<void> completeTask({
    required String houseId,
    required String taskId,
  }) async {
    await _withPendingTask(
      houseId: houseId,
      taskId: taskId,

      // Gorevi tamamlamak icin yonetici olmak gerekmez.
      requireManager: false,

      action: (transaction, taskRef, task, uid) async {
        if (task.isUnassigned) {
          throw const TaskServiceException('Atanmamış görev tamamlanamaz.');
        }

        // Gorevi yalnizca atanan kullanici tamamlayabilir.
        if (!task.isAssignedTo(uid)) {
          throw const TaskServiceException(
            'Yalnızca size atanan görevleri tamamlayabilirsiniz.',
          );
        }

        _ensureSameUser(uid);

        transaction.update(taskRef, {
          'status': TaskStatus.completed.name,

          'completedBy': uid,

          'completedAt': FieldValue.serverTimestamp(),

          'updatedAt': FieldValue.serverTimestamp(),
        });
      },
    );
  }

  // ==================================================
  // 14. GOREV SILME
  // ==================================================

  Future<void> deleteTask({
    required String houseId,
    required String taskId,
  }) async {
    await _withPendingTask(
      houseId: houseId,
      taskId: taskId,
      requireManager: true,
      action: (transaction, taskRef, task, uid) async {
        _ensureSameUser(uid);

        // Yalnizca bekleyen gorevler silinebilir.
        // Tamamlanan gorevler gecmis hesaplamalar
        // icin korunur.
        transaction.delete(taskRef);
      },
    );
  }

  // ==================================================
  // 15. AKILLI GOREV ATAMA
  // ==================================================

  Future<QuerySnapshot<Map<String, dynamic>>> _readSmartCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    final snapshot = await collection.get(
      const GetOptions(source: Source.server),
    );

    if (snapshot.metadata.hasPendingWrites || snapshot.metadata.isFromCache) {
      throw const TaskServiceException(
        'Veriler henüz sunucu ile eşitlenmedi. Lütfen tekrar deneyin.',
      );
    }

    return snapshot;
  }

  // Sunucu ve cihaz saati arasindaki kucuk farklari giderir.
  DateTime _smartReferenceTime(Iterable<TaskModel> tasks) {
    final deviceTime = DateTime.now();

    var referenceTime = deviceTime;

    const maxClockDifference = Duration(seconds: 30);

    for (final task in tasks) {
      final serverDates = <DateTime?>[
        task.createdAt,
        task.updatedAt,
        task.assignedAt,
        task.completedAt,
      ];

      for (final serverDate in serverDates) {
        if (serverDate == null) {
          continue;
        }

        if (serverDate.isAfter(deviceTime.add(maxClockDifference))) {
          throw const TaskServiceException(
            'Cihaz saati ile sunucu saati uyumsuz. '
            'Lütfen tarih ve saat ayarlarını kontrol edin.',
          );
        }

        if (serverDate.isAfter(referenceTime)) {
          referenceTime = serverDate;
        }
      }
    }

    return referenceTime;
  }

  bool _sameInstant(DateTime? first, DateTime? second) {
    if (first == null || second == null) {
      return first == null && second == null;
    }

    return first.isAtSameMomentAs(second);
  }

  bool _sameSmartTask(TaskModel first, TaskModel second) {
    return first.id == second.id &&
        first.houseId == second.houseId &&
        first.title == second.title &&
        first.description == second.description &&
        first.weight == second.weight &&
        first.dueDate.isAtSameMomentAs(second.dueDate) &&
        first.createdBy == second.createdBy &&
        first.status == second.status &&
        first.assignedTo == second.assignedTo &&
        _sameInstant(first.assignedAt, second.assignedAt) &&
        _sameInstant(first.createdAt, second.createdAt) &&
        _sameInstant(first.updatedAt, second.updatedAt);
  }

  bool _sameAvailableDays(List<int> first, List<int> second) {
    return first.length == second.length && first.toSet().containsAll(second);
  }

  // Kullaniciya gosterilen onerinin degismedigini kontrol eder.
  bool _sameRecommendation(
    AssignmentCandidate first,
    AssignmentCandidate second,
  ) {
    return first.member.userId == second.member.userId &&
        first.member.displayName == second.member.displayName &&
        first.workload.pendingWeight == second.workload.pendingWeight &&
        first.workload.completedWeight == second.workload.completedWeight &&
        _sameInstant(first.lastAssignedAt, second.lastAssignedAt) &&
        first.firstAvailableDate.isAtSameMomentAs(second.firstAvailableDate);
  }

  // Akilli atama hesaplamasinda kullanilacak verileri
  // transaction disinda, sunucudan okur.
  Future<SmartAssignmentPreview> _readSmartAssignment({
    required TaskModel task,
    required String uid,
  }) async {
    _ensureSameUser(uid);

    final initialTime = DateTime.now();

    if (task.isCompleted ||
        task.isAssigned ||
        !task.dueDate.isAfter(initialTime)) {
      return SmartAssignmentPreview(
        task: task,
        result: SmartTaskAssignment.recommend(
          task: task,
          members: const <HouseMemberModel>[],
          tasks: const <TaskModel>[],
          referenceTime: initialTime,
        ),
      );
    }

    final memberSnapshot = await _readSmartCollection(_members(task.houseId));

    final taskSnapshot = await _readSmartCollection(_tasks(task.houseId));

    _ensureSameUser(uid);

    final members = memberSnapshot.docs
        .map(
          (document) =>
              HouseMemberModel.fromDocument(document, houseId: task.houseId),
        )
        .toList();

    final tasks = _parseTasks(taskSnapshot, task.houseId);

    if (!members.any((member) => member.userId == uid)) {
      throw const TaskServiceException('Kullanıcı bu evin üyesi değil.');
    }

    TaskModel? currentTask;

    for (final item in tasks) {
      if (item.id == task.id) {
        currentTask = item;
        break;
      }
    }

    if (currentTask == null || !_sameSmartTask(task, currentTask)) {
      throw const TaskServiceException(
        'Görev değişti. Lütfen yeni bir atama önerisi alın.',
      );
    }

    _ensureSameUser(uid);

    return SmartAssignmentPreview(
      task: currentTask,
      result: SmartTaskAssignment.recommend(
        task: currentTask,
        members: members,
        tasks: tasks,
        referenceTime: _smartReferenceTime(tasks),
      ),
    );
  }

  // Yalnizca atama onerisi olusturur.
  // Firestore'a herhangi bir yazim yapmaz.
  Future<SmartAssignmentPreview> previewSmartAssignment({
    required String houseId,
    required String taskId,
  }) async {
    final uid = _requireUid();

    TaskModel? verifiedTask;

    // Transaction yalnizca hedef gorevi, uyeligi
    // ve kullanicinin yonetim yetkisini dogrular.
    await _withPendingTask(
      houseId: houseId,
      taskId: taskId,
      requireManager: true,
      action: (transaction, taskRef, task, uid) async {
        verifiedTask = task;
      },
    );

    _ensureSameUser(uid);

    // Tum ev uyeleri ve gorevler transaction disinda okunur.
    return _readSmartAssignment(task: verifiedTask!, uid: uid);
  }

  // Kullanici onayindan sonra oneri tekrar hesaplanir.
  // Yalnizca kritik atama islemi transaction icinde yapilir.
  Future<void> confirmSmartAssignment({
    required SmartAssignmentPreview preview,
  }) async {
    final uid = _requireUid();

    final expected = preview.result.recommendation;

    if (expected == null) {
      throw const TaskServiceException(
        'Onaylanabilecek bir atama önerisi yok.',
      );
    }

    // Onaydan once en guncel sunucu verileriyle
    // algoritma yeniden calistirilir.
    final refreshed = await previewSmartAssignment(
      houseId: preview.task.houseId,
      taskId: preview.task.id,
    );

    _ensureSameUser(uid);

    if (!_sameSmartTask(preview.task, refreshed.task) ||
        refreshed.task.isAssigned) {
      throw const TaskServiceException(
        'Görev değişti. Lütfen yeni bir atama önerisi alın.',
      );
    }

    final selected = refreshed.result.recommendation;

    if (selected == null) {
      throw TaskServiceException(refreshed.result.message);
    }

    if (!_sameRecommendation(expected, selected)) {
      throw const TaskServiceException(
        'Atama önerisi güncellendi. Lütfen yeni öneriyi inceleyin.',
      );
    }

    try {
      await _withPendingTask(
        houseId: preview.task.houseId,
        taskId: preview.task.id,
        requireManager: true,
        action: (transaction, taskRef, task, transactionUid) async {
          _ensureSameUser(uid);

          // Baska bir islem gorevi atadiysa
          // mevcut atamanin uzerine yazilmaz.
          if (task.isAssigned || !_sameSmartTask(refreshed.task, task)) {
            throw const TaskServiceException(
              'Görev değişti. Lütfen yeni bir atama önerisi alın.',
            );
          }

          final referenceTime = DateTime.now();

          if (!task.dueDate.isAfter(referenceTime)) {
            throw const TaskServiceException('Görevin son tarihi geçmiş.');
          }

          // Yalnizca secilen uyenin guncel belgesi okunur.
          final memberRef = _members(task.houseId).doc(selected.member.userId);

          final memberSnapshot = await transaction.get(memberRef);

          if (!memberSnapshot.exists || memberSnapshot.data() == null) {
            throw const TaskServiceException(
              'Önerilen kullanıcı artık evin üyesi değil.',
            );
          }

          final currentMember = HouseMemberModel.fromDocument(
            memberSnapshot,
            houseId: task.houseId,
          );

          if (currentMember.displayName != selected.member.displayName ||
              !_sameAvailableDays(
                currentMember.availableDays,
                selected.member.availableDays,
              ) ||
              !_sameInstant(
                currentMember.lastAssignedAt,
                selected.member.lastAssignedAt,
              )) {
            throw const TaskServiceException(
              'Üye bilgileri değişti. Lütfen yeni öneri alın.',
            );
          }

          final finalReferenceTime = DateTime.now();

          if (!task.dueDate.isAfter(finalReferenceTime)) {
            throw const TaskServiceException('Görevin son tarihi geçmiş.');
          }

          final availableDate = SmartTaskAssignment.firstAvailableDate(
            member: currentMember,
            referenceTime: finalReferenceTime,
            dueDate: task.dueDate,
          );

          if (availableDate == null ||
              !availableDate.isAtSameMomentAs(selected.firstAvailableDate)) {
            throw const TaskServiceException(
              'Müsaitlik bilgisi değişti. Lütfen yeni öneri alın.',
            );
          }

          _ensureSameUser(uid);
          _ensureSameUser(transactionUid);

          // Butun kontrollerden sonra atomik atama.
          transaction.update(taskRef, {
            'assignedTo': currentMember.userId,
            'assignedAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        },
      );
    } on FirebaseException catch (error) {
      // Es zamanli atama sirasinda yetki hatasi alinirsa
      // gercek gorev durumu sunucudan tekrar kontrol edilir.
      //
      // Hata ancak gorevin gercekten baska bir islemle
      // atanmis oldugu dogrulanirsa cakisma olarak ele alinir.
      if (error.code == 'permission-denied') {
        _ensureSameUser(uid);

        TaskModel? latestTask;

        try {
          latestTask = await getTask(
            houseId: preview.task.houseId,
            taskId: preview.task.id,
          );
        } on FirebaseException {
          throw error;
        }

        if (latestTask != null &&
            latestTask.isAssigned &&
            !_sameSmartTask(preview.task, latestTask)) {
          throw const TaskServiceException(
            'Görev başka bir işlem tarafından atanmış.',
          );
        }
      }

      rethrow;
    }
  }
}

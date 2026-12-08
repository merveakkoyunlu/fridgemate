import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/task_model.dart';

// Gorev yonetimi islemlerine ozel hata sinifi.
class TaskServiceException implements Exception {
  final String message;

  const TaskServiceException(this.message);

  @override
  String toString() => message;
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
}

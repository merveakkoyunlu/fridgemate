import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fridgemate/models/task_model.dart';

// Testlerde kullanilacak sabit tarihler.
final createdDate = DateTime.utc(2026, 12, 8, 9);
final assignedDate = DateTime.utc(2026, 12, 8, 10);
final completedDate = DateTime.utc(2026, 12, 9, 12);
final dueDate = DateTime.utc(2026, 12, 10, 18);
final updatedDate = DateTime.utc(2026, 12, 9, 13);

// Varsayilan test gorevi olusturur.
TaskModel createTask({
  String id = 'task-001',
  String houseId = 'house-001',
  String title = 'Bulaşıkları yıka',
  String description = 'Mutfaktaki bulaşıkları temizle.',
  int weight = 3,
  DateTime? deadline,
  String? assignedTo,
  DateTime? assignedAt,
  String createdBy = 'user-001',
  TaskStatus status = TaskStatus.pending,
  DateTime? createdAt,
  DateTime? updatedAt,
  DateTime? completedAt,
  String? completedBy,
}) {
  return TaskModel(
    id: id,
    houseId: houseId,
    title: title,
    description: description,
    weight: weight,
    dueDate: deadline ?? dueDate,
    assignedTo: assignedTo,
    assignedAt: assignedAt,
    createdBy: createdBy,
    status: status,
    createdAt: createdAt,
    updatedAt: updatedAt,
    completedAt: completedAt,
    completedBy: completedBy,
  );
}

// Firestore test verisi olusturur.
Map<String, dynamic> createTaskMap() {
  return {
    'title': 'Bulaşıkları yıka',
    'description': 'Mutfaktaki bulaşıkları temizle.',
    'weight': 3,
    'dueDate': Timestamp.fromDate(dueDate),
    'assignedTo': 'user-002',
    'assignedAt': Timestamp.fromDate(assignedDate),
    'createdBy': 'user-001',
    'status': 'pending',
    'createdAt': Timestamp.fromDate(createdDate),
    'updatedAt': Timestamp.fromDate(updatedDate),
    'completedAt': null,
    'completedBy': null,
  };
}

void main() {
  // =========================================
  // 1. TEMEL MODEL TESTLERI
  // =========================================

  group('TaskModel - Temel model', () {
    test('Geçerli görev oluşturulur', () {
      final task = createTask();

      expect(task.id, 'task-001');
      expect(task.houseId, 'house-001');
      expect(task.title, 'Bulaşıkları yıka');
      expect(task.description, 'Mutfaktaki bulaşıkları temizle.');
      expect(task.weight, 3);
      expect(task.dueDate, dueDate);
      expect(task.createdBy, 'user-001');
      expect(task.status, TaskStatus.pending);
    });

    test('Varsayılan görev atanmamış ve bekliyor durumundadır', () {
      final task = createTask();

      expect(task.isPending, isTrue);
      expect(task.isCompleted, isFalse);
      expect(task.isAssigned, isFalse);
      expect(task.isUnassigned, isTrue);
      expect(task.assignedTo, isNull);
      expect(task.assignedAt, isNull);
      expect(task.completedAt, isNull);
      expect(task.completedBy, isNull);
    });

    test('Metin alanlarının başındaki ve sonundaki boşluklar silinir', () {
      final task = createTask(
        id: '  task-001  ',
        houseId: '  house-001  ',
        title: '  Evi temizle  ',
        description: '  Salon ve mutfak  ',
        createdBy: '  user-001  ',
        assignedTo: '  user-002  ',
        assignedAt: assignedDate,
      );

      expect(task.id, 'task-001');
      expect(task.houseId, 'house-001');
      expect(task.title, 'Evi temizle');
      expect(task.description, 'Salon ve mutfak');
      expect(task.createdBy, 'user-001');
      expect(task.assignedTo, 'user-002');
    });

    test('Boş açıklamaya izin verilir', () {
      final task = createTask(description: '');

      expect(task.description, isEmpty);
    });

    test('Tarih alanları doğru saklanır', () {
      final task = createTask(createdAt: createdDate, updatedAt: updatedDate);

      expect(task.createdAt, createdDate);
      expect(task.updatedAt, updatedDate);
    });
  });

  // =========================================
  // 2. ZORUNLU ALAN TESTLERI
  // =========================================

  group('TaskModel - Zorunlu alan doğrulaması', () {
    test('Boş görev kimliği reddedilir', () {
      expect(() => createTask(id: ''), throwsFormatException);
    });

    test('Boş ev kimliği reddedilir', () {
      expect(() => createTask(houseId: ''), throwsFormatException);
    });

    test('Boş görev başlığı reddedilir', () {
      expect(() => createTask(title: ''), throwsFormatException);
    });

    test('Yalnızca boşluktan oluşan başlık reddedilir', () {
      expect(() => createTask(title: '   '), throwsFormatException);
    });

    test('Boş oluşturan kullanıcı kimliği reddedilir', () {
      expect(() => createTask(createdBy: ''), throwsFormatException);
    });

    test('100 karakterlik görev başlığı kabul edilir', () {
      final title = List.filled(100, 'a').join();
      final task = createTask(title: title);

      expect(task.title.length, 100);
    });

    test('100 karakterden uzun görev başlığı reddedilir', () {
      final title = List.filled(101, 'a').join();

      expect(() => createTask(title: title), throwsFormatException);
    });

    test('500 karakterlik açıklama kabul edilir', () {
      final description = List.filled(500, 'a').join();
      final task = createTask(description: description);

      expect(task.description.length, 500);
    });

    test('500 karakterden uzun açıklama reddedilir', () {
      final description = List.filled(501, 'a').join();

      expect(() => createTask(description: description), throwsFormatException);
    });
  });

  // =========================================
  // 3. GOREV AGIRLIGI TESTLERI
  // =========================================

  group('TaskModel - Görev ağırlığı', () {
    test('1 ile 5 arasındaki bütün ağırlıklar kabul edilir', () {
      for (var weight = 1; weight <= 5; weight++) {
        final task = createTask(weight: weight);

        expect(task.weight, weight);
      }
    });

    test('Sıfır ağırlık reddedilir', () {
      expect(() => createTask(weight: 0), throwsFormatException);
    });

    test('Negatif ağırlık reddedilir', () {
      expect(() => createTask(weight: -1), throwsFormatException);
    });

    test('5 değerinden büyük ağırlık reddedilir', () {
      expect(() => createTask(weight: 6), throwsFormatException);
    });

    test('Ağırlık açıklamaları doğru döndürülür', () {
      const labels = {
        1: 'Çok kolay',
        2: 'Kolay',
        3: 'Orta',
        4: 'Zor',
        5: 'Çok zor',
      };

      for (final entry in labels.entries) {
        final task = createTask(weight: entry.key);

        expect(task.weightLabel, entry.value);
      }
    });
  });

  // =========================================
  // 4. GOREV ATAMA TESTLERI
  // =========================================

  group('TaskModel - Görev atama', () {
    test('Atanmış görev doğru oluşturulur', () {
      final task = createTask(assignedTo: 'user-002', assignedAt: assignedDate);

      expect(task.isAssigned, isTrue);
      expect(task.isUnassigned, isFalse);
      expect(task.assignedTo, 'user-002');
      expect(task.assignedAt, assignedDate);
      expect(task.isPending, isTrue);
    });

    test('Atanan kullanıcı doğru kontrol edilir', () {
      final task = createTask(assignedTo: 'user-002', assignedAt: assignedDate);

      expect(task.isAssignedTo('user-002'), isTrue);
      expect(task.isAssignedTo('user-001'), isFalse);
    });

    test('Görevi oluşturan kullanıcı doğru kontrol edilir', () {
      final task = createTask();

      expect(task.isCreatedBy('user-001'), isTrue);
      expect(task.isCreatedBy('user-002'), isFalse);
    });

    test('Atanmamış görev hiçbir kullanıcıya ait değildir', () {
      final task = createTask();

      expect(task.isAssignedTo('user-001'), isFalse);
    });

    test('Atama tarihi olmadan kullanıcı atanamaz', () {
      expect(() => createTask(assignedTo: 'user-002'), throwsFormatException);
    });

    test('Atanan kullanıcı olmadan atama tarihi bulunamaz', () {
      expect(() => createTask(assignedAt: assignedDate), throwsFormatException);
    });

    test('Boş atanan kullanıcı kimliği reddedilir', () {
      expect(
        () => createTask(assignedTo: '   ', assignedAt: assignedDate),
        throwsFormatException,
      );
    });
  });

  // =========================================
  // 5. GOREV TAMAMLAMA TESTLERI
  // =========================================

  group('TaskModel - Görev tamamlama', () {
    test('Geçerli tamamlanmış görev oluşturulur', () {
      final task = createTask(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
        status: TaskStatus.completed,
        completedAt: completedDate,
        completedBy: 'user-002',
      );

      expect(task.isCompleted, isTrue);
      expect(task.isPending, isFalse);
      expect(task.completedAt, completedDate);
      expect(task.completedBy, 'user-002');
      expect(task.statusLabel, 'Tamamlandı');
    });

    test('Bekleyen görev durum açıklaması doğrudur', () {
      final task = createTask();

      expect(task.statusLabel, 'Bekliyor');
    });

    test('Atanmamış görev tamamlanamaz', () {
      expect(
        () => createTask(
          status: TaskStatus.completed,
          completedAt: completedDate,
          completedBy: 'user-002',
        ),
        throwsFormatException,
      );
    });

    test('Tamamlanma tarihi bulunması zorunludur', () {
      expect(
        () => createTask(
          assignedTo: 'user-002',
          assignedAt: assignedDate,
          status: TaskStatus.completed,
          completedBy: 'user-002',
        ),
        throwsFormatException,
      );
    });

    test('Tamamlayan kullanıcı bulunması zorunludur', () {
      expect(
        () => createTask(
          assignedTo: 'user-002',
          assignedAt: assignedDate,
          status: TaskStatus.completed,
          completedAt: completedDate,
        ),
        throwsFormatException,
      );
    });

    test('Görevi başka bir kullanıcı tamamlayamaz', () {
      expect(
        () => createTask(
          assignedTo: 'user-002',
          assignedAt: assignedDate,
          status: TaskStatus.completed,
          completedAt: completedDate,
          completedBy: 'user-003',
        ),
        throwsFormatException,
      );
    });

    test('Tamamlanma tarihi atama tarihinden önce olamaz', () {
      expect(
        () => createTask(
          assignedTo: 'user-002',
          assignedAt: assignedDate,
          status: TaskStatus.completed,
          completedAt: assignedDate.subtract(const Duration(minutes: 1)),
          completedBy: 'user-002',
        ),
        throwsFormatException,
      );
    });

    test('Bekleyen görevde tamamlanma tarihi bulunamaz', () {
      expect(
        () => createTask(completedAt: completedDate),
        throwsFormatException,
      );
    });

    test('Bekleyen görevde tamamlayan kullanıcı bulunamaz', () {
      expect(() => createTask(completedBy: 'user-002'), throwsFormatException);
    });
  });

  // =========================================
  // 6. GECIKEN GOREV TESTLERI
  // =========================================

  group('TaskModel - Gecikme kontrolü', () {
    test('Son teslim tarihi geçmemiş görev gecikmiş değildir', () {
      final task = createTask();

      expect(
        task.isOverdueAt(dueDate.subtract(const Duration(hours: 1))),
        isFalse,
      );
    });

    test('Son teslim tarihiyle aynı anda görev gecikmiş değildir', () {
      final task = createTask();

      expect(task.isOverdueAt(dueDate), isFalse);
    });

    test('Son teslim tarihi geçmiş bekleyen görev gecikmiştir', () {
      final task = createTask();

      expect(task.isOverdueAt(dueDate.add(const Duration(seconds: 1))), isTrue);
    });

    test('Tamamlanmış görev gecikmiş olarak gösterilmez', () {
      final task = createTask(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
        status: TaskStatus.completed,
        completedAt: completedDate,
        completedBy: 'user-002',
      );

      expect(task.isOverdueAt(dueDate.add(const Duration(days: 1))), isFalse);
    });
  });

  // =========================================
  // 7. FIRESTORE VERISINI OKUMA TESTLERI
  // =========================================

  group('TaskModel - fromMap ve fromDocumentData', () {
    test('Geçerli Firestore verisinden görev oluşturulur', () {
      final task = TaskModel.fromMap(
        createTaskMap(),
        id: 'task-001',
        houseId: 'house-001',
      );

      expect(task.id, 'task-001');
      expect(task.houseId, 'house-001');
      expect(task.title, 'Bulaşıkları yıka');
      expect(task.weight, 3);
      expect(task.assignedTo, 'user-002');
      expect(task.createdBy, 'user-001');
      expect(task.status, TaskStatus.pending);

      expect(task.dueDate.isAtSameMomentAs(dueDate), isTrue);

      expect(task.assignedAt?.isAtSameMomentAs(assignedDate), isTrue);

      expect(task.createdAt?.isAtSameMomentAs(createdDate), isTrue);

      expect(task.updatedAt?.isAtSameMomentAs(updatedDate), isTrue);
    });

    test('DateTime biçimindeki tarih bilgileri okunabilir', () {
      final map = createTaskMap();

      map['dueDate'] = dueDate;
      map['assignedAt'] = assignedDate;
      map['createdAt'] = createdDate;
      map['updatedAt'] = updatedDate;

      final task = TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001');

      expect(task.dueDate, dueDate);
      expect(task.assignedAt, assignedDate);
      expect(task.createdAt, createdDate);
      expect(task.updatedAt, updatedDate);
    });

    test('Eksik açıklama boş metne dönüştürülür', () {
      final map = createTaskMap();

      map.remove('description');

      final task = TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001');

      expect(task.description, isEmpty);
    });

    test('Geçersiz açıklama veri tipi reddedilir', () {
      final map = createTaskMap();

      map['description'] = 123;

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Eksik görev başlığı reddedilir', () {
      final map = createTaskMap();

      map.remove('title');

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Geçersiz ağırlık veri tipi reddedilir', () {
      final map = createTaskMap();

      map['weight'] = '3';

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Ondalıklı görev ağırlığı reddedilir', () {
      final map = createTaskMap();

      map['weight'] = 3.5;

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Geçersiz görev durumu reddedilir', () {
      final map = createTaskMap();

      map['status'] = 'unknown';

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Eksik görev durumu reddedilir', () {
      final map = createTaskMap();

      map.remove('status');

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Eksik son teslim tarihi reddedilir', () {
      final map = createTaskMap();

      map.remove('dueDate');

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Geçersiz tarih veri tipi reddedilir', () {
      final map = createTaskMap();

      map['dueDate'] = '2026-12-10';

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Eksik atama tarihi reddedilir', () {
      final map = createTaskMap();

      map.remove('assignedAt');

      expect(
        () => TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001'),
        throwsFormatException,
      );
    });

    test('Tamamlanmış görev Firestore verisinden okunur', () {
      final map = createTaskMap();

      map['status'] = 'completed';
      map['completedAt'] = Timestamp.fromDate(completedDate);
      map['completedBy'] = 'user-002';

      final task = TaskModel.fromMap(map, id: 'task-001', houseId: 'house-001');

      expect(task.isCompleted, isTrue);
      expect(task.completedBy, 'user-002');

      expect(task.completedAt?.isAtSameMomentAs(completedDate), isTrue);
    });

    test('Belge verisinden görev modeli oluşturulur', () {
      final task = TaskModel.fromDocumentData(
        documentId: 'task-001',
        houseId: 'house-001',
        data: createTaskMap(),
      );

      expect(task.id, 'task-001');
      expect(task.houseId, 'house-001');
      expect(task.weight, 3);
    });

    test('Bulunamayan görev belgesi reddedilir', () {
      expect(
        () => TaskModel.fromDocumentData(
          documentId: 'task-001',
          houseId: 'house-001',
          data: null,
        ),
        throwsFormatException,
      );
    });
  });

  // =========================================
  // 8. FIRESTORE VERISINE DONUSTURME TESTLERI
  // =========================================

  group('TaskModel - toMap', () {
    test('Görev Firestore veri yapısına dönüştürülür', () {
      final task = createTask(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
        createdAt: createdDate,
        updatedAt: updatedDate,
      );

      final map = task.toMap();

      expect(map['title'], task.title);
      expect(map['description'], task.description);
      expect(map['weight'], 3);
      expect(map['dueDate'], Timestamp.fromDate(dueDate));
      expect(map['assignedTo'], 'user-002');
      expect(map['assignedAt'], Timestamp.fromDate(assignedDate));
      expect(map['createdBy'], 'user-001');
      expect(map['status'], 'pending');
      expect(map['createdAt'], Timestamp.fromDate(createdDate));
      expect(map['updatedAt'], Timestamp.fromDate(updatedDate));
      expect(map['completedAt'], isNull);
      expect(map['completedBy'], isNull);
      expect(map.length, 12);
    });

    test('Belge ve ev kimliği Firestore alanlarına eklenmez', () {
      final map = createTask().toMap();

      expect(map.containsKey('id'), isFalse);
      expect(map.containsKey('houseId'), isFalse);
    });

    test('Atanmamış görevin atama alanları null olarak saklanır', () {
      final map = createTask().toMap();

      expect(map.containsKey('assignedTo'), isTrue);
      expect(map.containsKey('assignedAt'), isTrue);
      expect(map['assignedTo'], isNull);
      expect(map['assignedAt'], isNull);
    });

    test('Tamamlanmış görevin bilgileri doğru dönüştürülür', () {
      final task = createTask(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
        status: TaskStatus.completed,
        completedAt: completedDate,
        completedBy: 'user-002',
      );

      final map = task.toMap();

      expect(map['status'], 'completed');
      expect(map['completedBy'], 'user-002');
      expect(map['completedAt'], Timestamp.fromDate(completedDate));
    });

    test('Model Firestore verisine dönüştürülüp tekrar okunabilir', () {
      final original = createTask(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
        createdAt: createdDate,
        updatedAt: updatedDate,
        status: TaskStatus.completed,
        completedAt: completedDate,
        completedBy: 'user-002',
      );

      final restored = TaskModel.fromMap(
        original.toMap(),
        id: original.id,
        houseId: original.houseId,
      );

      expect(restored.id, original.id);
      expect(restored.houseId, original.houseId);
      expect(restored.toMap(), equals(original.toMap()));
    });
  });

  // =========================================
  // 9. COPYWITH TESTLERI
  // =========================================

  group('TaskModel - copyWith', () {
    test('Görev bilgileri güncellenebilir', () {
      final original = createTask();

      final updated = original.copyWith(
        title: 'Evi süpür',
        description: 'Bütün odaları süpür.',
        weight: 5,
        dueDate: dueDate.add(const Duration(days: 1)),
      );

      expect(updated.title, 'Evi süpür');
      expect(updated.description, 'Bütün odaları süpür.');
      expect(updated.weight, 5);
      expect(updated.dueDate, dueDate.add(const Duration(days: 1)));
    });

    test('Orijinal görev nesnesi değiştirilmez', () {
      final original = createTask();

      final updated = original.copyWith(title: 'Çöpleri çıkar', weight: 1);

      expect(original.title, 'Bulaşıkları yıka');
      expect(original.weight, 3);
      expect(updated.title, 'Çöpleri çıkar');
      expect(updated.weight, 1);
    });

    test('Görev kimliği, ev kimliği ve oluşturan kullanıcı korunur', () {
      final original = createTask();

      final updated = original.copyWith(title: 'Yeni görev adı');

      expect(updated.id, original.id);
      expect(updated.houseId, original.houseId);
      expect(updated.createdBy, original.createdBy);
    });

    test('Atanmamış görev bir kullanıcıya atanabilir', () {
      final task = createTask();

      final assigned = task.copyWith(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
      );

      expect(assigned.isAssigned, isTrue);
      expect(assigned.assignedTo, 'user-002');
      expect(assigned.assignedAt, assignedDate);
      expect(task.isUnassigned, isTrue);
    });

    test('Bekleyen görevin ataması kaldırılabilir', () {
      final task = createTask(assignedTo: 'user-002', assignedAt: assignedDate);

      final unassigned = task.copyWith(assignedTo: null, assignedAt: null);

      expect(unassigned.isUnassigned, isTrue);
      expect(unassigned.assignedTo, isNull);
      expect(unassigned.assignedAt, isNull);
      expect(task.isAssigned, isTrue);
    });

    test('Bekleyen görev tamamlanabilir', () {
      final task = createTask(assignedTo: 'user-002', assignedAt: assignedDate);

      final completed = task.copyWith(
        status: TaskStatus.completed,
        completedAt: completedDate,
        completedBy: 'user-002',
      );

      expect(completed.isCompleted, isTrue);
      expect(completed.completedAt, completedDate);
      expect(completed.completedBy, 'user-002');
      expect(task.isPending, isTrue);
    });

    test('Tamamlanmış görev model seviyesinde yeniden açılabilir', () {
      final task = createTask(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
        status: TaskStatus.completed,
        completedAt: completedDate,
        completedBy: 'user-002',
      );

      final reopened = task.copyWith(
        status: TaskStatus.pending,
        completedAt: null,
        completedBy: null,
      );

      expect(reopened.isPending, isTrue);
      expect(reopened.isAssigned, isTrue);
      expect(reopened.completedAt, isNull);
      expect(reopened.completedBy, isNull);
    });

    test('Geçersiz ağırlıkla görev güncellenemez', () {
      final task = createTask();

      expect(() => task.copyWith(weight: 6), throwsFormatException);
    });

    test('Atama bilgileri tutarsız şekilde güncellenemez', () {
      final task = createTask();

      expect(
        () => task.copyWith(assignedTo: 'user-002'),
        throwsFormatException,
      );
    });

    test('Tamamlama bilgileri olmadan durum değiştirilemez', () {
      final task = createTask(assignedTo: 'user-002', assignedAt: assignedDate);

      expect(
        () => task.copyWith(status: TaskStatus.completed),
        throwsFormatException,
      );
    });

    test('Parametresiz copyWith mevcut bilgileri korur', () {
      final task = createTask(
        assignedTo: 'user-002',
        assignedAt: assignedDate,
        createdAt: createdDate,
        updatedAt: updatedDate,
      );

      final copied = task.copyWith();

      expect(copied.id, task.id);
      expect(copied.houseId, task.houseId);
      expect(copied.toMap(), equals(task.toMap()));
      expect(identical(copied, task), isFalse);
    });

    test('İsteğe bağlı tarih alanları null yapılabilir', () {
      final task = createTask(createdAt: createdDate, updatedAt: updatedDate);

      final updated = task.copyWith(createdAt: null, updatedAt: null);

      expect(updated.createdAt, isNull);
      expect(updated.updatedAt, isNull);
      expect(task.createdAt, createdDate);
      expect(task.updatedAt, updatedDate);
    });
  });
}

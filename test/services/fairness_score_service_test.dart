import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fridgemate/algorithms/fairness_score.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/models/task_model.dart';
import 'package:fridgemate/services/fairness_score_service.dart';

// ==================================================
// 1. ORTAK TEST VERILERI
// ==================================================

const houseId = 'house-1';

final defaultTime = DateTime(2026, 12, 9, 12);

HouseMemberModel createMember(String userId) {
  return HouseMemberModel(
    userId: userId,
    houseId: houseId,
    displayName: 'Uye $userId',
    availableDays: const [1, 2, 3, 4, 5, 6, 7],
  );
}

TaskModel createCompletedTask({
  required String id,
  required String userId,
  required int weight,
  DateTime? completedAt,
}) {
  final completionTime = completedAt ?? DateTime(2026, 12, 8, 12);

  return TaskModel(
    id: id,
    houseId: houseId,
    title: 'Gorev $id',
    weight: weight,
    dueDate: completionTime.add(const Duration(days: 1)),
    createdBy: userId,
    assignedTo: userId,
    assignedAt: completionTime.subtract(const Duration(hours: 1)),
    status: TaskStatus.completed,
    completedAt: completionTime,
    completedBy: userId,
  );
}

TaskModel createPendingTask({
  required String id,
  required String userId,
  required int weight,
}) {
  return TaskModel(
    id: id,
    houseId: houseId,
    title: 'Bekleyen gorev $id',
    weight: weight,
    dueDate: DateTime(2026, 12, 13, 18),
    createdBy: userId,
    assignedTo: userId,
    assignedAt: DateTime(2026, 12, 8, 10),
  );
}

// ==================================================
// 2. FIREBASE BAGIMSIZ TEST ORTAMI
// ==================================================

class _Fixture {
  late final StreamController<List<HouseMemberModel>> membersController;

  late final StreamController<List<TaskModel>> tasksController;

  late final FairnessScoreService service;

  StreamSubscription<FairnessScoreResult>? _subscription;

  final results = <FairnessScoreResult>[];
  final errors = <Object>[];

  DateTime now;

  bool membersCancelled = false;
  bool tasksCancelled = false;
  bool isDone = false;

  _Fixture({DateTime? referenceTime}) : now = referenceTime ?? defaultTime {
    membersController = StreamController<List<HouseMemberModel>>.broadcast(
      onCancel: () {
        membersCancelled = true;
      },
    );

    tasksController = StreamController<List<TaskModel>>.broadcast(
      onCancel: () {
        tasksCancelled = true;
      },
    );

    service = FairnessScoreService.fromStreams(
      watchMembers: (requestedHouseId) {
        expect(requestedHouseId, houseId);

        return membersController.stream;
      },
      watchTasks: (requestedHouseId) {
        expect(requestedHouseId, houseId);

        return tasksController.stream;
      },
      now: () => now,
    );
  }

  void start() {
    _subscription = service
        .watchFairnessScore(houseId)
        .listen(
          results.add,
          onError: (Object error, StackTrace stackTrace) {
            errors.add(error);
          },
          onDone: () {
            isDone = true;
          },
        );
  }

  void emitMembers(List<HouseMemberModel> members) {
    membersController.add(members);
  }

  void emitTasks(List<TaskModel> tasks) {
    tasksController.add(tasks);
  }

  void seed({
    required List<HouseMemberModel> members,
    required List<TaskModel> tasks,
  }) {
    emitMembers(members);
    emitTasks(tasks);
  }

  Future<void> cancel() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  Future<void> dispose() async {
    await cancel();

    await membersController.close();
    await tasksController.close();
  }
}

// Asenkron veri akislarinin tamamlanmasini saglar.
Future<void> _flush([Duration duration = Duration.zero]) async {
  await Future<void>.delayed(duration);
}

// Widget testi yerine normal birim testi kullanilir.
void _serviceTest(
  String description,
  Future<void> Function(_Fixture fixture) body, {
  DateTime? referenceTime,
}) {
  test(description, () async {
    final fixture = _Fixture(referenceTime: referenceTime);

    try {
      fixture.start();

      await body(fixture);
    } finally {
      await fixture.dispose();
    }
  }, timeout: const Timeout(Duration(seconds: 15)));
}

// ==================================================
// 3. SERVIS TESTLERI
// ==================================================

void main() {
  group('FairnessScoreService', () {
    // TEST 1
    _serviceTest('Uye verisi tek basina hesaplama baslatmaz', (fixture) async {
      fixture.emitMembers([createMember('A'), createMember('B')]);

      await _flush();

      expect(fixture.results, isEmpty);

      fixture.emitTasks([]);

      await _flush();

      expect(fixture.results, hasLength(1));
      expect(fixture.results.last.memberCount, 2);
      expect(fixture.results.last.score, isNull);
      expect(fixture.errors, isEmpty);
    });

    // TEST 2
    _serviceTest('Gorev verisi tek basina hesaplama baslatmaz', (
      fixture,
    ) async {
      fixture.emitTasks([
        createCompletedTask(id: 'task-1', userId: 'A', weight: 4),
      ]);

      await _flush();

      expect(fixture.results, isEmpty);

      fixture.emitMembers([createMember('A'), createMember('B')]);

      await _flush();

      expect(fixture.results, hasLength(1));
      expect(fixture.results.last.score, closeTo(50, 0.001));
    });

    // TEST 3
    _serviceTest('Bos gorev listesinde skor null olur', (fixture) async {
      fixture.seed(members: [createMember('A'), createMember('B')], tasks: []);

      await _flush();

      final result = fixture.results.single;

      expect(result.score, isNull);
      expect(result.hasData, isFalse);
      expect(result.totalCompletedWeight, 0);
      expect(result.memberCount, 2);
    });

    // TEST 4
    _serviceTest('Bekleyen gorevler adalet skoruna katilmaz', (fixture) async {
      fixture.seed(
        members: [createMember('A'), createMember('B')],
        tasks: [createPendingTask(id: 'task-1', userId: 'A', weight: 5)],
      );

      await _flush();

      final result = fixture.results.single;

      expect(result.score, isNull);
      expect(result.totalCompletedWeight, 0);

      expect(result.memberById('A')!.completedWeight, 0);
    });

    // TEST 5
    _serviceTest('Yeni tamamlanan gorev skoru otomatik gunceller', (
      fixture,
    ) async {
      final firstTask = createCompletedTask(
        id: 'task-1',
        userId: 'A',
        weight: 4,
      );

      fixture.seed(
        members: [createMember('A'), createMember('B')],
        tasks: [firstTask],
      );

      await _flush();

      expect(fixture.results.last.score, closeTo(50, 0.001));

      fixture.emitTasks([
        firstTask,
        createCompletedTask(id: 'task-2', userId: 'B', weight: 4),
      ]);

      await _flush();

      final result = fixture.results.last;

      expect(fixture.results, hasLength(2));
      expect(result.score, closeTo(100, 0.001));
      expect(result.totalCompletedWeight, 8);

      expect(result.memberById('A')!.completedWeight, 4);

      expect(result.memberById('B')!.completedWeight, 4);
    });

    // TEST 6
    _serviceTest('Yeni ev uyesi eklenince ideal pay guncellenir', (
      fixture,
    ) async {
      fixture.seed(
        members: [createMember('A'), createMember('B')],
        tasks: [
          createCompletedTask(id: 'task-1', userId: 'A', weight: 4),
          createCompletedTask(id: 'task-2', userId: 'B', weight: 4),
        ],
      );

      await _flush();

      expect(fixture.results.last.score, closeTo(100, 0.001));

      fixture.emitMembers([
        createMember('A'),
        createMember('B'),
        createMember('C'),
      ]);

      await _flush();

      final result = fixture.results.last;

      expect(result.memberCount, 3);

      expect(result.score, closeTo(66.666666, 0.001));

      expect(result.memberById('C')!.completedWeight, 0);

      expect(result.memberById('C')!.idealShare, closeTo(1 / 3, 0.001));
    });

    // TEST 7
    _serviceTest('Evden ayrilan uyenin gorevleri hesaba katilmaz', (
      fixture,
    ) async {
      fixture.seed(
        members: [createMember('A'), createMember('B')],
        tasks: [
          createCompletedTask(id: 'task-1', userId: 'A', weight: 4),
          createCompletedTask(id: 'task-2', userId: 'B', weight: 4),
        ],
      );

      await _flush();

      fixture.emitMembers([createMember('A')]);

      await _flush();

      final result = fixture.results.last;

      expect(result.memberCount, 1);
      expect(result.totalCompletedWeight, 4);
      expect(result.memberById('B'), isNull);
      expect(result.score, closeTo(100, 0.001));
    });

    // TEST 8
    _serviceTest('Onceki hafta tamamlanan gorevler sayilmaz', (fixture) async {
      fixture.seed(
        members: [createMember('A'), createMember('B')],
        tasks: [
          createCompletedTask(
            id: 'old-task',
            userId: 'A',
            weight: 5,
            completedAt: DateTime(2026, 12, 6, 12),
          ),
          createCompletedTask(id: 'current-task', userId: 'B', weight: 3),
        ],
      );

      await _flush();

      final result = fixture.results.single;

      expect(result.totalCompletedWeight, 3);

      expect(result.memberById('A')!.completedWeight, 0);

      expect(result.memberById('B')!.completedWeight, 3);

      expect(result.weekStart, DateTime(2026, 12, 7));

      expect(result.weekEndExclusive, DateTime(2026, 12, 14));
    });

    // TEST 9
    _serviceTest('Yeni haftada veri degismeden skor yenilenir', (
      fixture,
    ) async {
      fixture.seed(
        members: [createMember('A'), createMember('B')],
        tasks: [createCompletedTask(id: 'task-1', userId: 'A', weight: 4)],
      );

      await _flush();

      expect(fixture.results, hasLength(1));
      expect(fixture.results.last.hasData, isTrue);

      fixture.now = DateTime(2026, 12, 14);

      await _flush(const Duration(milliseconds: 2100));

      final result = fixture.results.last;

      expect(fixture.results, hasLength(2));

      expect(result.weekStart, DateTime(2026, 12, 14));

      expect(result.totalCompletedWeight, 0);
      expect(result.score, isNull);
      expect(result.hasData, isFalse);
    }, referenceTime: DateTime(2026, 12, 13, 23, 59, 58));

    // TEST 10
    _serviceTest('Kucuk sunucu saat farki tolere edilir', (fixture) async {
      final serverTime = fixture.now.add(const Duration(seconds: 10));

      fixture.seed(
        members: [createMember('A'), createMember('B')],
        tasks: [
          createCompletedTask(
            id: 'task-1',
            userId: 'A',
            weight: 5,
            completedAt: serverTime,
          ),
        ],
      );

      await _flush();

      final result = fixture.results.single;

      expect(result.referenceTime, serverTime);
      expect(result.totalCompletedWeight, 5);
      expect(result.score, closeTo(50, 0.001));
      expect(fixture.errors, isEmpty);
    });

    // TEST 11
    _serviceTest('Otuz saniyeyi asan saat farki hata olusturur', (
      fixture,
    ) async {
      fixture.seed(
        members: [createMember('A')],
        tasks: [
          createCompletedTask(
            id: 'task-1',
            userId: 'A',
            weight: 5,
            completedAt: fixture.now.add(const Duration(seconds: 31)),
          ),
        ],
      );

      await _flush();

      expect(fixture.results, isEmpty);
      expect(fixture.errors, hasLength(1));

      expect(fixture.errors.single, isA<FairnessScoreServiceException>());
    });

    // TEST 12
    _serviceTest('Uye veri kaynagi hatasi cikis akisina iletilir', (
      fixture,
    ) async {
      final error = StateError('Uye verisi okunamadi');

      fixture.membersController.addError(error);

      await _flush();

      expect(fixture.results, isEmpty);
      expect(fixture.errors, hasLength(1));
      expect(fixture.errors.single, same(error));
    });

    // TEST 13
    _serviceTest('Gorev veri kaynagi hatasi cikis akisina iletilir', (
      fixture,
    ) async {
      final error = StateError('Gorev verisi okunamadi');

      fixture.tasksController.addError(error);

      await _flush();

      expect(fixture.results, isEmpty);
      expect(fixture.errors, hasLength(1));
      expect(fixture.errors.single, same(error));
    });

    // TEST 14
    _serviceTest('Abonelik iptal edilince kaynaklar kapatilir', (
      fixture,
    ) async {
      fixture.seed(members: [createMember('A')], tasks: []);

      await _flush();

      expect(fixture.results, hasLength(1));

      await fixture.cancel();

      await _flush();

      expect(fixture.membersCancelled, isTrue);
      expect(fixture.tasksCancelled, isTrue);

      fixture.now = DateTime(2026, 12, 14);

      await _flush(const Duration(milliseconds: 2100));

      expect(fixture.results, hasLength(1));
    }, referenceTime: DateTime(2026, 12, 13, 23, 59, 58));

    // TEST 15
    _serviceTest('Iki kaynak kapaninca sonuc akisi kapanir', (fixture) async {
      fixture.seed(members: [createMember('A')], tasks: []);

      await _flush();

      await fixture.membersController.close();

      await _flush();

      expect(fixture.isDone, isFalse);

      await fixture.tasksController.close();

      await _flush();

      expect(fixture.isDone, isTrue);
      expect(fixture.errors, isEmpty);
    });

    // TEST 16
    test('Gecersiz ev kimlikleri reddedilir', () {
      final service = FairnessScoreService.fromStreams(
        watchMembers: (_) => const Stream<List<HouseMemberModel>>.empty(),
        watchTasks: (_) => const Stream<List<TaskModel>>.empty(),
      );

      const invalidIds = [
        '',
        ' ',
        ' house-1',
        'house-1 ',
        'house/1',
        '.',
        '..',
      ];

      for (final invalidId in invalidIds) {
        expect(
          () => service.watchFairnessScore(invalidId),
          throwsA(isA<FairnessScoreServiceException>()),
        );
      }
    });
  });
}

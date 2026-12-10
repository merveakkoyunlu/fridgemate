import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/smart_task_assignment.dart';
import 'package:fridgemate/algorithms/weekly_workload.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/models/task_model.dart';

// =========================================
// TEST VERILERI
// =========================================

const testHouseId = 'house-1';

// Persembe, 10 Aralik 2026.
final referenceTime = DateTime(2026, 12, 10, 12);

HouseMemberModel makeMember(
  String id, {
  String houseId = testHouseId,
  List<int> availableDays = const [1, 2, 3, 4, 5, 6, 7],
  HouseMemberRole role = HouseMemberRole.member,
  DateTime? lastAssignedAt,
}) {
  return HouseMemberModel(
    userId: id,
    houseId: houseId,
    displayName: 'Üye $id',
    role: role,
    availableDays: availableDays,
    lastAssignedAt: lastAssignedAt,
  );
}

TaskModel makeTask(
  String id, {
  String houseId = testHouseId,
  int weight = 3,
  DateTime? dueDate,
  String? assignedTo,
  DateTime? assignedAt,
  DateTime? completedAt,
}) {
  return TaskModel(
    id: id,
    houseId: houseId,
    title: 'Görev $id',
    weight: weight,
    dueDate: dueDate ?? DateTime(2026, 12, 13, 18),
    assignedTo: assignedTo,
    assignedAt: assignedTo == null
        ? null
        : assignedAt ?? DateTime(2026, 12, 8, 10),
    createdBy: 'creator',
    status: completedAt == null ? TaskStatus.pending : TaskStatus.completed,
    completedAt: completedAt,
    completedBy: completedAt == null ? null : assignedTo,
  );
}

Map<String, WeeklyWorkload> calculate(
  List<HouseMemberModel> members,
  List<TaskModel> tasks,
) {
  return WeeklyWorkloadCalculator.calculate(
    houseId: testHouseId,
    members: members,
    tasks: tasks,
    referenceTime: referenceTime,
  );
}

SmartAssignmentResult recommend({
  required List<HouseMemberModel> members,
  List<TaskModel> tasks = const [],
  TaskModel? target,
}) {
  return SmartTaskAssignment.recommend(
    task: target ?? makeTask('target'),
    members: members,
    tasks: tasks,
    referenceTime: referenceTime,
  );
}

void main() {
  // =========================================
  // 1. HAFTALIK IS YUKU TESTLERI
  // =========================================

  group('WeeklyWorkloadCalculator', () {
    test('Hafta pazartesi saat 00.00 baslar', () {
      expect(
        WeeklyWorkloadCalculator.weekStart(referenceTime),
        DateTime(2026, 12, 7),
      );
    });

    test('Hafta sonraki pazartesi saat 00.00 biter', () {
      expect(
        WeeklyWorkloadCalculator.weekEndExclusive(referenceTime),
        DateTime(2026, 12, 14),
      );
    });

    test('Pazar gunu dogru haftaya aittir', () {
      expect(
        WeeklyWorkloadCalculator.weekStart(DateTime(2026, 12, 13, 23, 59)),
        DateTime(2026, 12, 7),
      );
    });

    test('Pazartesi yeni hafta baslar', () {
      expect(
        WeeklyWorkloadCalculator.weekStart(DateTime(2026, 12, 14)),
        DateTime(2026, 12, 14),
      );
    });

    test('Yil gecisinde hafta baslangici dogrudur', () {
      expect(
        WeeklyWorkloadCalculator.weekStart(DateTime(2027, 1, 1)),
        DateTime(2026, 12, 28),
      );
    });

    test('Hafta araligi ve referans zamani dogru kontrol edilir', () {
      expect(
        WeeklyWorkloadCalculator.isInCurrentWeek(
          DateTime(2026, 12, 7),
          referenceTime,
        ),
        isTrue,
      );

      expect(
        WeeklyWorkloadCalculator.isInCurrentWeek(
          DateTime(2026, 12, 6, 23, 59),
          referenceTime,
        ),
        isFalse,
      );

      expect(
        WeeklyWorkloadCalculator.isInCurrentWeek(referenceTime, referenceTime),
        isTrue,
      );

      expect(
        WeeklyWorkloadCalculator.isInCurrentWeek(
          referenceTime.add(const Duration(seconds: 1)),
          referenceTime,
        ),
        isFalse,
      );

      expect(
        WeeklyWorkloadCalculator.isInCurrentWeek(
          DateTime(2026, 12, 14),
          referenceTime,
        ),
        isFalse,
      );
    });

    test('Gorevi olmayan uyelerin is yuku sifirdir', () {
      final result = calculate([makeMember('a'), makeMember('b')], []);

      expect(result.length, 2);
      expect(result['a']!.totalWeight, 0);
      expect(result['b']!.totalWeight, 0);
      expect(result['a']!.lastAssignedAt, isNull);
    });

    test('Bos uye ve gorev listesi bos sonuc verir', () {
      expect(calculate([], []), isEmpty);
    });

    test('Bekleyen gorevlerin agirliklari toplanir', () {
      final result = calculate(
        [makeMember('a')],
        [
          makeTask('t1', weight: 5, assignedTo: 'a'),
          makeTask('t2', weight: 2, assignedTo: 'a'),
        ],
      );

      expect(result['a']!.pendingWeight, 7);
      expect(result['a']!.completedWeight, 0);
      expect(result['a']!.totalWeight, 7);
    });

    test('Uyelerin is yukleri ayri hesaplanir', () {
      final result = calculate(
        [makeMember('a'), makeMember('b')],
        [
          makeTask('t1', weight: 5, assignedTo: 'a'),
          makeTask('t2', weight: 2, assignedTo: 'b'),
        ],
      );

      expect(result['a']!.totalWeight, 5);
      expect(result['b']!.totalWeight, 2);
    });

    test('Tamamlanan gorev iki kez sayilmaz', () {
      final result = calculate(
        [makeMember('a')],
        [
          makeTask(
            't1',
            weight: 4,
            assignedTo: 'a',
            completedAt: DateTime(2026, 12, 9, 15),
          ),
        ],
      );

      expect(result['a']!.pendingWeight, 0);
      expect(result['a']!.completedWeight, 4);
      expect(result['a']!.totalWeight, 4);
    });

    test('Bekleyen ve tamamlanan gorevler birlikte hesaplanir', () {
      final result = calculate(
        [makeMember('a')],
        [
          makeTask('t1', weight: 3, assignedTo: 'a'),
          makeTask(
            't2',
            weight: 5,
            assignedTo: 'a',
            completedAt: DateTime(2026, 12, 9),
          ),
        ],
      );

      expect(result['a']!.pendingWeight, 3);
      expect(result['a']!.completedWeight, 5);
      expect(result['a']!.totalWeight, 8);
    });

    test('Onceki hafta atanmis bekleyen gorev sayilmaz', () {
      final result = calculate(
        [makeMember('a')],
        [
          makeTask(
            't1',
            weight: 5,
            assignedTo: 'a',
            assignedAt: DateTime(2026, 12, 5),
          ),
        ],
      );

      expect(result['a']!.totalWeight, 0);
      expect(result['a']!.lastAssignedAt, DateTime(2026, 12, 5));
    });

    test('Eski atanmis ama bu hafta tamamlanmis gorev sayilir', () {
      final result = calculate(
        [makeMember('a')],
        [
          makeTask(
            't1',
            weight: 4,
            assignedTo: 'a',
            assignedAt: DateTime(2026, 12, 5),
            completedAt: DateTime(2026, 12, 8),
          ),
        ],
      );

      expect(result['a']!.completedWeight, 4);
      expect(result['a']!.totalWeight, 4);
    });

    test('Onceki hafta tamamlanan gorev sayilmaz', () {
      final result = calculate(
        [makeMember('a')],
        [
          makeTask(
            't1',
            weight: 5,
            assignedTo: 'a',
            assignedAt: DateTime(2026, 12, 4),
            completedAt: DateTime(2026, 12, 6),
          ),
        ],
      );

      expect(result['a']!.totalWeight, 0);
    });

    test('Atanmamis gorevler is yukune eklenmez', () {
      final result = calculate([makeMember('a')], [makeTask('t1', weight: 5)]);

      expect(result['a']!.totalWeight, 0);
    });

    test('Ev uyesi olmayan kullanicinin gorevi sayilmaz', () {
      final result = calculate(
        [makeMember('a')],
        [makeTask('t1', weight: 5, assignedTo: 'former-member')],
      );

      expect(result.length, 1);
      expect(result['a']!.totalWeight, 0);
    });

    test('Gelecekte atanmis gorevler sayilmaz', () {
      final result = calculate(
        [makeMember('a')],
        [makeTask('t1', assignedTo: 'a', assignedAt: DateTime(2026, 12, 11))],
      );

      expect(result['a']!.totalWeight, 0);
      expect(result['a']!.lastAssignedAt, isNull);
    });

    test('Gelecekte tamamlanan gorevler sayilmaz', () {
      final result = calculate(
        [makeMember('a')],
        [makeTask('t1', assignedTo: 'a', completedAt: DateTime(2026, 12, 11))],
      );

      expect(result['a']!.completedWeight, 0);
      expect(result['a']!.totalWeight, 0);
    });

    test('Son atama zamani gorevlerden belirlenir', () {
      final result = calculate(
        [makeMember('a')],
        [
          makeTask('t1', assignedTo: 'a', assignedAt: DateTime(2026, 12, 9)),
          makeTask('t2', assignedTo: 'a', assignedAt: DateTime(2026, 12, 8)),
        ],
      );

      expect(result['a']!.lastAssignedAt, DateTime(2026, 12, 9));
    });

    test('Uye kaydindaki daha yeni atama tarihi korunur', () {
      final lastAssigned = DateTime(2026, 12, 10, 9);

      final result = calculate(
        [makeMember('a', lastAssignedAt: lastAssigned)],
        [makeTask('t1', assignedTo: 'a')],
      );

      expect(result['a']!.lastAssignedAt, lastAssigned);
    });

    test('Gelecekteki uye atama tarihi kullanilmaz', () {
      final result = calculate([
        makeMember('a', lastAssignedAt: DateTime(2026, 12, 12)),
      ], []);

      expect(result['a']!.lastAssignedAt, isNull);
    });

    test('Bos ev kimligi reddedilir', () {
      expect(
        () => WeeklyWorkloadCalculator.calculate(
          houseId: '',
          members: [],
          tasks: [],
          referenceTime: referenceTime,
        ),
        throwsArgumentError,
      );
    });

    test('Farkli eve ait uye reddedilir', () {
      expect(
        () => calculate([makeMember('a', houseId: 'other-house')], []),
        throwsArgumentError,
      );
    });

    test('Farkli eve ait gorev reddedilir', () {
      expect(
        () => calculate(
          [makeMember('a')],
          [makeTask('t1', houseId: 'other-house')],
        ),
        throwsArgumentError,
      );
    });

    test('Tekrarlanan uye reddedilir', () {
      expect(
        () => calculate([makeMember('a'), makeMember('a')], []),
        throwsArgumentError,
      );
    });

    test('Tekrarlanan gorev reddedilir', () {
      final task = makeTask('t1', assignedTo: 'a');

      expect(
        () => calculate([makeMember('a')], [task, task]),
        throwsArgumentError,
      );
    });

    test('Sonuc haritasi degistirilemez', () {
      final result = calculate([makeMember('a')], []);

      expect(() => result.clear(), throwsUnsupportedError);
    });
  });

  // =========================================
  // 2. AKILLI GOREV ATAMA TESTLERI
  // =========================================

  group('SmartTaskAssignment', () {
    test('En dusuk is yukune sahip uye secilir', () {
      final result = recommend(
        members: [makeMember('a'), makeMember('b'), makeMember('c')],
        tasks: [
          makeTask('t1', weight: 5, assignedTo: 'a'),
          makeTask('t2', weight: 3, assignedTo: 'a'),
          makeTask('t3', weight: 4, assignedTo: 'b'),
          makeTask('t4', weight: 2, assignedTo: 'c'),
        ],
      );

      expect(result.hasRecommendation, isTrue);
      expect(result.status, SmartAssignmentStatus.recommended);
      expect(result.recommendedUserId, 'c');
      expect(result.recommendation!.totalWeight, 2);

      expect(
        result.candidates.map((candidate) => candidate.member.userId).toList(),
        ['c', 'b', 'a'],
      );
    });

    test('Musait olmayan en dusuk yuklu uye elenir', () {
      final result = recommend(
        members: [
          makeMember('a'),
          makeMember('b'),
          makeMember('c', availableDays: [1]),
        ],
        tasks: [
          makeTask('t1', weight: 5, assignedTo: 'a'),
          makeTask('t2', weight: 3, assignedTo: 'a'),
          makeTask('t3', weight: 4, assignedTo: 'b'),
          makeTask('t4', weight: 2, assignedTo: 'c'),
        ],
      );

      expect(result.recommendedUserId, 'b');
      expect(result.candidates.length, 2);
    });

    test('Gorevi olmayan uygun uye onceliklidir', () {
      final result = recommend(
        members: [makeMember('a'), makeMember('b')],
        tasks: [makeTask('t1', weight: 1, assignedTo: 'a')],
      );

      expect(result.recommendedUserId, 'b');
      expect(result.recommendation!.totalWeight, 0);
    });

    test('Tamamlanan gorevler uye secimini etkiler', () {
      final result = recommend(
        members: [makeMember('a'), makeMember('b')],
        tasks: [
          makeTask(
            't1',
            weight: 5,
            assignedTo: 'a',
            completedAt: DateTime(2026, 12, 9),
          ),
          makeTask('t2', weight: 2, assignedTo: 'b'),
        ],
      );

      expect(result.recommendedUserId, 'b');
    });

    test('Gorev sayisi yerine agirlik toplami kullanilir', () {
      final result = recommend(
        members: [makeMember('a'), makeMember('b')],
        tasks: [
          makeTask('t1', weight: 5, assignedTo: 'a'),
          makeTask('t2', weight: 1, assignedTo: 'b'),
          makeTask('t3', weight: 1, assignedTo: 'b'),
          makeTask('t4', weight: 1, assignedTo: 'b'),
        ],
      );

      expect(result.recommendedUserId, 'b');
      expect(result.recommendation!.totalWeight, 3);
    });

    test('Esit yukte en eski atama tarihine oncelik verilir', () {
      final result = recommend(
        members: [makeMember('a'), makeMember('b')],
        tasks: [
          makeTask(
            't1',
            weight: 3,
            assignedTo: 'a',
            assignedAt: DateTime(2026, 12, 9),
          ),
          makeTask(
            't2',
            weight: 3,
            assignedTo: 'b',
            assignedAt: DateTime(2026, 12, 8),
          ),
        ],
      );

      expect(result.recommendedUserId, 'b');
    });

    test('Esit yukte hic atama almamis uye onceliklidir', () {
      final result = recommend(
        members: [
          makeMember('a', lastAssignedAt: DateTime(2026, 12, 5)),
          makeMember('b'),
        ],
      );

      expect(result.recommendedUserId, 'b');
    });

    test('Is yuku son atama tarihinden daha onceliklidir', () {
      final result = recommend(
        members: [
          makeMember('a', lastAssignedAt: DateTime(2026, 12, 5)),
          makeMember('b', lastAssignedAt: DateTime(2026, 12, 9)),
        ],
        tasks: [
          makeTask('t1', weight: 5, assignedTo: 'a'),
          makeTask('t2', weight: 1, assignedTo: 'b'),
        ],
      );

      expect(result.recommendedUserId, 'b');
    });

    test('Tum oncelikler esitse kullanici kimligi kullanilir', () {
      final lastAssigned = DateTime(2026, 12, 5);

      final result = recommend(
        members: [
          makeMember('c', lastAssignedAt: lastAssigned),
          makeMember('b', lastAssignedAt: lastAssigned),
          makeMember('a', lastAssignedAt: lastAssigned),
        ],
      );

      expect(result.recommendedUserId, 'a');
    });

    test('Uye listesi sirasi sonucu degistirmez', () {
      final members = [makeMember('b'), makeMember('a'), makeMember('c')];

      final first = recommend(members: members);

      final second = recommend(members: members.reversed.toList());

      expect(first.recommendedUserId, second.recommendedUserId);

      expect(first.recommendedUserId, 'a');
    });

    test('Ev sahibi olmak secimde ayricalik saglamaz', () {
      final result = recommend(
        members: [
          makeMember('a', role: HouseMemberRole.owner),
          makeMember('b'),
        ],
        tasks: [makeTask('t1', weight: 5, assignedTo: 'a')],
      );

      expect(result.recommendedUserId, 'b');
    });

    test('Bugun musait olan uye uygun kabul edilir', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: [4]),
        ],
      );

      expect(result.recommendedUserId, 'a');

      expect(result.recommendation!.firstAvailableDate, DateTime(2026, 12, 10));
    });

    test('Son tarih gunundeki musaitlik kabul edilir', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: [7]),
        ],
      );

      expect(result.recommendedUserId, 'a');

      expect(result.recommendation!.firstAvailableDate, DateTime(2026, 12, 13));
    });

    test('Son tarihten sonraki musaitlik kabul edilmez', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: [1]),
        ],
      );

      expect(result.status, SmartAssignmentStatus.noAvailableMembers);
      expect(result.hasRecommendation, isFalse);
      expect(result.recommendation, isNull);
    });

    test('Musaitlik kontrolu hafta gecisini destekler', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: [1]),
        ],
        target: makeTask('target', dueDate: DateTime(2026, 12, 15)),
      );

      expect(result.recommendedUserId, 'a');

      expect(result.recommendation!.firstAvailableDate, DateTime(2026, 12, 14));
    });

    test('Yedi gunluk dongude son uygun gun bulunur', () {
      final date = SmartTaskAssignment.firstAvailableDate(
        member: makeMember('a', availableDays: [3]),
        referenceTime: referenceTime,
        dueDate: DateTime(2026, 12, 30),
      );

      expect(date, DateTime(2026, 12, 16));
    });

    test('Ayni gun icindeki gelecek son tarih kabul edilir', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: [4]),
        ],
        target: makeTask('target', dueDate: DateTime(2026, 12, 10, 18)),
      );

      expect(result.hasRecommendation, isTrue);
    });

    test('UTC son tarih yerel takvim gunune gore degerlendirilir', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: [7]),
        ],
        target: makeTask('target', dueDate: DateTime(2026, 12, 13, 18).toUtc()),
      );

      expect(result.recommendedUserId, 'a');

      expect(result.recommendation!.firstAvailableDate, DateTime(2026, 12, 13));
    });

    test('Musaitlik bilgisi olmayan uye elenir', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: []),
          makeMember('b'),
        ],
      );

      expect(result.recommendedUserId, 'b');
      expect(result.candidates.length, 1);
    });

    test('Hic uygun uye yoksa atama onerilmez', () {
      final result = recommend(
        members: [
          makeMember('a', availableDays: []),
          makeMember('b', availableDays: [1]),
        ],
      );

      expect(result.status, SmartAssignmentStatus.noAvailableMembers);

      expect(result.candidates, isEmpty);
      expect(result.recommendedUserId, isNull);
      expect(result.message, isNotEmpty);
    });

    test('Evde uye yoksa atama onerilmez', () {
      final result = recommend(members: []);

      expect(result.status, SmartAssignmentStatus.noMembers);

      expect(result.hasRecommendation, isFalse);
      expect(result.message, isNotEmpty);
    });

    test('Gecikmis goreve atama onerilmez', () {
      final result = recommend(
        members: [makeMember('a')],
        target: makeTask('target', dueDate: DateTime(2026, 12, 9)),
      );

      expect(result.status, SmartAssignmentStatus.deadlinePassed);

      expect(result.hasRecommendation, isFalse);
    });

    test('Son tarihi referans zamanina esit gorev reddedilir', () {
      final result = recommend(
        members: [makeMember('a')],
        target: makeTask('target', dueDate: referenceTime),
      );

      expect(result.status, SmartAssignmentStatus.deadlinePassed);
    });

    test('Zaten atanmis gorev yeniden atanmaz', () {
      final result = recommend(
        members: [makeMember('a'), makeMember('b')],
        target: makeTask('target', assignedTo: 'a'),
      );

      expect(result.status, SmartAssignmentStatus.taskAlreadyAssigned);

      expect(result.hasRecommendation, isFalse);
    });

    test('Tamamlanmis gorev yeniden atanmaz', () {
      final result = recommend(
        members: [makeMember('a'), makeMember('b')],
        target: makeTask(
          'target',
          assignedTo: 'a',
          completedAt: DateTime(2026, 12, 9),
        ),
      );

      expect(result.status, SmartAssignmentStatus.taskCompleted);

      expect(result.hasRecommendation, isFalse);
    });

    test('Farkli eve ait uye ile atama yapilamaz', () {
      expect(
        () => recommend(members: [makeMember('a', houseId: 'other-house')]),
        throwsArgumentError,
      );
    });

    test('Farkli eve ait gorevler kullanilamaz', () {
      expect(
        () => recommend(
          members: [makeMember('a')],
          tasks: [makeTask('t1', houseId: 'other-house')],
        ),
        throwsArgumentError,
      );
    });

    test('Tekrarlanan uyelerle atama yapilamaz', () {
      expect(
        () => recommend(members: [makeMember('a'), makeMember('a')]),
        throwsArgumentError,
      );
    });

    test('Tekrarlanan gorevlerle atama yapilamaz', () {
      final task = makeTask('t1', assignedTo: 'a');

      expect(
        () => recommend(members: [makeMember('a')], tasks: [task, task]),
        throwsArgumentError,
      );
    });

    test('Algoritma mevcut gorevi ve uye listesini degistirmez', () {
      final members = [makeMember('b'), makeMember('a')];

      final target = makeTask('target');

      final tasks = [makeTask('t1', weight: 5, assignedTo: 'b'), target];

      final result = recommend(members: members, tasks: tasks, target: target);

      expect(result.recommendedUserId, 'a');
      expect(target.assignedTo, isNull);
      expect(target.assignedAt, isNull);
      expect(target.isPending, isTrue);
      expect(members.first.userId, 'b');
      expect(tasks.length, 2);
      expect(tasks.first.assignedTo, 'b');
      expect(tasks.first.weight, 5);
    });

    test('Aday listesi degistirilemez', () {
      final result = recommend(members: [makeMember('a')]);

      expect(() => result.candidates.clear(), throwsUnsupportedError);
    });

    test('Oneri mesaji uye adi ve is yukunu icerir', () {
      final result = recommend(
        members: [makeMember('a')],
        tasks: [makeTask('t1', weight: 3, assignedTo: 'a')],
      );

      expect(result.message, contains('Üye a'));
      expect(result.message, contains('3 puan'));
    });
  });
}

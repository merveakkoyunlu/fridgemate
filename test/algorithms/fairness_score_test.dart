import 'package:flutter_test/flutter_test.dart';
import 'package:fridgemate/algorithms/fairness_score.dart';
import 'package:fridgemate/models/house_member_model.dart';
import 'package:fridgemate/models/task_model.dart';

void main() {
  const houseId = 'house-1';

  final reference = DateTime(2026, 12, 9, 12);
  final monday = DateTime(2026, 12, 7);
  final nextMonday = DateTime(2026, 12, 14);
  final sunday = DateTime(2026, 12, 6, 23, 59, 59);

  HouseMemberModel member(String id, {String? name, String house = houseId}) =>
      HouseMemberModel(userId: id, houseId: house, displayName: name ?? id);

  final a = member('a', name: 'Ali');
  final b = member('b', name: 'Buse');
  final c = member('c', name: 'Cem');

  TaskModel task(
    String id,
    String? uid,
    int weight, {
    bool completed = true,
    DateTime? assigned,
    DateTime? finished,
    String house = houseId,
  }) {
    final assignment = uid == null ? null : (assigned ?? sunday);
    final completion = completed ? (finished ?? reference) : null;
    final created = assignment ?? sunday;

    return TaskModel(
      id: id,
      houseId: house,
      title: 'Test $id',
      weight: weight,
      dueDate: nextMonday,
      assignedTo: uid,
      assignedAt: assignment,
      createdBy: 'a',
      status: completed ? TaskStatus.completed : TaskStatus.pending,
      createdAt: created,
      updatedAt: completion ?? created,
      completedAt: completion,
      completedBy: completed ? uid : null,
    );
  }

  FairnessScoreResult calculate(
    List<HouseMemberModel> members,
    List<TaskModel> tasks, {
    String house = houseId,
    DateTime? at,
  }) => FairnessScoreCalculator.calculate(
    houseId: house,
    members: members,
    tasks: tasks,
    referenceTime: at ?? reference,
  );

  // ==========================================
  // 1. MATEMATIKSEL DOGRULUK TESTLERI
  // ==========================================

  group('Adalet skoru - matematik', () {
    test('Esit iki uye: 100', () {
      final r = calculate([a, b], [task('1', 'a', 4), task('2', 'b', 4)]);

      expect(r.score, closeTo(100, 1e-9));
      expect(r.totalCompletedWeight, 8);
      expect(r.idealWeightPerMember, 4);
    });

    test('6 ve 4: 90', () {
      final r = calculate(
        [a, b],
        [task('1', 'a', 3), task('2', 'a', 3), task('3', 'b', 4)],
      );

      expect(r.score, closeTo(90, 1e-9));
    });

    test('8 ve 4: 83.333', () {
      final r = calculate(
        [a, b],
        [task('1', 'a', 4), task('2', 'a', 4), task('3', 'b', 4)],
      );

      expect(r.score, closeTo(250 / 3, 1e-9));
    });

    test('Iki uyede tum is tek kiside: 50', () {
      final r = calculate([a, b], [task('1', 'a', 4)]);

      expect(r.score, closeTo(50, 1e-9));
      expect(r.memberById('b')!.completedWeight, 0);
      expect(r.memberById('b')!.actualShare, 0);
    });

    test('Uc uye esit: 100', () {
      final r = calculate(
        [a, b, c],
        [task('1', 'a', 4), task('2', 'b', 4), task('3', 'c', 4)],
      );

      expect(r.score, closeTo(100, 1e-9));
    });

    test('8, 4, 0: 66.667', () {
      final r = calculate(
        [a, b, c],
        [task('1', 'a', 4), task('2', 'a', 4), task('3', 'b', 4)],
      );

      expect(r.score, closeTo(200 / 3, 1e-9));
    });

    test('Uc uyede tum is tek kiside: 33.333', () {
      final r = calculate([a, b, c], [task('1', 'a', 4)]);

      expect(r.score, closeTo(100 / 3, 1e-9));
    });

    test('Tek uye: matematiksel 100', () {
      final r = calculate([a], [task('1', 'a', 3)]);

      expect(r.score, closeTo(100, 1e-9));
      expect(r.memberCount, 1);
    });

    test('Gorev sayisi degil agirlik kullanilir', () {
      final r = calculate([a, b], [task('1', 'a', 5), task('2', 'b', 1)]);

      expect(r.score, closeTo(200 / 3, 1e-9));
    });

    test('Is yukleri orantili buyudugunde skor degismez', () {
      final first = calculate([a, b], [task('1', 'a', 2), task('2', 'b', 1)]);

      final second = calculate([a, b], [task('1', 'a', 4), task('2', 'b', 2)]);

      expect(second.score, closeTo(first.score!, 1e-9));
    });
  });

  // ==========================================
  // 2. VERI VE HAFTA FILTRELERI
  // ==========================================

  group('Adalet skoru - veri ve hafta filtreleri', () {
    test('Uye yoksa veri yok', () {
      final r = calculate([], []);

      expect(r.hasData, isFalse);
      expect(r.score, isNull);
      expect(r.members, isEmpty);
      expect(r.totalCompletedWeight, 0);
      expect(r.idealWeightPerMember, isNull);
    });

    test('Uye var tamamlanan gorev yoksa skor null', () {
      final r = calculate([a, b], []);

      expect(r.hasData, isFalse);
      expect(r.score, isNull);
      expect(r.memberCount, 2);
      expect(r.idealWeightPerMember, isNull);

      for (final m in r.members) {
        expect(m.completedWeight, 0);
        expect(m.actualShare, isNull);
        expect(m.actualPercentage, isNull);
        expect(m.shareDifference, isNull);
        expect(m.idealPercentage, 50);
      }
    });

    test('Bekleyen ve atanmamis gorevler dislanir', () {
      final r = calculate(
        [a, b],
        [
          task('1', 'a', 5, completed: false, assigned: monday),
          task('2', null, 4, completed: false),
        ],
      );

      expect(r.score, isNull);
      expect(r.totalCompletedWeight, 0);
    });

    test('Onceki hafta atanip bu hafta biten gorev sayilir', () {
      final r = calculate(
        [a, b],
        [task('1', 'a', 4, assigned: sunday, finished: monday)],
      );

      expect(r.totalCompletedWeight, 4);
      expect(r.score, closeTo(50, 1e-9));
    });

    test('Onceki hafta biten gorev sayilmaz', () {
      final r = calculate([a, b], [task('1', 'a', 4, finished: sunday)]);

      expect(r.score, isNull);
    });

    test('Referans aninda biten gorev dahil', () {
      final r = calculate([a], [task('1', 'a', 4, finished: reference)]);

      expect(r.totalCompletedWeight, 4);
    });

    test('Referans sonrasinda biten gorev haric', () {
      final r = calculate(
        [a],
        [
          task(
            '1',
            'a',
            4,
            finished: reference.add(const Duration(seconds: 1)),
          ),
        ],
      );

      expect(r.score, isNull);
    });

    test('Sonraki pazartesi mevcut haftaya dahil degil', () {
      final r = calculate([a], [task('1', 'a', 4, finished: nextMonday)]);

      expect(r.score, isNull);
    });

    test('Hafta araligi pazartesi baslar ve pazartesi biter', () {
      final r = calculate([a], []);

      expect(r.weekStart, monday);
      expect(r.weekEndExclusive, nextMonday);
      expect(r.referenceTime, reference);
      expect(r.houseId, houseId);
    });

    test('Yeni haftada eski tamamlamalar sayilmaz', () {
      final r = calculate([a], [task('1', 'a', 4)], at: nextMonday);

      expect(r.score, isNull);
      expect(r.weekStart, nextMonday);
    });

    test('Eski ev uyesinin tamamladigi gorev dislanir', () {
      final r = calculate([a, b], [task('1', 'former', 5), task('2', 'a', 2)]);

      expect(r.totalCompletedWeight, 2);
      expect(r.memberById('former'), isNull);
    });

    test('Bekleyen agirlik tamamlanan skoru etkilemez', () {
      final r = calculate(
        [a, b],
        [
          task('1', 'a', 4),
          task('2', 'b', 5, completed: false, assigned: monday),
        ],
      );

      expect(r.score, closeTo(50, 1e-9));
      expect(r.totalCompletedWeight, 4);
    });
  });

  // ==========================================
  // 3. SONUC VE GECERLILIK TESTLERI
  // ==========================================

  group('Adalet skoru - sonuc ve girdi kontrolleri', () {
    test('Paylar ve ideal pay farklari dogru', () {
      final r = calculate([a, b], [task('1', 'a', 3), task('2', 'b', 1)]);

      final m = r.memberById('a')!;

      expect(m.displayName, 'Ali');
      expect(m.actualShare, closeTo(.75, 1e-9));
      expect(m.actualPercentage, closeTo(75, 1e-9));
      expect(m.idealShare, .5);
      expect(m.idealPercentage, 50);
      expect(m.shareDifference, closeTo(.25, 1e-9));

      expect(r.memberById('b')!.shareDifference, closeTo(-.25, 1e-9));

      expect(
        r.members.fold<double>(0, (s, m) => s + m.actualShare!),
        closeTo(1, 1e-9),
      );
    });

    test('Agirlik, isim ve kimlige gore siralama', () {
      final x = member('x', name: 'Aynı');
      final y = member('y', name: 'Aynı');

      final r = calculate([y, c, x, b], [task('1', 'c', 5), task('2', 'b', 1)]);

      expect(
        r.members.map((m) => m.userId),
        orderedEquals(['c', 'b', 'x', 'y']),
      );
    });

    test('Uye sonuc listesi degistirilemez', () {
      final r = calculate([a], []);

      expect(() => r.members.clear(), throwsUnsupportedError);
    });

    test('Bos ev kimligi reddedilir', () {
      expect(() => calculate([], [], house: ' '), throwsArgumentError);
    });

    test('Farkli eve ait uye reddedilir', () {
      expect(
        () => calculate([member('x', house: 'other')], []),
        throwsArgumentError,
      );
    });

    test('Farkli eve ait gorev reddedilir', () {
      expect(
        () => calculate([a], [task('1', 'a', 2, house: 'other')]),
        throwsArgumentError,
      );
    });

    test('Tekrar eden uye reddedilir', () {
      expect(() => calculate([a, a], []), throwsArgumentError);
    });

    test('Tekrar eden gorev reddedilir', () {
      final t = task('1', 'a', 2);

      expect(() => calculate([a], [t, t]), throwsArgumentError);
    });

    test('Girdi sirasi skoru degistirmez', () {
      final tasks = [task('1', 'a', 3), task('2', 'b', 2)];

      final first = calculate([a, b], tasks);

      final second = calculate([b, a], tasks.reversed.toList());

      expect(second.score, closeTo(first.score!, 1e-9));

      expect(
        second.members.map((m) => m.userId),
        orderedEquals(first.members.map((m) => m.userId)),
      );
    });
  });
}

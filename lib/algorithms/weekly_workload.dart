import '../models/house_member_model.dart';
import '../models/task_model.dart';

// Bir ev uyesinin haftalik is yuku bilgileri.
class WeeklyWorkload {
  final String userId;
  final int pendingWeight;
  final int completedWeight;

  // Mevcut kayitlardan belirlenen son gorev atama zamani.
  final DateTime? lastAssignedAt;

  const WeeklyWorkload({
    required this.userId,
    required this.pendingWeight,
    required this.completedWeight,
    required this.lastAssignedAt,
  });

  // Her gorev yalnizca bir kez hesaba katilir.
  int get totalWeight => pendingWeight + completedWeight;
}

// Haftalik is yukunu Firebase baglantisi olmadan hesaplar.
class WeeklyWorkloadCalculator {
  const WeeklyWorkloadCalculator._();

  // Haftanin baslangici: Pazartesi 00.00.
  static DateTime weekStart(DateTime referenceTime) {
    final local = referenceTime.toLocal();

    return DateTime(
      local.year,
      local.month,
      local.day - (local.weekday - DateTime.monday),
    );
  }

  // Sonraki haftanin baslangici.
  // Bitis zamani hesaplamaya dahil edilmez.
  static DateTime weekEndExclusive(DateTime referenceTime) {
    final start = weekStart(referenceTime);

    return DateTime(start.year, start.month, start.day + 7);
  }

  // Tarihin referans zamanina kadar olan mevcut
  // hafta araliginda bulunup bulunmadigini kontrol eder.
  static bool isInCurrentWeek(DateTime date, DateTime referenceTime) {
    final start = weekStart(referenceTime);
    final end = weekEndExclusive(referenceTime);

    return !date.isBefore(start) &&
        date.isBefore(end) &&
        !date.isAfter(referenceTime);
  }

  static Map<String, WeeklyWorkload> calculate({
    required String houseId,
    required Iterable<HouseMemberModel> members,
    required Iterable<TaskModel> tasks,
    required DateTime referenceTime,
  }) {
    if (houseId.trim().isEmpty) {
      throw ArgumentError('Ev kimliği boş olamaz.');
    }

    final pendingWeights = <String, int>{};
    final completedWeights = <String, int>{};
    final lastAssignments = <String, DateTime?>{};

    // =========================================
    // 1. EV UYELERINI HAZIRLA
    // =========================================

    for (final member in members) {
      if (member.houseId != houseId) {
        throw ArgumentError('Farklı bir eve ait üye hesaplamaya katılamaz.');
      }

      if (pendingWeights.containsKey(member.userId)) {
        throw ArgumentError('Aynı ev üyesi birden fazla kez bulunamaz.');
      }

      pendingWeights[member.userId] = 0;
      completedWeights[member.userId] = 0;

      final lastAssigned = member.lastAssignedAt;

      lastAssignments[member.userId] =
          lastAssigned != null && !lastAssigned.isAfter(referenceTime)
          ? lastAssigned
          : null;
    }

    // =========================================
    // 2. GOREVLERI INCELE
    // =========================================

    final processedTaskIds = <String>{};

    for (final task in tasks) {
      if (task.houseId != houseId) {
        throw ArgumentError('Farklı bir eve ait görev hesaplamaya katılamaz.');
      }

      if (!processedTaskIds.add(task.id)) {
        throw ArgumentError('Aynı görev birden fazla kez hesaplanamaz.');
      }

      final userId = task.assignedTo;

      // Atanmamis gorevlerin is yuku katkisi yoktur.
      // Artik ev uyesi olmayan kisiler de hesaba katilmaz.
      if (userId == null || !pendingWeights.containsKey(userId)) {
        continue;
      }

      final assignedAt = task.assignedAt!;

      if (assignedAt.isAfter(referenceTime)) {
        continue;
      }

      // Son atanma zamanini mevcut gorevlerden de belirle.
      // Bu sayede eski uye kayitlarindaki null degerler
      // algoritmanin karar vermesini engellemez.
      final previousAssignment = lastAssignments[userId];

      if (previousAssignment == null ||
          assignedAt.isAfter(previousAssignment)) {
        lastAssignments[userId] = assignedAt;
      }

      // Bekleyen gorevleri atama tarihine gore hesapla.
      if (task.isPending) {
        if (isInCurrentWeek(assignedAt, referenceTime)) {
          pendingWeights[userId] = pendingWeights[userId]! + task.weight;
        }

        continue;
      }

      // Tamamlanan gorevleri tamamlanma tarihine gore hesapla.
      if (task.isCompleted) {
        final completedAt = task.completedAt!;

        if (isInCurrentWeek(completedAt, referenceTime)) {
          completedWeights[userId] = completedWeights[userId]! + task.weight;
        }
      }
    }

    // =========================================
    // 3. SONUCLARI OLUSTUR
    // =========================================

    final results = <String, WeeklyWorkload>{};

    for (final userId in pendingWeights.keys) {
      results[userId] = WeeklyWorkload(
        userId: userId,
        pendingWeight: pendingWeights[userId]!,
        completedWeight: completedWeights[userId]!,
        lastAssignedAt: lastAssignments[userId],
      );
    }

    return Map<String, WeeklyWorkload>.unmodifiable(results);
  }
}

import '../models/house_member_model.dart';
import '../models/task_model.dart';
import 'weekly_workload.dart';

// ==================================================
// 1. UYE BAZLI ADALET SKORU BILGILERI
// ==================================================

class FairnessMemberResult {
  final String userId;
  final String displayName;

  // Mevcut hafta tamamlanan gorevlerin toplam agirligi.
  final int completedWeight;

  // Uyenin toplam tamamlanan is yukundeki payi.
  // Toplam is yuku sifirsa null olur.
  final double? actualShare;

  // Esit gorev dagilimi durumundaki ideal pay.
  final double idealShare;

  const FairnessMemberResult({
    required this.userId,
    required this.displayName,
    required this.completedWeight,
    required this.actualShare,
    required this.idealShare,
  });

  // Gerceklesen yuzdelik is yuku payi.
  double? get actualPercentage {
    final share = actualShare;

    return share == null ? null : share * 100;
  }

  // Ideal yuzdelik is yuku payi.
  double get idealPercentage => idealShare * 100;

  // Gerceklesen payin ideal paydan farki.
  double? get shareDifference {
    final share = actualShare;

    return share == null ? null : share - idealShare;
  }
}

// ==================================================
// 2. GENEL ADALET SKORU SONUCU
// ==================================================

class FairnessScoreResult {
  final String houseId;

  final DateTime referenceTime;
  final DateTime weekStart;
  final DateTime weekEndExclusive;

  final int totalCompletedWeight;

  // Veri yoksa skor hesaplanmaz.
  final double? score;

  // Uye bazli hesaplama sonuclari.
  final List<FairnessMemberResult> members;

  FairnessScoreResult({
    required this.houseId,
    required this.referenceTime,
    required this.weekStart,
    required this.weekEndExclusive,
    required this.totalCompletedWeight,
    required this.score,
    required List<FairnessMemberResult> members,
  }) : members = List<FairnessMemberResult>.unmodifiable(members);

  // Hesaplamaya katilan ev uyesi sayisi.
  int get memberCount => members.length;

  // Adalet skoru icin yeterli veri var mi?
  bool get hasData => score != null;

  // Uye basina dusen ideal agirlikli is yuku.
  double? get idealWeightPerMember {
    if (!hasData || memberCount == 0) {
      return null;
    }

    return totalCompletedWeight / memberCount;
  }

  // Belirli bir uyenin hesaplama sonucunu getir.
  FairnessMemberResult? memberById(String userId) {
    for (final member in members) {
      if (member.userId == userId) {
        return member;
      }
    }

    return null;
  }
}

// ==================================================
// 3. ADALET SKORU ALGORITMASI
// ==================================================

class FairnessScoreCalculator {
  const FairnessScoreCalculator._();

  static FairnessScoreResult calculate({
    required String houseId,
    required Iterable<HouseMemberModel> members,
    required Iterable<TaskModel> tasks,
    required DateTime referenceTime,
  }) {
    // Iterable girdisini bir kez listeye donustur.
    final memberList = members.toList(growable: false);

    // Mevcut haftalik is yuku algoritmasini kullan.
    // Ev kimligi, tekrar eden uye ve gorev kontrolleri
    // WeeklyWorkloadCalculator tarafindan yapilir.
    final workloads = WeeklyWorkloadCalculator.calculate(
      houseId: houseId,
      members: memberList,
      tasks: tasks,
      referenceTime: referenceTime,
    );

    final weekStart = WeeklyWorkloadCalculator.weekStart(referenceTime);

    final weekEndExclusive = WeeklyWorkloadCalculator.weekEndExclusive(
      referenceTime,
    );

    final memberCount = memberList.length;

    // =========================================
    // 3.1. TOPLAM TAMAMLANAN IS YUKU
    // =========================================

    final totalCompletedWeight = workloads.values.fold<int>(
      0,
      (sum, workload) => sum + workload.completedWeight,
    );

    // Evde hic uye yoksa skor hesaplanmaz.
    if (memberCount == 0) {
      return FairnessScoreResult(
        houseId: houseId,
        referenceTime: referenceTime,
        weekStart: weekStart,
        weekEndExclusive: weekEndExclusive,
        totalCompletedWeight: 0,
        score: null,
        members: const [],
      );
    }

    // =========================================
    // 3.2. IDEAL IS YUKU PAYI
    // =========================================

    final idealShare = 1.0 / memberCount;

    final memberResults = <FairnessMemberResult>[];

    double totalDeviation = 0;

    // =========================================
    // 3.3. UYE BAZLI HESAPLAMALAR
    // =========================================

    for (final member in memberList) {
      final completedWeight = workloads[member.userId]!.completedWeight;

      final double? actualShare = totalCompletedWeight == 0
          ? null
          : completedWeight / totalCompletedWeight;

      // Gerceklesen pay ile ideal pay arasindaki
      // mutlak farki hesapla.
      if (actualShare != null) {
        totalDeviation += (actualShare - idealShare).abs();
      }

      memberResults.add(
        FairnessMemberResult(
          userId: member.userId,
          displayName: member.displayName,
          completedWeight: completedWeight,
          actualShare: actualShare,
          idealShare: idealShare,
        ),
      );
    }

    // =========================================
    // 3.4. SONUCLARI SIRALA
    // =========================================

    // Tamamlanan agirlikli is yuku azalan sirada.
    // Esitlik halinde isim, sonra kullanici kimligi.
    memberResults.sort((a, b) {
      final weightComparison = b.completedWeight.compareTo(a.completedWeight);

      if (weightComparison != 0) {
        return weightComparison;
      }

      final nameComparison = a.displayName.compareTo(b.displayName);

      if (nameComparison != 0) {
        return nameComparison;
      }

      return a.userId.compareTo(b.userId);
    });

    // =========================================
    // 3.5. ADALET SKORUNU HESAPLA
    // =========================================

    double? score;

    if (totalCompletedWeight > 0) {
      final calculatedScore = 100.0 * (1.0 - 0.5 * totalDeviation);

      // Ondalik sayi hassasiyetinden kaynaklanabilecek
      // sinir asimlarini engelle.
      score = calculatedScore.clamp(0.0, 100.0).toDouble();
    }

    // =========================================
    // 3.6. GENEL SONUCU DONDUR
    // =========================================

    return FairnessScoreResult(
      houseId: houseId,
      referenceTime: referenceTime,
      weekStart: weekStart,
      weekEndExclusive: weekEndExclusive,
      totalCompletedWeight: totalCompletedWeight,
      score: score,
      members: memberResults,
    );
  }
}

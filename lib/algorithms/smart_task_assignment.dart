import '../models/house_member_model.dart';
import '../models/task_model.dart';
import 'weekly_workload.dart';

// Akilli gorev atama isleminin olasi sonuclari.
enum SmartAssignmentStatus {
  recommended,
  noMembers,
  noAvailableMembers,
  taskAlreadyAssigned,
  taskCompleted,
  deadlinePassed,
}

// Atamaya uygun bir ev uyesinin degerlendirme sonucu.
class AssignmentCandidate {
  final HouseMemberModel member;
  final WeeklyWorkload workload;

  // Gorevin yapilabilecegi ilk uygun takvim gunu.
  final DateTime firstAvailableDate;

  const AssignmentCandidate({
    required this.member,
    required this.workload,
    required this.firstAvailableDate,
  });

  int get totalWeight => workload.totalWeight;

  DateTime? get lastAssignedAt => workload.lastAssignedAt;
}

// Algoritmanin dondurdugu sonuc.
class SmartAssignmentResult {
  final SmartAssignmentStatus status;
  final List<AssignmentCandidate> candidates;

  SmartAssignmentResult({
    required this.status,
    List<AssignmentCandidate> candidates = const [],
  }) : candidates = List<AssignmentCandidate>.unmodifiable(candidates);

  bool get hasRecommendation =>
      status == SmartAssignmentStatus.recommended && candidates.isNotEmpty;

  AssignmentCandidate? get recommendation =>
      hasRecommendation ? candidates.first : null;

  String? get recommendedUserId => recommendation?.member.userId;

  String get message {
    switch (status) {
      case SmartAssignmentStatus.recommended:
        final selected = recommendation!;

        return '${selected.member.displayName} önerildi. '
            'Haftalık iş yükü: ${selected.totalWeight} puan.';

      case SmartAssignmentStatus.noMembers:
        return 'Evde görev atanabilecek üye bulunamadı.';

      case SmartAssignmentStatus.noAvailableMembers:
        return 'Görevin son tarihine kadar uygun üye bulunamadı.';

      case SmartAssignmentStatus.taskAlreadyAssigned:
        return 'Bu görev zaten bir ev üyesine atanmış.';

      case SmartAssignmentStatus.taskCompleted:
        return 'Tamamlanmış görev yeniden atanamaz.';

      case SmartAssignmentStatus.deadlinePassed:
        return 'Görevin son tarihi geçmiş.';
    }
  }
}

class SmartTaskAssignment {
  const SmartTaskAssignment._();

  // =========================================
  // 1. MUSAITLIK KONTROLU
  // =========================================

  static DateTime? firstAvailableDate({
    required HouseMemberModel member,
    required DateTime referenceTime,
    required DateTime dueDate,
  }) {
    if (!member.hasAvailability || !dueDate.isAfter(referenceTime)) {
      return null;
    }

    final start = referenceTime.toLocal();
    final deadline = dueDate.toLocal();

    final deadlineDay = DateTime(deadline.year, deadline.month, deadline.day);

    // Musaitlik gunleri haftalik tekrar ettigi icin
    // en fazla yedi takvim gununu kontrol etmek yeterlidir.
    for (var offset = 0; offset < 7; offset++) {
      final day = DateTime(start.year, start.month, start.day + offset);

      if (day.isAfter(deadlineDay)) {
        break;
      }

      if (member.isAvailableOn(day)) {
        return day;
      }
    }

    return null;
  }

  // =========================================
  // 2. ADAYLARIN SIRALANMASI
  // =========================================

  static int _compareCandidates(
    AssignmentCandidate first,
    AssignmentCandidate second,
  ) {
    // Ilk oncelik: en dusuk haftalik is yuku.
    final workloadComparison = first.totalWeight.compareTo(second.totalWeight);

    if (workloadComparison != 0) {
      return workloadComparison;
    }

    // Ikinci oncelik: en uzun suredir gorev almayan uye.
    final firstDate = first.lastAssignedAt;
    final secondDate = second.lastAssignedAt;

    if (firstDate == null && secondDate != null) {
      return -1;
    }

    if (firstDate != null && secondDate == null) {
      return 1;
    }

    if (firstDate != null && secondDate != null) {
      final dateComparison = firstDate.compareTo(secondDate);

      if (dateComparison != 0) {
        return dateComparison;
      }
    }

    // Son esitlik durumunda karar deterministik olmalidir.
    return first.member.userId.compareTo(second.member.userId);
  }

  // =========================================
  // 3. AKILLI GOREV ATAMA ONERISI
  // =========================================

  static SmartAssignmentResult recommend({
    required TaskModel task,
    required List<HouseMemberModel> members,
    required Iterable<TaskModel> tasks,
    required DateTime referenceTime,
  }) {
    // Tamamlanmis gorevler yeniden atanamaz.
    if (task.isCompleted) {
      return SmartAssignmentResult(status: SmartAssignmentStatus.taskCompleted);
    }

    // Mevcut manuel atamalar korunur.
    if (task.isAssigned) {
      return SmartAssignmentResult(
        status: SmartAssignmentStatus.taskAlreadyAssigned,
      );
    }

    // Son tarihi gecmis gorevlere otomatik atama yapilmaz.
    if (!task.dueDate.isAfter(referenceTime)) {
      return SmartAssignmentResult(
        status: SmartAssignmentStatus.deadlinePassed,
      );
    }

    if (members.isEmpty) {
      return SmartAssignmentResult(status: SmartAssignmentStatus.noMembers);
    }

    // Ev uyelerinin haftalik is yuklerini hesapla.
    final workloads = WeeklyWorkloadCalculator.calculate(
      houseId: task.houseId,
      members: members,
      tasks: tasks,
      referenceTime: referenceTime,
    );

    final candidates = <AssignmentCandidate>[];

    // Gorevin son tarihine kadar musait olan uyeleri bul.
    for (final member in members) {
      final availableDate = firstAvailableDate(
        member: member,
        referenceTime: referenceTime,
        dueDate: task.dueDate,
      );

      if (availableDate == null) {
        continue;
      }

      candidates.add(
        AssignmentCandidate(
          member: member,
          workload: workloads[member.userId]!,
          firstAvailableDate: availableDate,
        ),
      );
    }

    if (candidates.isEmpty) {
      return SmartAssignmentResult(
        status: SmartAssignmentStatus.noAvailableMembers,
      );
    }

    // Adaylari oncelik kurallarina gore sirala.
    candidates.sort(_compareCandidates);

    return SmartAssignmentResult(
      status: SmartAssignmentStatus.recommended,
      candidates: candidates,
    );
  }
}

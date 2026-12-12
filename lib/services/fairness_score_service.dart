import 'dart:async';

import '../algorithms/fairness_score.dart';
import '../models/house_member_model.dart';
import '../models/task_model.dart';
import 'house_service.dart';
import 'task_service.dart';

// Adalet skoru servisinde olusan kontrollu hatalar.
class FairnessScoreServiceException implements Exception {
  final String message;

  const FairnessScoreServiceException(this.message);

  @override
  String toString() => message;
}

class FairnessScoreService {
  final Stream<List<HouseMemberModel>> Function(String houseId) _watchMembers;

  final Stream<List<TaskModel>> Function(String houseId) _watchTasks;

  final DateTime Function() _now;

  static const Duration maxClockDifference = Duration(seconds: 30);

  // ==================================================
  // 1. SERVIS BAGIMLILIKLARI
  // ==================================================

  // Gercek uygulamada mevcut Firebase servisleri kullanilir.
  FairnessScoreService({
    required HouseService houseService,
    required TaskService taskService,
    DateTime Function()? now,
  }) : this.fromStreams(
         watchMembers: houseService.watchMembers,
         watchTasks: taskService.watchTasks,
         now: now,
       );

  // Firebase baglantisi olmadan birim testi yapilabilir.
  FairnessScoreService.fromStreams({
    required Stream<List<HouseMemberModel>> Function(String houseId)
    watchMembers,
    required Stream<List<TaskModel>> Function(String houseId) watchTasks,
    DateTime Function()? now,
  }) : this._(watchMembers, watchTasks, now ?? DateTime.now);

  FairnessScoreService._(this._watchMembers, this._watchTasks, this._now);

  // ==================================================
  // 2. EV KIMLIGI DOGRULAMA
  // ==================================================

  String _validateHouseId(String houseId) {
    if (houseId.trim().isEmpty ||
        houseId != houseId.trim() ||
        houseId.contains('/') ||
        houseId == '.' ||
        houseId == '..') {
      throw const FairnessScoreServiceException('Geçersiz ev kimliği.');
    }

    return houseId;
  }

  // ==================================================
  // 3. REFERANS ZAMANINI BELIRLEME
  // ==================================================

  // Sunucu ve cihaz saati arasindaki kucuk farklari
  // gidererek yeni tamamlanan gorevlerin hesaba
  // katilmamasini engeller.
  DateTime _resolveReferenceTime({
    required DateTime deviceTime,
    required Iterable<TaskModel> tasks,
  }) {
    var referenceTime = deviceTime;

    final maximumAllowedTime = deviceTime.add(maxClockDifference);

    for (final task in tasks) {
      if (!task.isCompleted) {
        continue;
      }

      final completedAt = task.completedAt;

      if (completedAt == null) {
        continue;
      }

      if (completedAt.isAfter(maximumAllowedTime)) {
        throw const FairnessScoreServiceException(
          'Cihaz saati ile sunucu saati uyumsuz. '
          'Lütfen tarih ve saat ayarlarınızı kontrol edin.',
        );
      }

      if (completedAt.isAfter(referenceTime)) {
        referenceTime = completedAt;
      }
    }

    return referenceTime;
  }

  // ==================================================
  // 4. ADALET SKORUNU ANLIK IZLEME
  // ==================================================

  Stream<FairnessScoreResult> watchFairnessScore(String houseId) {
    final validatedId = _validateHouseId(houseId);

    late final StreamController<FairnessScoreResult> controller;

    StreamSubscription<List<HouseMemberModel>>? memberSubscription;

    StreamSubscription<List<TaskModel>>? taskSubscription;

    List<HouseMemberModel>? latestMembers;
    List<TaskModel>? latestTasks;

    Timer? weekTimer;

    var cancelled = false;
    var completedStreams = 0;

    bool getCannotEmit() {
      return cancelled || controller.isClosed;
    }

    // Hesaplama veya veri kaynagi hatalarini arayuze iletir.
    void handleError(Object error, StackTrace stackTrace) {
      if (getCannotEmit()) {
        return;
      }

      weekTimer?.cancel();

      controller.addError(error, stackTrace);

      unawaited(controller.close());
    }

    // Her iki veri kaynagi hazir oldugunda hesaplama yapar.
    void emitResult() {
      if (getCannotEmit()) {
        return;
      }

      final members = latestMembers;
      final tasks = latestTasks;

      // Bir veri kaynagi henuz yuklenmediyse
      // eksik bilgiyle hesaplama yapilmaz.
      if (members == null || tasks == null) {
        return;
      }

      try {
        final deviceTime = _now();

        final referenceTime = _resolveReferenceTime(
          deviceTime: deviceTime,
          tasks: tasks,
        );

        final result = FairnessScoreCalculator.calculate(
          houseId: validatedId,
          members: members,
          tasks: tasks,
          referenceTime: referenceTime,
        );

        controller.add(result);

        // Onceki hafta zamanlayicisi iptal edilir.
        weekTimer?.cancel();

        // Yeni hafta basladiginda Firebase verisi
        // degismese bile skor yeniden hesaplanir.
        final remainingTime = result.weekEndExclusive.difference(deviceTime);

        if (remainingTime > Duration.zero) {
          weekTimer = Timer(remainingTime, emitResult);
        }
      } catch (error, stackTrace) {
        handleError(error, stackTrace);
      }
    }

    // Her iki veri akisi tamamlandiginda cikis akisi kapanir.
    void handleDone() {
      completedStreams++;

      if (completedStreams == 2 && !getCannotEmit()) {
        weekTimer?.cancel();

        unawaited(controller.close());
      }
    }

    // ==================================================
    // 5. VERI ABONELIKLERINI BASLATMA
    // ==================================================

    void startListening() {
      try {
        memberSubscription = _watchMembers(validatedId).listen(
          (members) {
            latestMembers = List<HouseMemberModel>.unmodifiable(members);

            emitResult();
          },
          onError: handleError,
          onDone: handleDone,
          cancelOnError: true,
        );

        taskSubscription = _watchTasks(validatedId).listen(
          (tasks) {
            latestTasks = List<TaskModel>.unmodifiable(tasks);

            emitResult();
          },
          onError: handleError,
          onDone: handleDone,
          cancelOnError: true,
        );
      } catch (error, stackTrace) {
        handleError(error, stackTrace);
      }
    }

    // ==================================================
    // 6. KAYNAKLARI SERBEST BIRAKMA
    // ==================================================

    Future<void> stopListening() async {
      cancelled = true;

      weekTimer?.cancel();
      weekTimer = null;

      await memberSubscription?.cancel();
      await taskSubscription?.cancel();

      memberSubscription = null;
      taskSubscription = null;

      latestMembers = null;
      latestTasks = null;
    }

    controller = StreamController<FairnessScoreResult>(
      onListen: startListening,
      onCancel: stopListening,
    );

    return controller.stream;
  }
}

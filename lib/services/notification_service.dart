import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_notification.dart';
import '../models/task_model.dart';
import '../models/roommate_request.dart';
import '../models/roommate_message.dart';

class NotificationService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  NotificationService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // =========================================
  // 1. KULLANICI KONTROLU
  // =========================================

  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Kullanıcı oturumu bulunamadı.');
    }

    return user.uid;
  }

  // =========================================
  // 2. OKUNAN BILDIRIMLERIN KOLEKSIYONU
  // =========================================

  CollectionReference<Map<String, dynamic>> _readNotifications(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('notificationReads');
  }

  // =========================================
  // 3. OKUNAN BILDIRIMLERI ANLIK DINLEME
  // =========================================

  Stream<Set<String>> watchReadIds() {
    final uid = _requireUid();

    return _readNotifications(uid).snapshots().map(
      (snapshot) => Set<String>.unmodifiable(
        snapshot.docs.map((document) => document.id),
      ),
    );
  }

  // =========================================
  // 4. BILDIRIMI OKUNDU OLARAK ISARETLEME
  // =========================================

  Future<void> markAsRead(String notificationId) async {
    final uid = _requireUid();

    if (notificationId.trim().isEmpty ||
        notificationId.contains('/') ||
        notificationId == '.' ||
        notificationId == '..') {
      throw ArgumentError('Geçersiz bildirim kimliği.');
    }

    await _readNotifications(uid)
        .doc(notificationId)
        .set({'readAt': FieldValue.serverTimestamp()});
  }

  // Birden fazla bildirimi okundu olarak işaretler.
  Future<void> markAllAsRead(Iterable<String> notificationIds) async {
    final uid = _requireUid();

    final ids = notificationIds.toSet().toList();

    if (ids.isEmpty) return;

    // Bildirim kimliklerini doğrula.
    for (final id in ids) {
      if (id.trim().isEmpty || id.contains('/') || id == '.' || id == '..') {
        throw ArgumentError('Geçersiz bildirim kimliği.');
      }
    }

    // Firestore'a toplu yazım yap.
    const batchSize = 400;

    for (var i = 0; i < ids.length; i += batchSize) {
      final batch = _firestore.batch();

      for (final id in ids.skip(i).take(batchSize)) {
        batch.set(_readNotifications(uid).doc(id), {
          'readAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
    }
  }
  // =========================================
  // 5. GOREV BILDIRIMLERINI OLUSTURMA
  // =========================================

  static List<AppNotification> buildTaskNotifications({
    required Iterable<TaskModel> tasks,
    required String userId,
    required DateTime referenceTime,
  }) {
    final notifications = <AppNotification>[];

    for (final task in tasks) {
      // Sadece kullanıcıya atanmış bekleyen görevler.
      if (!task.isPending || task.assignedTo != userId) {
        continue;
      }

      final assignedAt = task.assignedAt;

      if (assignedAt == null || assignedAt.isAfter(referenceTime)) {
        continue;
      }

      final taskId = Uri.encodeComponent(task.id);

      final assignmentKey = '${taskId}_${assignedAt.microsecondsSinceEpoch}';

      final deadlineKey =
          '${assignmentKey}_${task.dueDate.microsecondsSinceEpoch}';

      // 1. Yeni görev ataması.
      notifications.add(
        AppNotification(
          id: 'task_assigned_$assignmentKey',
          type: AppNotificationType.taskAssigned,
          title: 'Yeni görev',
          message: '${task.title} görevi sana atandı.',
          createdAt: assignedAt,
          relatedId: task.id,
        ),
      );

      // 2. Görev gecikmişse.
      if (task.dueDate.isBefore(referenceTime)) {
        notifications.add(
          AppNotification(
            id: 'task_overdue_$deadlineKey',
            type: AppNotificationType.taskOverdue,
            title: 'Geciken görev',
            message: '${task.title} görevinin teslim tarihi geçti.',
            createdAt: assignedAt.isAfter(task.dueDate)
                ? assignedAt
                : task.dueDate,
            relatedId: task.id,
          ),
        );

        continue;
      }

      // 3. Görev tarihine 24 saatten az kaldıysa.
      final reminderTime = task.dueDate.subtract(const Duration(hours: 24));

      if (!referenceTime.isBefore(reminderTime)) {
        notifications.add(
          AppNotification(
            id: 'task_reminder_$deadlineKey',
            type: AppNotificationType.taskReminder,
            title: 'Görev hatırlatması',
            message: '${task.title} görevinin teslim tarihi yaklaşıyor.',
            createdAt: assignedAt.isAfter(reminderTime)
                ? assignedAt
                : reminderTime,
            relatedId: task.id,
          ),
        );
      }
    }

    // En yeni bildirimler en üstte gösterilir.
    notifications.sort((first, second) {
      final comparison = second.createdAt.compareTo(first.createdAt);

      if (comparison != 0) {
        return comparison;
      }

      return first.id.compareTo(second.id);
    });

    return List<AppNotification>.unmodifiable(notifications);
  }

  // =========================================
  // 6. TANISMA ISTEGI BILDIRIMLERI
  // =========================================

  static List<AppNotification> buildRequestNotifications({
    required Iterable<RoommateRequest> requests,
    required String userId,
  }) {
    final notifications = <AppNotification>[];

    for (final request in requests) {
      final requestId = Uri.encodeComponent(request.id);

      // Kullanıcıya yeni bir tanışma isteği geldiyse.
      if (request.receiverId == userId &&
          request.isPending &&
          request.createdAt != null) {
        notifications.add(
          AppNotification(
            id: 'request_received_${requestId}_${request.createdAt!.microsecondsSinceEpoch}',
            type: AppNotificationType.roommateRequest,
            title: 'Yeni tanışma isteği',
            message: '${request.senderName} seninle tanışmak istiyor.',
            createdAt: request.createdAt!,
            relatedId: request.id,
          ),
        );
      }

      // Kullanıcının gönderdiği istek kabul edildiyse.
      if (request.senderId == userId &&
          request.isAccepted &&
          request.updatedAt != null) {
        notifications.add(
          AppNotification(
            id: 'request_accepted_${requestId}_${request.updatedAt!.microsecondsSinceEpoch}',
            type: AppNotificationType.requestAccepted,
            title: 'Tanışma isteğin kabul edildi',
            message: '${request.receiverName} tanışma isteğini kabul etti.',
            createdAt: request.updatedAt!,
            relatedId: request.id,
          ),
        );
      }
    }

    return List<AppNotification>.unmodifiable(notifications);
  }
  // =========================================
  // 7. MESAJ BILDIRIMLERI
  // =========================================

  static List<AppNotification> buildMessageNotifications({
    required RoommateRequest request,
    required Iterable<RoommateMessage> messages,
    required String userId,
  }) {
    final notifications = <AppNotification>[];

    // Sadece kabul edilmiş tanışma istekleri.
    if (!request.isAccepted) {
      return notifications;
    }

    // Kullanıcı konuşmanın katılımcısı mı?
    if (request.senderId != userId && request.receiverId != userId) {
      return notifications;
    }

    // Karşı tarafın kimliğini belirle.
    final otherUserId = request.senderId == userId
        ? request.receiverId
        : request.senderId;

    // Karşı tarafın adını belirle.
    final otherUserName = request.senderId == userId
        ? request.receiverName
        : request.senderName;

    for (final message in messages) {
      // Kendi mesajlarımız veya yabancı mesajlar
      // bildirim oluşturmaz.
      if (message.senderId != otherUserId) {
        continue;
      }

      if (message.createdAt == null) {
        continue;
      }

      final requestId = Uri.encodeComponent(request.id);
      final messageId = Uri.encodeComponent(message.id);

      notifications.add(
        AppNotification(
          id: 'message_$requestId:$messageId',
          type: AppNotificationType.newMessage,
          title: 'Yeni mesaj',
          message: '$otherUserName sana yeni bir mesaj gönderdi.',
          createdAt: message.createdAt!,
          relatedId: request.id,
        ),
      );
    }

    return List<AppNotification>.unmodifiable(notifications);
  }
  // =========================================
  // 8. BILDIRIMLERI BIRLESTIRME VE SIRALAMA
  // =========================================

  static List<AppNotification> mergeNotifications({
    required List<AppNotification> taskNotifications,
    required List<AppNotification> requestNotifications,
    required List<AppNotification> messageNotifications,
  }) {
    final uniqueNotifications = <String, AppNotification>{};

    final allNotifications = [
      ...taskNotifications,
      ...requestNotifications,
      ...messageNotifications,
    ];

    // Aynı bildirimin tekrar gösterilmesini engelle.
    for (final notification in allNotifications) {
      uniqueNotifications[notification.id] = notification;
    }

    final notifications = uniqueNotifications.values.toList();

    // En yeni bildirim en üstte.
    notifications.sort((first, second) {
      final comparison = second.createdAt.compareTo(first.createdAt);

      if (comparison != 0) {
        return comparison;
      }

      return first.id.compareTo(second.id);
    });

    return List<AppNotification>.unmodifiable(notifications);
  }
}

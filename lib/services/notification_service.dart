import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../algorithms/bill_reminder.dart';
import '../models/app_notification.dart';
import '../models/task_model.dart';
import '../models/roommate_request.dart';
import '../models/roommate_message.dart';
import '../models/upcoming_bill_model.dart';
import '../algorithms/expense_reminder.dart';
import '../models/expense_model.dart';

class NotificationService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  NotificationService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Kullanıcı oturumu bulunamadı.');
    }

    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> _readNotifications(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('notificationReads');
  }

  // Okunmuş bildirimleri anlık takip eder.
  Stream<Set<String>> watchReadIds() {
    final uid = _requireUid();

    return _readNotifications(uid).snapshots().map(
      (snapshot) => Set<String>.unmodifiable(
        snapshot.docs.map((document) => document.id),
      ),
    );
  }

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

  Future<void> markAllAsRead(Iterable<String> notificationIds) async {
    final uid = _requireUid();

    final ids = notificationIds.toSet().toList();

    if (ids.isEmpty) return;

    for (final id in ids) {
      if (id.trim().isEmpty || id.contains('/') || id == '.' || id == '..') {
        throw ArgumentError('Geçersiz bildirim kimliği.');
      }
    }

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

  // Görev bildirimlerini oluşturur.
  static List<AppNotification> buildTaskNotifications({
    required Iterable<TaskModel> tasks,
    required String userId,
    required DateTime referenceTime,
  }) {
    final notifications = <AppNotification>[];

    for (final task in tasks) {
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

    notifications.sort((first, second) {
      final comparison = second.createdAt.compareTo(first.createdAt);

      if (comparison != 0) {
        return comparison;
      }

      return first.id.compareTo(second.id);
    });

    return List<AppNotification>.unmodifiable(notifications);
  }

  // Tanışma isteği bildirimlerini oluşturur.
  static List<AppNotification> buildRequestNotifications({
    required Iterable<RoommateRequest> requests,
    required String userId,
  }) {
    final notifications = <AppNotification>[];

    for (final request in requests) {
      final requestId = Uri.encodeComponent(request.id);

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

  // Mesaj bildirimlerini oluşturur.
  static List<AppNotification> buildMessageNotifications({
    required RoommateRequest request,
    required Iterable<RoommateMessage> messages,
    required String userId,
  }) {
    final notifications = <AppNotification>[];

    if (!request.isAccepted) {
      return notifications;
    }

    if (request.senderId != userId && request.receiverId != userId) {
      return notifications;
    }

    final otherUserId = request.senderId == userId
        ? request.receiverId
        : request.senderId;

    final otherUserName = request.senderId == userId
        ? request.receiverName
        : request.senderName;

    for (final message in messages) {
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

  // Bekleyen faturaların hatırlatma bildirimlerini oluşturur.
  static List<AppNotification> buildBillNotifications({
    required Iterable<UpcomingBillModel> bills,
    required String userId,
    required DateTime referenceTime,
  }) {
    final reminders = BillReminderCalculator.generate(
      currentUserId: userId,
      bills: bills,
      now: referenceTime,
    );

    final notifications = reminders.map((reminder) {
      final createdAt = reminder.bill.createdAt.isAfter(reminder.triggeredAt)
          ? reminder.bill.createdAt
          : reminder.triggeredAt;

      return AppNotification(
        id: reminder.id,
        type: AppNotificationType.billReminder,
        title: reminder.title,
        message: reminder.message,
        createdAt: createdAt,
        relatedId: reminder.bill.id,
      );
    });

    return List<AppNotification>.unmodifiable(notifications);
  }

  static List<AppNotification> buildExpenseNotifications({
    required Iterable<ExpenseModel> expenses,
    required String userId,
    required DateTime referenceTime,
  }) {
    final reminders = ExpenseReminderCalculator.generate(
      currentUserId: userId,
      expenses: expenses,
      now: referenceTime,
    );

    final notifications = reminders.map((reminder) {
      return AppNotification(
        id: reminder.id,
        type: AppNotificationType.billReminder,
        title: reminder.title,
        message: reminder.message,
        createdAt: reminder.triggeredAt,
        relatedId: reminder.expense.id,
      );
    });

    return List<AppNotification>.unmodifiable(notifications);
  }

  // Bütün bildirimleri birleştirir ve sıralar.
  static List<AppNotification> mergeNotifications({
    required List<AppNotification> taskNotifications,
    required List<AppNotification> requestNotifications,
    required List<AppNotification> messageNotifications,
    List<AppNotification> billNotifications = const [],
    List<AppNotification> expenseNotifications = const [],
  }) {
    final uniqueNotifications = <String, AppNotification>{};

    final allNotifications = [
      ...taskNotifications,
      ...requestNotifications,
      ...messageNotifications,
      ...billNotifications,
      ...expenseNotifications,
    ];

    for (final notification in allNotifications) {
      uniqueNotifications[notification.id] = notification;
    }

    final notifications = uniqueNotifications.values.toList();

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

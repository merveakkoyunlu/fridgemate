import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/app_notification.dart';
import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/models/upcoming_bill_model.dart';
import 'package:fridgemate/services/notification_service.dart';

UpcomingBillModel createBill() {
  return UpcomingBillModel(
    id: 'bill001',
    houseId: 'house001',
    title: 'Elektrik faturası',
    billType: BillType.electricity,
    amountKurus: 75000,
    participantIds: const ['userA', 'userB'],
    dueDate: DateTime(2026, 12, 20),
    createdBy: 'userA',
    createdAt: DateTime.utc(2026, 12, 1),
    updatedAt: DateTime.utc(2026, 12, 1),
  );
}

List<AppNotification> createNotifications() {
  return NotificationService.buildBillNotifications(
    bills: [createBill()],
    userId: 'userA',
    referenceTime: DateTime(2026, 12, 18),
  );
}

void main() {
  group('Fatura bildirimi entegrasyonu', () {
    test('Fatura AppNotification modeline donusturulur', () {
      final notifications = createNotifications();

      expect(notifications, hasLength(1));

      final notification = notifications.single;

      expect(notification.type, AppNotificationType.billReminder);

      expect(notification.title, 'Fatura ödeme tarihi yaklaşıyor');

      expect(notification.message, 'Elektrik faturası: 2 gün kaldı.');

      expect(notification.relatedId, 'bill001');
    });

    test('Katilimci olmayan uye bildirim almaz', () {
      final notifications = NotificationService.buildBillNotifications(
        bills: [createBill()],
        userId: 'userC',
        referenceTime: DateTime(2026, 12, 18),
      );

      expect(notifications, isEmpty);
    });

    test('Odenen fatura listeden kalktiginda bildirim kalkar', () {
      final notifications = NotificationService.buildBillNotifications(
        bills: [],
        userId: 'userA',
        referenceTime: DateTime(2026, 12, 18),
      );

      expect(notifications, isEmpty);
    });

    test('Fatura ve gorev bildirimleri birlestirilir', () {
      final billNotifications = createNotifications();

      final taskNotification = AppNotification(
        id: 'task001',
        type: AppNotificationType.taskAssigned,
        title: 'Yeni görev',
        message: 'Temizlik görevi atandı.',
        createdAt: DateTime(2026, 12, 18),
      );

      final merged = NotificationService.mergeNotifications(
        taskNotifications: [taskNotification],
        requestNotifications: [],
        messageNotifications: [],
        billNotifications: billNotifications,
      );

      expect(merged, hasLength(2));

      expect(merged.first.type, AppNotificationType.taskAssigned);

      expect(merged.last.type, AppNotificationType.billReminder);
    });

    test('Ayni fatura bildirimi iki kez gosterilmez', () {
      final notifications = createNotifications();

      final merged = NotificationService.mergeNotifications(
        taskNotifications: [],
        requestNotifications: [],
        messageNotifications: [],
        billNotifications: [...notifications, ...notifications],
      );

      expect(merged, hasLength(1));
    });

    test('Eski bildirim birlestirme cagrilari korunur', () {
      final merged = NotificationService.mergeNotifications(
        taskNotifications: [],
        requestNotifications: [],
        messageNotifications: [],
      );

      expect(merged, isEmpty);
    });
  });
}

import '../models/upcoming_bill_model.dart';

class BillReminder {
  final String id;
  final UpcomingBillModel bill;
  final UpcomingBillStatus status;
  final String title;
  final String message;
  final DateTime triggeredAt;

  const BillReminder({
    required this.id,
    required this.bill,
    required this.status,
    required this.title,
    required this.message,
    required this.triggeredAt,
  });
}

class BillReminderCalculator {
  // Kullanıcıya ait bekleyen fatura hatırlatmalarını oluşturur.
  static List<BillReminder> generate({
    required String currentUserId,
    required Iterable<UpcomingBillModel> bills,
    required DateTime now,
  }) {
    if (currentUserId.trim().isEmpty) {
      throw const FormatException('Kullanıcı kimliği boş olamaz.');
    }

    final reminders = <BillReminder>[];
    final reminderIds = <String>{};

    for (final bill in bills) {
      if (!bill.isParticipant(currentUserId)) {
        continue;
      }

      final status = bill.statusAt(now);

      if (status == UpcomingBillStatus.upcoming) {
        continue;
      }

      final title = switch (status) {
        UpcomingBillStatus.dueSoon => 'Fatura ödeme tarihi yaklaşıyor',
        UpcomingBillStatus.dueToday => 'Bugün son ödeme günü',
        UpcomingBillStatus.overdue => 'Gecikmiş fatura',
        UpcomingBillStatus.upcoming => 'Yaklaşan fatura',
      };

      final message = '${bill.title}: ${bill.statusLabelAt(now)}.';

      final reminderId = _createId(bill, status);

      if (!reminderIds.add(reminderId)) {
        continue;
      }

      reminders.add(
        BillReminder(
          id: reminderId,
          bill: bill,
          status: status,
          title: title,
          message: message,
          triggeredAt: _triggerDate(bill, status),
        ),
      );
    }

    reminders.sort((first, second) {
      final comparison = first.bill.dueDate.compareTo(second.bill.dueDate);

      return comparison != 0 ? comparison : first.id.compareTo(second.id);
    });

    return List<BillReminder>.unmodifiable(reminders);
  }

  // Her fatura ve hatırlatma aşaması için sabit kimlik üretir.
  static String _createId(UpcomingBillModel bill, UpcomingBillStatus status) {
    final date = bill.dueDate;

    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return [
      'bill',
      Uri.encodeComponent(bill.houseId),
      Uri.encodeComponent(bill.id),
      '$year-$month-$day',
      status.name,
    ].join(':');
  }

  static DateTime _triggerDate(
    UpcomingBillModel bill,
    UpcomingBillStatus status,
  ) {
    final date = bill.dueDate;

    final offset = switch (status) {
      UpcomingBillStatus.dueSoon => -UpcomingBillModel.reminderDays,
      UpcomingBillStatus.dueToday => 0,
      UpcomingBillStatus.overdue => 1,
      UpcomingBillStatus.upcoming => 0,
    };

    return DateTime(date.year, date.month, date.day + offset);
  }
}

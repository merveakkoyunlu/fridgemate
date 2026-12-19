import '../models/expense_model.dart';

enum ExpenseReminderStatus { dueSoon, dueToday, overdue }

class ExpenseReminder {
  final String id;
  final ExpenseModel expense;
  final ExpenseReminderStatus status;
  final String title;
  final String message;
  final DateTime triggeredAt;

  const ExpenseReminder({
    required this.id,
    required this.expense,
    required this.status,
    required this.title,
    required this.message,
    required this.triggeredAt,
  });
}

class ExpenseReminderCalculator {
  static const int reminderDays = 3;

  static List<ExpenseReminder> generate({
    required String currentUserId,
    required Iterable<ExpenseModel> expenses,
    required DateTime now,
  }) {
    if (currentUserId.trim().isEmpty) {
      throw const FormatException('Kullanıcı kimliği boş olamaz.');
    }

    final reminders = <ExpenseReminder>[];
    final reminderIds = <String>{};

    final localNow = now.toLocal();

    final today = DateTime.utc(localNow.year, localNow.month, localNow.day);

    for (final expense in expenses) {
      if (!expense.isParticipant(currentUserId)) {
        continue;
      }

      if (expense.dueDate == null) {
        continue;
      }

      if (expense.id.startsWith('bill_')) {
        continue;
      }

      final localDueDate = expense.dueDate!.toLocal();

      final dueDate = DateTime.utc(
        localDueDate.year,
        localDueDate.month,
        localDueDate.day,
      );

      final days = dueDate.difference(today).inDays;

      if (days > reminderDays) {
        continue;
      }

      final status = days < 0
          ? ExpenseReminderStatus.overdue
          : days == 0
          ? ExpenseReminderStatus.dueToday
          : ExpenseReminderStatus.dueSoon;

      final title = switch (status) {
        ExpenseReminderStatus.dueSoon => 'Gider ödeme tarihi yaklaşıyor',
        ExpenseReminderStatus.dueToday => 'Bugün son ödeme günü',
        ExpenseReminderStatus.overdue => 'Giderin son ödeme tarihi geçti',
      };

      final message = switch (status) {
        ExpenseReminderStatus.dueSoon =>
          '${expense.title}: Son ödeme tarihine $days gün kaldı.',
        ExpenseReminderStatus.dueToday =>
          '${expense.title}: Son ödeme tarihi bugün.',
        ExpenseReminderStatus.overdue =>
          '${expense.title}: Son ödeme tarihi ${days.abs()} gün önce geçti.',
      };

      final year = dueDate.year.toString().padLeft(4, '0');
      final month = dueDate.month.toString().padLeft(2, '0');
      final day = dueDate.day.toString().padLeft(2, '0');

      final reminderId = [
        'expense',
        Uri.encodeComponent(expense.houseId),
        Uri.encodeComponent(expense.id),
        '$year-$month-$day',
        status.name,
      ].join(':');

      if (!reminderIds.add(reminderId)) {
        continue;
      }

      final offset = switch (status) {
        ExpenseReminderStatus.dueSoon => -reminderDays,
        ExpenseReminderStatus.dueToday => 0,
        ExpenseReminderStatus.overdue => 1,
      };

      final triggerDate = DateTime(
        dueDate.year,
        dueDate.month,
        dueDate.day + offset,
      );

      final triggeredAt = expense.createdAt.isAfter(triggerDate)
          ? expense.createdAt
          : triggerDate;

      reminders.add(
        ExpenseReminder(
          id: reminderId,
          expense: expense,
          status: status,
          title: title,
          message: message,
          triggeredAt: triggeredAt,
        ),
      );
    }

    reminders.sort((first, second) {
      final comparison = second.triggeredAt.compareTo(first.triggeredAt);

      return comparison != 0 ? comparison : first.id.compareTo(second.id);
    });

    return List<ExpenseReminder>.unmodifiable(reminders);
  }
}

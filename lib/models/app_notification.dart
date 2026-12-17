// Uygulamada desteklenen bildirim türleri.
enum AppNotificationType {
  roommateRequest,
  requestAccepted,
  newMessage,
  taskAssigned,
  taskReminder,
  taskOverdue,
  billReminder,
}

// Tek bir bildirimin bilgilerini tutar.
class AppNotification {
  final String id;
  final AppNotificationType type;
  final String title;
  final String message;
  final DateTime createdAt;

  // Bildirimin ilişkili olduğu kaydın kimliği.
  final String? relatedId;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    this.relatedId,
  });
}

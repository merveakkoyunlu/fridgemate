import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/app_notification.dart';
import '../../services/notification_feed.dart';
import '../expenses/expenses_screen.dart';
import '../roommate/roommate_chat_screen.dart';
import '../roommate/roommate_requests_screen.dart';
import '../tasks/tasks_screen.dart';

class NotificationScreen extends StatefulWidget {
  final NotificationFeed feed;

  const NotificationScreen({super.key, required this.feed});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool _isSaving = false;

  // Bildirim türüne göre simge seçer.
  IconData _getIcon(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.roommateRequest:
        return Icons.person_add_outlined;

      case AppNotificationType.requestAccepted:
        return Icons.check_circle_outline;

      case AppNotificationType.newMessage:
        return Icons.message_outlined;

      case AppNotificationType.taskAssigned:
        return Icons.assignment_outlined;

      case AppNotificationType.taskReminder:
        return Icons.schedule;

      case AppNotificationType.taskOverdue:
        return Icons.warning_amber_rounded;

      case AppNotificationType.billReminder:
        return Icons.receipt_long;
    }
  }

  // Bildirim türüne göre renk seçer.
  Color _getColor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.taskOverdue:
        return Colors.red;

      case AppNotificationType.taskReminder:
      case AppNotificationType.billReminder:
        return Colors.orange;

      case AppNotificationType.requestAccepted:
        return Colors.green;

      default:
        return AppColors.primary;
    }
  }

  // Bildirimin tarihini düzenler.
  String _formatDate(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$day.$month.${local.year} • $hour:$minute';
  }

  // Okundu işaretleme işlemlerini yönetir.
  Future<void> _save(Future<void> Function() action) async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      await action();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bildirim güncellenemedi. Tekrar deneyiniz.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Bildirimin türüne göre ilgili ekranı açar.
  Future<void> _openNotification(AppNotification notification) async {
    if (_isSaving) return;

    if (widget.feed.readStateAvailable &&
        !widget.feed.isRead(notification.id)) {
      await _save(() => widget.feed.markAsRead(notification.id));
    }

    if (!mounted) return;

    Widget destination;

    switch (notification.type) {
      case AppNotificationType.roommateRequest:
        destination = const RoommateRequestsScreen();
        break;

      case AppNotificationType.requestAccepted:
      case AppNotificationType.newMessage:
        final requestId = notification.relatedId;

        final request = requestId == null
            ? null
            : widget.feed.findRequest(requestId);

        if (request != null) {
          destination = RoommateChatScreen(request: request);
        } else {
          destination = const RoommateRequestsScreen();
        }

        break;

      case AppNotificationType.taskAssigned:
      case AppNotificationType.taskReminder:
      case AppNotificationType.taskOverdue:
        destination = const TasksScreen();
        break;

      case AppNotificationType.billReminder:
        destination = const ExpensesScreen();
        break;
    }

    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => destination));
  }

  // Tek bir bildirim kartını oluşturur.
  Widget _buildNotificationCard(AppNotification notification) {
    final feed = widget.feed;

    final isRead = feed.isRead(notification.id);
    final color = _getColor(notification.type);

    return Card(
      color: feed.readStateAvailable && !isRead
          ? AppColors.lightLavender
          : null,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: AppColors.softLavender,
          child: Icon(_getIcon(notification.type), color: color),
        ),
        title: Text(
          notification.title,
          style: TextStyle(
            fontWeight: !feed.readStateAvailable || isRead
                ? FontWeight.w500
                : FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Text(notification.message),
            const SizedBox(height: 8),
            Text(
              _formatDate(notification.createdAt),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        trailing: feed.readStateAvailable && !isRead
            ? const Icon(Icons.circle, size: 10, color: AppColors.primary)
            : null,
        onTap: _isSaving ? null : () => _openNotification(notification),
      ),
    );
  }

  // Bildirim bulunmadığında gösterilecek ekran.
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.notifications_none,
              size: 76,
              color: AppColors.primary,
            ),
            const SizedBox(height: 20),
            Text(
              'Henüz bildirimin yok',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Yeni görevlerin, mesajların, tanışma '
              'isteklerin ve fatura hatırlatmaların '
              'burada görünecek.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.feed,
      builder: (context, child) {
        final feed = widget.feed;
        final notifications = feed.notifications;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Bildirimler'),
            actions: [
              IconButton(
                tooltip: 'Tümünü okundu işaretle',
                icon: const Icon(Icons.done_all),
                onPressed:
                    _isSaving ||
                        feed.isLoading ||
                        !feed.readStateAvailable ||
                        feed.unreadCount == 0
                    ? null
                    : () => _save(feed.markAllAsRead),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_isSaving || feed.isLoading)
                  const LinearProgressIndicator(),
                if (feed.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      feed.errorMessage!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (feed.readStateAvailable)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Text(
                      '${feed.unreadCount} okunmamış bildirim',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                Expanded(
                  child: notifications.isEmpty
                      ? feed.isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : feed.errorMessage != null
                            ? const Center(
                                child: Text('Bildirimler alınamadı.'),
                              )
                            : _buildEmptyState()
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: notifications.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            return _buildNotificationCard(notifications[index]);
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

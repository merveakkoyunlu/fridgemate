import 'package:material_ui/material_ui.dart';

import '../../models/task_model.dart';

// Gorev kartinda kullanilabilecek menu islemleri.
enum _TaskCardAction { edit, assign, delete }

class TaskCard extends StatelessWidget {
  final TaskModel task;

  // Oturum acmis kullanici ve yetki bilgileri.
  final String currentUserId;
  final bool isHouseOwner;

  // Gorevin atandigi uyenin gorunen adi.
  final String? assignedMemberName;

  // Islem devam ederken tekrar islem yapilmasini engeller.
  final bool isBusy;

  // Gorev islemleri.
  final VoidCallback? onEdit;
  final VoidCallback? onAssign;
  final VoidCallback? onSmartAssign;
  final VoidCallback? onDelete;
  final VoidCallback? onComplete;

  const TaskCard({
    super.key,
    required this.task,
    required this.currentUserId,
    required this.isHouseOwner,
    this.assignedMemberName,
    this.isBusy = false,
    this.onEdit,
    this.onAssign,
    this.onSmartAssign,
    this.onDelete,
    this.onComplete,
  });

  // ==================================================
  // 1. YETKI KONTROLLERI
  // ==================================================

  // Yalnizca bekleyen gorevler yonetilebilir.
  // Ev yoneticisi veya gorevi olusturan kisi yetkilidir.
  bool get _canManage =>
      task.isPending && (isHouseOwner || task.isCreatedBy(currentUserId));

  // Gorevi yalnizca atandigi kullanici tamamlayabilir.
  bool get _canComplete =>
      task.isPending && task.isAssignedTo(currentUserId) && onComplete != null;

  // Akilli atama yalnizca atanmamis, bekleyen ve
  // son teslim tarihi gecmemis gorevlerde kullanilir.
  bool get _canSmartAssign =>
      _canManage &&
      task.isUnassigned &&
      task.dueDate.isAfter(DateTime.now()) &&
      onSmartAssign != null;
  bool get _hasMenuActions =>
      _canManage && (onEdit != null || onAssign != null || onDelete != null);

  // ==================================================
  // 2. GOSTERIM YARDIMCILARI
  // ==================================================

  String get _assigneeLabel {
    if (task.isUnassigned) {
      return 'Atanmamış';
    }

    final name = assignedMemberName?.trim();

    if (task.isAssignedTo(currentUserId)) {
      if (name == null || name.isEmpty) {
        return 'Siz';
      }

      return '$name (Siz)';
    }

    if (name == null || name.isEmpty) {
      return 'Ev üyesi';
    }

    return name;
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();

    const months = [
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık',
    ];

    final day = localDate.day;
    final month = months[localDate.month - 1];
    final year = localDate.year;

    final hour = localDate.hour.toString().padLeft(2, '0');

    final minute = localDate.minute.toString().padLeft(2, '0');

    return '$day $month $year, $hour:$minute';
  }

  // ==================================================
  // 3. GOREV DURUMU
  // ==================================================

  String _statusLabel(bool isOverdue) {
    if (task.isCompleted) {
      return 'Tamamlandı';
    }

    if (isOverdue) {
      return 'Gecikmiş';
    }

    if (task.isUnassigned) {
      return 'Atanmamış';
    }

    return 'Bekliyor';
  }

  IconData _statusIcon(bool isOverdue) {
    if (task.isCompleted) {
      return Icons.check_circle_outline;
    }

    if (isOverdue) {
      return Icons.warning_amber_rounded;
    }

    if (task.isUnassigned) {
      return Icons.person_add_outlined;
    }

    return Icons.radio_button_unchecked;
  }

  Color _statusColor(ColorScheme colors, bool isOverdue) {
    if (task.isCompleted) {
      return const Color(0xFF287A50);
    }

    if (isOverdue) {
      return colors.error;
    }

    if (task.isUnassigned) {
      return colors.onSurfaceVariant;
    }

    return colors.primary;
  }

  // ==================================================
  // 4. GOREV ISLEMLERI MENUSU
  // ==================================================

  void _handleMenuAction(_TaskCardAction action) {
    if (isBusy || !_canManage) {
      return;
    }

    switch (action) {
      case _TaskCardAction.edit:
        onEdit?.call();
        break;

      case _TaskCardAction.assign:
        onAssign?.call();
        break;

      case _TaskCardAction.delete:
        onDelete?.call();
        break;
    }
  }

  Widget _buildMenu(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return PopupMenuButton<_TaskCardAction>(
      tooltip: 'Görev işlemleri',
      enabled: !isBusy,
      icon: const Icon(Icons.more_vert),
      onSelected: _handleMenuAction,
      itemBuilder: (context) {
        return [
          if (onEdit != null)
            const PopupMenuItem(
              value: _TaskCardAction.edit,
              child: Row(
                children: [
                  Icon(Icons.edit_outlined),
                  SizedBox(width: 12),
                  Text('Düzenle'),
                ],
              ),
            ),

          if (onAssign != null)
            PopupMenuItem(
              value: _TaskCardAction.assign,
              child: Row(
                children: [
                  const Icon(Icons.person_add_outlined),
                  const SizedBox(width: 12),
                  Text(task.isAssigned ? 'Atamayı yönet' : 'Görev ata'),
                ],
              ),
            ),

          if (onDelete != null)
            PopupMenuItem(
              value: _TaskCardAction.delete,
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: colors.error),
                  const SizedBox(width: 12),
                  Text('Sil', style: TextStyle(color: colors.error)),
                ],
              ),
            ),
        ];
      },
    );
  }

  // ==================================================
  // 5. BILGI SATIRI
  // ==================================================

  Widget _buildInfoRow({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    Color? color,
  }) {
    final theme = Theme.of(context);

    final effectiveColor = color ?? theme.colorScheme.onSurfaceVariant;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: effectiveColor),

        const SizedBox(width: 10),

        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: value),
              ],
            ),
            style: theme.textTheme.bodyMedium?.copyWith(color: effectiveColor),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // 6. ETIKET TASARIMI
  // ==================================================

  Widget _buildLabel({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color foregroundColor,
    required Color backgroundColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foregroundColor),

          const SizedBox(width: 6),

          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: foregroundColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 7. GOREV KARTI ARAYUZU
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isOverdue = task.isOverdue;

    final statusColor = _statusColor(colors, isOverdue);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Gorev basligi ve islem menusu.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _statusIcon(isOverdue),
                    color: statusColor,
                    size: 24,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      task.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        color: task.isCompleted
                            ? colors.onSurfaceVariant
                            : colors.onSurface,
                      ),
                    ),
                  ),
                ),

                if (_hasMenuActions) _buildMenu(context),
              ],
            ),

            // Gorev aciklamasi.
            if (task.description.isNotEmpty) ...[
              const SizedBox(height: 12),

              Text(
                task.description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Gorev durumu ve zorluk agirligi.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildLabel(
                  context: context,
                  icon: _statusIcon(isOverdue),
                  label: _statusLabel(isOverdue),
                  foregroundColor: statusColor,
                  backgroundColor: statusColor.withValues(alpha: 0.10),
                ),

                _buildLabel(
                  context: context,
                  icon: Icons.bar_chart_rounded,
                  label: '${task.weight} / 5 · ${task.weightLabel}',
                  foregroundColor: colors.primary,
                  backgroundColor: colors.primary.withValues(alpha: 0.10),
                ),
              ],
            ),

            const SizedBox(height: 14),

            const Divider(),

            const SizedBox(height: 10),

            // Gorev sorumlusu.
            _buildInfoRow(
              context: context,
              icon: Icons.person_outline,
              label: 'Sorumlu',
              value: _assigneeLabel,
            ),

            const SizedBox(height: 10),

            // Son teslim tarihi.
            _buildInfoRow(
              context: context,
              icon: Icons.calendar_today_outlined,
              label: 'Son tarih',
              value: _formatDate(task.dueDate),
              color: isOverdue ? colors.error : null,
            ),

            // Tamamlanan gorevlerde tamamlanma tarihi.
            if (task.isCompleted && task.completedAt != null) ...[
              const SizedBox(height: 10),

              _buildInfoRow(
                context: context,
                icon: Icons.task_alt,
                label: 'Tamamlanma',
                value: _formatDate(task.completedAt!),
                color: statusColor,
              ),
            ],

            // Akilli gorev atama butonu.
            if (_canSmartAssign) ...[
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: ValueKey('smart-assign-${task.id}'),
                  onPressed: isBusy ? null : onSmartAssign,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Akıllı Ata'),
                ),
              ),
            ],
            // Yalnizca gorevin atandigi kullaniciya
            // tamamlama butonu gosterilir.
            if (_canComplete) ...[
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isBusy ? null : onComplete,
                  icon: isBusy
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.primary,
                          ),
                        )
                      : const Icon(Icons.check),
                  label: Text(isBusy ? 'İşlem yapılıyor...' : 'Tamamla'),
                ),
              ),
            ] else if (isBusy) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}

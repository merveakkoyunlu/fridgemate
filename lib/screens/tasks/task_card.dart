
import 'package:material_ui/material_ui.dart';
import '../../models/task_model.dart';

enum _TaskCardAction { edit, assign, delete }

class TaskCard extends StatefulWidget {
  final TaskModel task;
  final String currentUserId;
  final bool isHouseOwner;
  final String? assignedMemberName;
  final String? createdByName;
  final String? completedByName;
  final bool isBusy;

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
    this.createdByName,
    this.completedByName,
    this.isBusy = false,
    this.onEdit,
    this.onAssign,
    this.onSmartAssign,
    this.onDelete,
    this.onComplete,
  });

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  bool _expanded = false;

  bool get _canManage =>
      widget.task.isPending &&
          (widget.isHouseOwner ||
              widget.task.isCreatedBy(widget.currentUserId));

  bool get _canComplete =>
      widget.task.isPending &&
          widget.task.isAssignedTo(widget.currentUserId) &&
          widget.onComplete != null;

  bool get _canSmartAssign =>
      _canManage &&
          widget.task.isUnassigned &&
          widget.task.dueDate.isAfter(DateTime.now()) &&
          widget.onSmartAssign != null;

  bool get _hasMenuActions =>
      _canManage &&
          (widget.onEdit != null ||
              widget.onAssign != null ||
              widget.onDelete != null);

  String get _assigneeLabel {
    if (widget.task.isUnassigned) return 'Atanmamış';

    if (widget.task.isAssignedTo(widget.currentUserId)) {
      return widget.assignedMemberName?.isNotEmpty == true
          ? '${widget.assignedMemberName} (Siz)'
          : 'Siz';
    }

    return widget.assignedMemberName ?? 'Ev üyesi';
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Belirtilmemiş';

    final d = date.toLocal();

    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final hour = d.hour.toString().padLeft(2, '0');
    final minute = d.minute.toString().padLeft(2, '0');

    return '$day.$month.${d.year} · $hour:$minute';
  }

  Color _statusColor(ColorScheme colors) {
    if (widget.task.isCompleted) {
      return const Color(0xFF287A50);
    }

    if (widget.task.isOverdue) return colors.error;

    if (widget.task.isUnassigned) {
      return colors.onSurfaceVariant;
    }

    return colors.primary;
  }

  String get _statusLabel {
    if (widget.task.isCompleted) return 'Tamamlandı';
    if (widget.task.isOverdue) return 'Gecikmiş';
    if (widget.task.isUnassigned) return 'Atanmamış';
    return 'Bekliyor';
  }

  IconData get _statusIcon {
    if (widget.task.isCompleted) return Icons.check_circle_outline;
    if (widget.task.isOverdue) return Icons.warning_amber_rounded;
    if (widget.task.isUnassigned) return Icons.person_add_outlined;
    return Icons.radio_button_unchecked;
  }

  void _handleMenu(_TaskCardAction action) {
    if (widget.isBusy || !_canManage) return;

    switch (action) {
      case _TaskCardAction.edit:
        widget.onEdit?.call();
        break;
      case _TaskCardAction.assign:
        widget.onAssign?.call();
        break;
      case _TaskCardAction.delete:
        widget.onDelete?.call();
        break;
    }
  }

  Widget _buildMenu(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return PopupMenuButton<_TaskCardAction>(
      enabled: !widget.isBusy,
      tooltip: 'Görev işlemleri',
      icon: const Icon(Icons.more_vert, size: 21),
      onSelected: _handleMenu,
      itemBuilder: (context) => [
        if (widget.onEdit != null)
          const PopupMenuItem(
            value: _TaskCardAction.edit,
            child: Text('Düzenle'),
          ),
        if (widget.onAssign != null)
          PopupMenuItem(
            value: _TaskCardAction.assign,
            child: Text(
              widget.task.isAssigned ? 'Atamayı yönet' : 'Görev ata',
            ),
          ),
        if (widget.onDelete != null)
          PopupMenuItem(
            value: _TaskCardAction.delete,
            child: Text(
              'Sil',
              style: TextStyle(color: colors.error),
            ),
          ),
      ],
    );
  }

  Widget _buildTag({
    required String text,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactInfo({
    required IconData icon,
    required String text,
    Color? color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 15,
          color: color ?? Colors.blueGrey,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: color ?? Colors.blueGrey,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    Color? color,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: color ?? theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodySmall?.copyWith(
                color: color ?? theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedDetails() {
    final task = widget.task;
    final statusColor = _statusColor(
      Theme.of(context).colorScheme,
    );

    final creatorName =
        widget.createdByName ??
            (task.createdBy == widget.currentUserId
                ? 'Siz'
                : 'Ev üyesi');

    final completerName =
        widget.completedByName ??
            (task.completedBy == widget.currentUserId
                ? 'Siz'
                : 'Ev üyesi');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 20),

        _buildDetailRow(
          icon: Icons.person_outline,
          label: 'Görevi oluşturan',
          value: creatorName,
        ),

        _buildDetailRow(
          icon: Icons.calendar_today_outlined,
          label: 'Oluşturulma zamanı',
          value: _formatDate(task.createdAt),
        ),

        _buildDetailRow(
          icon: Icons.person_outline,
          label: 'Görevli',
          value: _assigneeLabel,
        ),

        _buildDetailRow(
          icon: Icons.calendar_month_outlined,
          label: 'Atanma zamanı',
          value: _formatDate(task.assignedAt),
        ),

        if (task.isCompleted) ...[
          _buildDetailRow(
            icon: Icons.person_outline,
            label: 'Tamamlayan kişi',
            value: completerName,
            color: statusColor,
          ),
          _buildDetailRow(
            icon: Icons.task_alt,
            label: 'Tamamlanma zamanı',
            value: _formatDate(task.completedAt),
            color: statusColor,
          ),
        ],

        if (_canSmartAssign) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: widget.isBusy
                  ? null
                  : widget.onSmartAssign,
              icon: const Icon(Icons.auto_awesome, size: 18),
              label: const Text('Akıllı Ata'),
            ),
          ),
        ],

        if (_canComplete) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: widget.isBusy
                  ? null
                  : widget.onComplete,
              icon: widget.isBusy
                  ? const SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
                  : const Icon(Icons.check),
              label: Text(
                widget.isBusy
                    ? 'İşlem yapılıyor...'
                    : 'Tamamla',
              ),
            ),
          ),
        ],

        if (widget.isBusy && !_canComplete) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColor = _statusColor(colors);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          setState(() {
            _expanded = !_expanded;
          });
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 11,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _statusIcon,
                      color: statusColor,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 9),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            decoration: widget.task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        if (widget.task.description.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            widget.task.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (_hasMenuActions) _buildMenu(context),

                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 19,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),

              const SizedBox(height: 9),

              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _buildTag(
                    text: _statusLabel,
                    color: statusColor,
                    icon: _statusIcon,
                  ),
                  _buildTag(
                    text: '${widget.task.weight} / 5 · ${widget.task.weightLabel}',
                    color: colors.primary,
                    icon: Icons.bar_chart_rounded,
                  ),
                ],
              ),

              const SizedBox(height: 9),

              LayoutBuilder(
                builder: (context, constraints) {
                  final assignee = _buildCompactInfo(
                    icon: Icons.person_outline,
                    text: _assigneeLabel,
                  );

                  final dueDate = _buildCompactInfo(
                    icon: Icons.calendar_today_outlined,
                    text: _formatDate(widget.task.dueDate),
                    color: widget.task.isOverdue
                        ? colors.error
                        : null,
                  );

                  if (constraints.maxWidth > 420) {
                    return Row(
                      children: [
                        Expanded(child: assignee),
                        const SizedBox(width: 12),
                        Expanded(child: dueDate),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      assignee,
                      const SizedBox(height: 5),
                      dueDate,
                    ],
                  );
                },
              ),

              AnimatedCrossFade(
                firstChild: const SizedBox(width: double.infinity),
                secondChild: _buildExpandedDetails(),
                crossFadeState: _expanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 200),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

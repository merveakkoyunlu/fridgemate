import 'package:material_ui/material_ui.dart';

import '../../models/house_member_model.dart';
import '../../models/task_model.dart';

import 'task_card.dart';

// Gorev listesinde kullanilacak filtreler.
enum _TaskFilter { all, mine, unassigned, overdue }

class TaskListView extends StatefulWidget {
  final List<TaskModel> tasks;

  final List<HouseMemberModel> members;

  final String currentUserId;
  final bool isHouseOwner;

  // Uzerinde islem yapilan gorevlerin kimlikleri.
  final Set<String> busyTaskIds;

  // Gorev islemleri ust ekran tarafindan yonetilir.
  final VoidCallback onCreateTask;

  final ValueChanged<TaskModel> onEditTask;
  final ValueChanged<TaskModel> onAssignTask;
  final ValueChanged<TaskModel>? onSmartAssignTask;
  final ValueChanged<TaskModel> onDeleteTask;
  final ValueChanged<TaskModel> onCompleteTask;

  const TaskListView({
    super.key,
    required this.tasks,
    required this.members,
    required this.currentUserId,
    required this.isHouseOwner,
    this.busyTaskIds = const <String>{},
    required this.onCreateTask,
    required this.onEditTask,
    required this.onAssignTask,
    this.onSmartAssignTask,
    required this.onDeleteTask,
    required this.onCompleteTask,
  });

  @override
  State<TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends State<TaskListView> {
  _TaskFilter _selectedFilter = _TaskFilter.all;

  // ==================================================
  // 1. GOREV ISTATISTIKLERI
  // ==================================================

  int get _totalCount => widget.tasks.length;

  int get _pendingCount => widget.tasks.where((task) => task.isPending).length;

  int get _completedCount =>
      widget.tasks.where((task) => task.isCompleted).length;

  double get _completionRate {
    if (_totalCount == 0) {
      return 0.0;
    }

    return _completedCount / _totalCount;
  }

  int get _completionPercentage => (_completionRate * 100).round();

  // ==================================================
  // 2. GOREV FILTRELEME
  // ==================================================

  List<TaskModel> _filterTasks(DateTime now) {
    switch (_selectedFilter) {
      case _TaskFilter.all:
        return List<TaskModel>.of(widget.tasks);

      case _TaskFilter.mine:
        return widget.tasks
            .where((task) => task.isAssignedTo(widget.currentUserId))
            .toList();

      case _TaskFilter.unassigned:
        return widget.tasks
            .where((task) => task.isPending && task.isUnassigned)
            .toList();

      case _TaskFilter.overdue:
        return widget.tasks.where((task) => task.isOverdueAt(now)).toList();
    }
  }

  int _filterCount(_TaskFilter filter, DateTime now) {
    switch (filter) {
      case _TaskFilter.all:
        return _totalCount;

      case _TaskFilter.mine:
        return widget.tasks
            .where((task) => task.isAssignedTo(widget.currentUserId))
            .length;

      case _TaskFilter.unassigned:
        return widget.tasks
            .where((task) => task.isPending && task.isUnassigned)
            .length;

      case _TaskFilter.overdue:
        return widget.tasks.where((task) => task.isOverdueAt(now)).length;
    }
  }

  // ==================================================
  // 3. UYE ADINI BULMA
  // ==================================================

  String? _findAssignedMemberName(TaskModel task) {
    if (task.isUnassigned) {
      return null;
    }

    for (final member in widget.members) {
      if (member.houseId == task.houseId && member.userId == task.assignedTo) {
        return member.displayName;
      }
    }

    return null;
  }

  // ==================================================
  // 4. ISTATISTIK BILESENI
  // ==================================================

  Widget _buildStatistic({
    required BuildContext context,
    required String label,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    final theme = Theme.of(context);

    return Expanded(
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),

          const SizedBox(height: 8),

          Text(
            '$count',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(color: color),
          ),

          const SizedBox(height: 4),

          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 5. GOREV OZET KARTI
  // ==================================================

  Widget _buildSummaryCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    const completedColor = Color(0xFF287A50);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.primary.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_outlined, color: colors.primary, size: 28),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  'Evimizin görevleri',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            'Ev işlerinizi birlikte planlayın, '
            'paylaşın ve tamamlayın.',
            style: theme.textTheme.bodyMedium,
          ),

          const SizedBox(height: 22),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStatistic(
                context: context,
                label: 'Toplam',
                count: _totalCount,
                color: colors.primary,
                icon: Icons.assignment_outlined,
              ),

              _buildStatistic(
                context: context,
                label: 'Bekleyen',
                count: _pendingCount,
                color: const Color(0xFF956414),
                icon: Icons.pending_actions,
              ),

              _buildStatistic(
                context: context,
                label: 'Tamamlanan',
                count: _completedCount,
                color: completedColor,
                icon: Icons.task_alt,
              ),
            ],
          ),

          const SizedBox(height: 22),

          Row(
            children: [
              Expanded(
                child: Text(
                  'Tamamlanma oranı',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              if (_totalCount > 0)
                Text(
                  '%$_completionPercentage',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _completionRate,
              minHeight: 9,
              backgroundColor: colors.primary.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
              semanticsLabel: _totalCount == 0
                  ? 'Henüz görev yok'
                  : 'Görev tamamlanma oranı',
              semanticsValue: '$_completionPercentage',
            ),
          ),

          const SizedBox(height: 10),

          Text(
            _totalCount == 0
                ? 'Henüz tamamlanma oranı hesaplanamıyor.'
                : '$_totalCount görevden '
                      '$_completedCount tanesi tamamlandı.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 6. FILTRE BUTONLARI
  // ==================================================

  String _filterLabel(_TaskFilter filter) {
    switch (filter) {
      case _TaskFilter.all:
        return 'Tümü';

      case _TaskFilter.mine:
        return 'Görevlerim';

      case _TaskFilter.unassigned:
        return 'Atanmamış';

      case _TaskFilter.overdue:
        return 'Gecikmiş';
    }
  }

  Widget _buildFilters(BuildContext context, DateTime now) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Görevleri filtrele', style: theme.textTheme.titleMedium),

        const SizedBox(height: 12),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _TaskFilter.values.map((filter) {
            final isSelected = _selectedFilter == filter;

            final count = _filterCount(filter, now);

            return ChoiceChip(
              key: ValueKey('task-filter-${filter.name}'),
              label: Text('${_filterLabel(filter)} ($count)'),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _selectedFilter = filter;
                  });
                }
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  // ==================================================
  // 7. BOS LISTE MESAJLARI
  // ==================================================

  String _emptyTitle() {
    if (widget.tasks.isEmpty) {
      return 'Henüz görev yok';
    }

    switch (_selectedFilter) {
      case _TaskFilter.all:
        return 'Görev bulunamadı';

      case _TaskFilter.mine:
        return 'Size atanmış görev yok';

      case _TaskFilter.unassigned:
        return 'Atanmamış görev yok';

      case _TaskFilter.overdue:
        return 'Gecikmiş görev yok';
    }
  }

  String _emptyDescription() {
    if (widget.tasks.isEmpty) {
      return 'İlk görevinizi oluşturarak '
          'ev işlerini planlamaya başlayabilirsiniz.';
    }

    switch (_selectedFilter) {
      case _TaskFilter.all:
        return 'Görev oluşturduğunuzda '
            'bu alanda görüntülenecektir.';

      case _TaskFilter.mine:
        return 'Size bir görev atandığında '
            'burada görüntülenecektir.';

      case _TaskFilter.unassigned:
        return 'Şu anda atama bekleyen '
            'bir görev bulunmuyor.';

      case _TaskFilter.overdue:
        return 'Son teslim tarihi geçmiş '
            'bekleyen bir görev bulunmuyor.';
    }
  }

  IconData _emptyIcon() {
    if (widget.tasks.isEmpty) {
      return Icons.assignment_outlined;
    }

    switch (_selectedFilter) {
      case _TaskFilter.all:
        return Icons.assignment_outlined;

      case _TaskFilter.mine:
        return Icons.person_outline;

      case _TaskFilter.unassigned:
        return Icons.people_outline;

      case _TaskFilter.overdue:
        return Icons.check_circle_outline;
    }
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(_emptyIcon(), size: 36, color: colors.primary),
            ),

            const SizedBox(height: 18),

            Text(
              _emptyTitle(),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: 10),

            Text(
              _emptyDescription(),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),

            const SizedBox(height: 20),

            if (widget.tasks.isEmpty)
              ElevatedButton.icon(
                onPressed: widget.onCreateTask,
                icon: const Icon(Icons.add),
                label: const Text('İlk Görevi Oluştur'),
              )
            else if (_selectedFilter != _TaskFilter.all)
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedFilter = _TaskFilter.all;
                  });
                },
                icon: const Icon(Icons.list_alt),
                label: const Text('Tüm Görevleri Göster'),
              ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 8. GOREV BOLUM BASLIKLARI
  // ==================================================

  Widget _buildSectionTitle({
    required BuildContext context,
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: color, size: 23),

          const SizedBox(width: 10),

          Expanded(child: Text(title, style: theme.textTheme.titleMedium)),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 9. GOREV KARTLARINI OLUSTURMA
  // ==================================================

  Widget _buildTaskCard(TaskModel task) {
    return TaskCard(
      key: ValueKey('task-card-${task.id}'),

      task: task,

      currentUserId: widget.currentUserId,

      isHouseOwner: widget.isHouseOwner,

      assignedMemberName: _findAssignedMemberName(task),

      isBusy: widget.busyTaskIds.contains(task.id),

      onEdit: () => widget.onEditTask(task),

      onAssign: () => widget.onAssignTask(task),
      onSmartAssign: widget.onSmartAssignTask == null
          ? null
          : () => widget.onSmartAssignTask!(task),

      onDelete: () => widget.onDeleteTask(task),

      onComplete: () => widget.onCompleteTask(task),
    );
  }

  // ==================================================
  // 10. ANA GOREV LISTESI
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final now = DateTime.now();

    final filteredTasks = _filterTasks(now);

    // Servisten gelen gorev siralamasi korunur.
    final pendingTasks = filteredTasks.where((task) => task.isPending).toList();

    final completedTasks = filteredTasks
        .where((task) => task.isCompleted)
        .toList();

    return ListView(
      key: const PageStorageKey<String>('task-list-view'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
      children: [
        // Evin genel gorev istatistikleri.
        _buildSummaryCard(context),

        const SizedBox(height: 24),

        // Filtreler.
        _buildFilters(context, now),

        const SizedBox(height: 20),

        // Filtre sonucunda gorev bulunamazsa.
        if (filteredTasks.isEmpty) _buildEmptyState(context),

        // Bekleyen gorevler.
        if (pendingTasks.isNotEmpty) ...[
          _buildSectionTitle(
            context: context,
            title: 'Bekleyen görevler',
            count: pendingTasks.length,
            icon: Icons.pending_actions,
            color: colors.primary,
          ),

          ...pendingTasks.map(_buildTaskCard),

          const SizedBox(height: 18),
        ],

        // Tamamlanmis gorevler.
        if (completedTasks.isNotEmpty) ...[
          _buildSectionTitle(
            context: context,
            title: 'Tamamlanan görevler',
            count: completedTasks.length,
            icon: Icons.task_alt,
            color: const Color(0xFF287A50),
          ),

          ...completedTasks.map(_buildTaskCard),
        ],
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../models/house_member_model.dart';
import '../../models/task_model.dart';

import 'task_card.dart';

// Görev filtreleri.
enum _TaskFilter { all, mine, pending, overdue, unassigned, completed }

// Görev sıralama seçenekleri.
enum _TaskSort { dueDate, newest, priority }

class TaskListView extends StatefulWidget {
  final List<TaskModel> tasks;
  final List<HouseMemberModel> members;

  final String currentUserId;
  final bool isHouseOwner;

  final Set<String> busyTaskIds;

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
    this.busyTaskIds = const {},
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
  _TaskSort _selectedSort = _TaskSort.dueDate;

  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  // Tamamlanan görevler başlangıçta kapalı.
  bool _completedExpanded = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==================================================
  // 1. ISTATISTIKLER
  // ==================================================

  int get _totalCount => widget.tasks.length;

  int get _pendingCount => widget.tasks.where((task) => task.isPending).length;

  int get _completedCount =>
      widget.tasks.where((task) => task.isCompleted).length;

  int get _overdueCount => widget.tasks.where((task) => task.isOverdue).length;

  int get _unassignedCount =>
      widget.tasks.where((task) => task.isPending && task.isUnassigned).length;

  int get _mineCount => widget.tasks
      .where((task) => task.isAssignedTo(widget.currentUserId))
      .length;

  double get _completionRate {
    if (_totalCount == 0) return 0;
    return _completedCount / _totalCount;
  }

  String? _findTaskMemberName(TaskModel task, String? userId) {
    if (userId == null) return null;

    for (final member in widget.members) {
      if (member.houseId == task.houseId && member.userId == userId) {
        return member.displayName;
      }
    }

    return null;
  }

  // ==================================================
  // 3. FILTRELEME
  // ==================================================

  List<TaskModel> _filterTasks(DateTime now) {
    Iterable<TaskModel> result = widget.tasks;

    switch (_selectedFilter) {
      case _TaskFilter.all:
        break;

      case _TaskFilter.mine:
        result = result.where(
          (task) => task.isAssignedTo(widget.currentUserId),
        );
        break;

      case _TaskFilter.pending:
        result = result.where((task) => task.isPending);
        break;

      case _TaskFilter.overdue:
        result = result.where((task) => task.isOverdueAt(now));
        break;

      case _TaskFilter.unassigned:
        result = result.where((task) => task.isPending && task.isUnassigned);
        break;

      case _TaskFilter.completed:
        result = result.where((task) => task.isCompleted);
        break;
    }

    if (_searchQuery.trim().isNotEmpty) {
      final query = _searchQuery.toLowerCase().trim();

      result = result.where((task) {
        return task.title.toLowerCase().contains(query) ||
            task.description.toLowerCase().contains(query);
      });
    }

    final tasks = result.toList();

    switch (_selectedSort) {
      case _TaskSort.dueDate:
        tasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));
        break;

      case _TaskSort.newest:
        tasks.sort(
          (a, b) => (b.createdAt ?? DateTime(2000)).compareTo(
            a.createdAt ?? DateTime(2000),
          ),
        );
        break;

      case _TaskSort.priority:
        tasks.sort((a, b) => b.weight.compareTo(a.weight));
        break;
    }

    return tasks;
  }

  int _filterCount(_TaskFilter filter, DateTime now) {
    switch (filter) {
      case _TaskFilter.all:
        return _totalCount;
      case _TaskFilter.mine:
        return _mineCount;
      case _TaskFilter.pending:
        return _pendingCount;
      case _TaskFilter.overdue:
        return _overdueCount;
      case _TaskFilter.unassigned:
        return _unassignedCount;
      case _TaskFilter.completed:
        return _completedCount;
    }
  }

  String _filterLabel(_TaskFilter filter) {
    switch (filter) {
      case _TaskFilter.all:
        return 'Tümü';
      case _TaskFilter.mine:
        return 'Görevlerim';
      case _TaskFilter.pending:
        return 'Bekleyen';
      case _TaskFilter.overdue:
        return 'Gecikmiş';
      case _TaskFilter.unassigned:
        return 'Atanmamış';
      case _TaskFilter.completed:
        return 'Tamamlanan';
    }
  }

  // ==================================================
  // 4. OZET KARTI
  // ==================================================

  Widget _buildStatistic({
    required String label,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(height: 5),
          Text(
            '$count',
            key: ValueKey('task-stat-$label'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    const completedColor = Color(0xFF287A50);
    const waitingColor = Color(0xFFB17B20);

    final percentage = (_completionRate * 100).round();

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.primary.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_outlined, color: colors.primary, size: 23),
              const SizedBox(width: 9),
              Text(
                'Evimizin görevleri',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 13),

          Row(
            children: [
              _buildStatistic(
                label: 'Toplam',
                count: _totalCount,
                color: colors.primary,
                icon: Icons.assignment_outlined,
              ),
              _buildStatistic(
                label: 'Bekleyen',
                count: _pendingCount,
                color: waitingColor,
                icon: Icons.pending_actions,
              ),
              _buildStatistic(
                label: 'Tamamlanan',
                count: _completedCount,
                color: completedColor,
                icon: Icons.task_alt,
              ),
            ],
          ),

          const SizedBox(height: 15),

          Row(
            children: [
              Expanded(
                child: Text(
                  _totalCount == 0
                      ? 'Henüz tamamlanma oranı hesaplanamıyor.'
                      : 'Tamamlanma oranı',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_totalCount > 0)
                Text(
                  '%$percentage',
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 7),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _completionRate,
              minHeight: 7,
              backgroundColor: colors.primary.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation(colors.primary),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 5. ARAMA VE SIRALAMA
  // ==================================================

  Widget _buildSearchAndSort(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            decoration: InputDecoration(
              hintText: 'Görev ara...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                    ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 10,
                horizontal: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outline),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<_TaskSort>(
              value: _selectedSort,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down, size: 18),
              style: Theme.of(context).textTheme.bodySmall,
              items: const [
                DropdownMenuItem(
                  value: _TaskSort.dueDate,
                  child: Text('Son tarih'),
                ),
                DropdownMenuItem(
                  value: _TaskSort.newest,
                  child: Text('En yeni'),
                ),
                DropdownMenuItem(
                  value: _TaskSort.priority,
                  child: Text('Öncelik'),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedSort = value;
                  });
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // 6. FILTRELER
  // ==================================================

  Widget _buildFilters(DateTime now) {
    return SizedBox(
      height: 38,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final filter in _TaskFilter.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: ValueKey('task-filter-${filter.name}'),
                  selected: _selectedFilter == filter,
                  showCheckmark: true,
                  label: Text(
                    '${_filterLabel(filter)} '
                    '(${_filterCount(filter, now)})',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onSelected: (_) {
                    setState(() {
                      _selectedFilter = filter;
                    });
                  },
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 7. BOLUM BASLIGI
  // ==================================================

  Widget _buildSectionHeader({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    bool expandable = false,
    bool expanded = true,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (expandable) ...[
              const SizedBox(width: 6),
              Icon(
                expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                color: color,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 8. GOREV KARTI
  // ==================================================

  Widget _buildTaskCard(TaskModel task) {
    return TaskCard(
      key: ValueKey('task-card-${task.id}'),
      task: task,
      currentUserId: widget.currentUserId,
      isHouseOwner: widget.isHouseOwner,

      assignedMemberName: _findTaskMemberName(task, task.assignedTo),

      createdByName: _findTaskMemberName(task, task.createdBy),

      completedByName: _findTaskMemberName(task, task.completedBy),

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
  // 9. BOS DURUM
  // ==================================================

  Widget _buildEmptyState() {
    final colors = Theme.of(context).colorScheme;

    final hasNoTasks = widget.tasks.isEmpty;

    final String message;

    if (hasNoTasks) {
      message = 'Henüz görev yok';
    } else if (_searchQuery.trim().isNotEmpty) {
      message = 'Aramanızla eşleşen görev bulunamadı.';
    } else if (_selectedFilter == _TaskFilter.mine) {
      message = 'Size atanmış görev yok';
    } else {
      message = 'Bu filtrede görev bulunmuyor.';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Icon(
            hasNoTasks ? Icons.assignment_outlined : Icons.search_off,
            size: 42,
            color: colors.onSurfaceVariant,
          ),

          const SizedBox(height: 12),

          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),

          const SizedBox(height: 14),

          if (hasNoTasks)
            ElevatedButton.icon(
              onPressed: widget.onCreateTask,
              icon: const Icon(Icons.add),
              label: const Text('İlk Görevi Oluştur'),
            )
          else if (_selectedFilter != _TaskFilter.all ||
              _searchQuery.trim().isNotEmpty)
            TextButton.icon(
              onPressed: () {
                _searchController.clear();

                setState(() {
                  _selectedFilter = _TaskFilter.all;
                  _searchQuery = '';
                });
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Tüm Görevleri Göster'),
            ),
        ],
      ),
    );
  }

  // ==================================================
  // 10. ANA EKRAN
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final filteredTasks = _filterTasks(now);

    final pendingTasks = filteredTasks.where((task) => task.isPending).toList();

    final completedTasks = filteredTasks
        .where((task) => task.isCompleted)
        .toList();

    return ListView(
      key: const PageStorageKey('task-list-view'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      children: [
        // ÜST ÖZET KARTI KORUNDU.
        _buildSummaryCard(context),

        const SizedBox(height: 12),

        // ARAMA VE SIRALAMA.
        _buildSearchAndSort(context),

        const SizedBox(height: 9),

        // TÜM FİLTRELER.
        _buildFilters(now),

        const SizedBox(height: 10),

        if (filteredTasks.isEmpty) _buildEmptyState(),

        // BEKLEYEN GÖREVLER.
        if (pendingTasks.isNotEmpty) ...[
          _buildSectionHeader(
            title: 'Bekleyen görevler',
            count: pendingTasks.length,
            icon: Icons.pending_actions,
            color: Theme.of(context).colorScheme.primary,
          ),

          ...pendingTasks.map(_buildTaskCard),

          const SizedBox(height: 10),
        ],

        // TAMAMLANAN GÖREVLER.
        if (completedTasks.isNotEmpty) ...[
          _buildSectionHeader(
            title: 'Tamamlanan görevler',
            count: completedTasks.length,
            icon: Icons.task_alt,
            color: const Color(0xFF287A50),
            expandable: true,
            expanded: _completedExpanded,
            onTap: () {
              setState(() {
                _completedExpanded = !_completedExpanded;
              });
            },
          ),

          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            alignment: Alignment.topCenter,
            child: _completedExpanded
                ? Column(children: completedTasks.map(_buildTaskCard).toList())
                : const SizedBox(width: double.infinity),
          ),
        ],
      ],
    );
  }
}

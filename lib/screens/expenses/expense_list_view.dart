import 'package:material_ui/material_ui.dart';

import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';

String formatExpenseAmount(int amountKurus) {
  final absolute = amountKurus.abs();

  final whole = (absolute ~/ 100).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );

  final fraction = (absolute % 100).toString().padLeft(2, '0');

  return '${amountKurus < 0 ? '-' : ''}$whole,$fraction ₺';
}

class ExpenseListView extends StatefulWidget {
  final List<ExpenseModel> expenses;
  final List<HouseMemberModel> members;
  final String currentUserId;

  final ValueChanged<ExpenseCategory?> onAdd;
  final ValueChanged<ExpenseModel> onEdit;
  final ValueChanged<ExpenseModel> onDelete;

  const ExpenseListView({
    super.key,
    required this.expenses,
    required this.members,
    required this.currentUserId,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<ExpenseListView> createState() => _ExpenseListViewState();
}

class _ExpenseListViewState extends State<ExpenseListView> {
  ExpenseCategory? _selectedCategory;

  // Gideri düzenleme ve silme yetkisini kontrol eder.
  bool _canManage(ExpenseModel expense) {
    if (expense.createdBy == widget.currentUserId) {
      return true;
    }

    return widget.members.any(
      (member) => member.userId == widget.currentUserId && member.isOwner,
    );
  }

  int _totalAmount(Iterable<ExpenseModel> expenses) {
    return expenses.fold<int>(
      0,
      (total, expense) => total + expense.amountKurus,
    );
  }

  String _memberName(String userId) {
    for (final member in widget.members) {
      if (member.userId == userId) {
        return member.displayName;
      }
    }

    return 'Eski veya bilinmeyen üye';
  }

  List<ExpenseModel> get _filteredExpenses {
    if (_selectedCategory == null) {
      return widget.expenses;
    }

    return widget.expenses
        .where((expense) => expense.category == _selectedCategory)
        .toList();
  }

  String _categoryLabel(ExpenseCategory? category) {
    switch (category) {
      case ExpenseCategory.rent:
        return 'Kira';
      case ExpenseCategory.bill:
        return 'Fatura';
      case ExpenseCategory.groceries:
        return 'Market';
      case ExpenseCategory.household:
        return 'Ev ihtiyaçları';
      case ExpenseCategory.other:
        return 'Diğer';
      case null:
        return 'Tümü';
    }
  }

  IconData _categoryIcon(ExpenseCategory? category) {
    switch (category) {
      case ExpenseCategory.rent:
        return Icons.home_outlined;
      case ExpenseCategory.bill:
        return Icons.receipt_long_outlined;
      case ExpenseCategory.groceries:
        return Icons.shopping_cart_outlined;
      case ExpenseCategory.household:
        return Icons.chair_outlined;
      case ExpenseCategory.other:
        return Icons.more_horiz;
      case null:
        return Icons.grid_view;
    }
  }

  Color _categoryColor(ExpenseCategory? category) {
    switch (category) {
      case ExpenseCategory.rent:
        return const Color(0xFF7161C5);
      case ExpenseCategory.bill:
        return const Color(0xFFD97706);
      case ExpenseCategory.groceries:
        return const Color(0xFF16836D);
      case ExpenseCategory.household:
        return const Color(0xFF2563EB);
      case ExpenseCategory.other:
        return const Color(0xFF64748B);
      case null:
        return const Color(0xFF7161C5);
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');

    return '$day.$month.${local.year}';
  }

  // Toplam ortak harcamayı gösterir.
  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Toplam ortak harcama',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  formatExpenseAmount(_totalAmount(widget.expenses)),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.expenses.length} gider kaydı',
                  style: TextStyle(color: colors.onPrimary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 42,
            color: colors.onPrimary,
          ),
        ],
      ),
    );
  }

  // Tıklanabilir kategori kartı oluşturur.
  Widget _buildCategoryCard(BuildContext context, ExpenseCategory? category) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isSelected = _selectedCategory == category;
    final color = _categoryColor(category);

    final expenses = category == null
        ? widget.expenses
        : widget.expenses
              .where((expense) => expense.category == category)
              .toList();

    return Material(
      color: isSelected ? color.withValues(alpha: 0.10) : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isSelected ? color : colors.outlineVariant,
          width: isSelected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedCategory = isSelected ? null : category;
          });
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _categoryIcon(category),
                      color: color,
                      size: 25,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    isSelected ? Icons.check_circle : Icons.chevron_right,
                    color: color,
                    size: 19,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _categoryLabel(category),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                formatExpenseAmount(_totalAmount(expenses)),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${expenses.length} harcama',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategories(BuildContext context) {
    const categories = <ExpenseCategory?>[
      ExpenseCategory.rent,
      ExpenseCategory.bill,
      ExpenseCategory.groceries,
      ExpenseCategory.household,
      ExpenseCategory.other,
      null,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;

        final columns = constraints.maxWidth >= 650
            ? 3
            : constraints.maxWidth >= 280
            ? 2
            : 1;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final category in categories)
              SizedBox(
                width: width,
                child: _buildCategoryCard(context, category),
              ),
          ],
        );
      },
    );
  }

  // Gider düzenleme ve silme işlemlerini gösterir.
  Widget _buildExpenseActions(BuildContext context, ExpenseModel expense) {
    if (!_canManage(expense)) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton.icon(
          onPressed: () {
            widget.onEdit(expense);
          },
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Düzenle'),
        ),
        const SizedBox(width: 4),
        TextButton.icon(
          onPressed: () {
            widget.onDelete(expense);
          },
          style: TextButton.styleFrom(foregroundColor: colors.error),
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Sil'),
        ),
      ],
    );
  }

  // Tek bir gider kaydını gösterir.
  Widget _buildExpenseCard(BuildContext context, ExpenseModel expense) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = _categoryColor(expense.category);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_categoryIcon(expense.category), color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expense.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        expense.billTypeLabel ?? expense.categoryLabel,
                        style: TextStyle(color: color),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Ödeyen: ${_memberName(expense.paidBy)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                formatExpenseAmount(expense.amountKurus),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 15,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formatDate(expense.expenseDate),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 16,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${expense.participantCount} katılımcı',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                if (expense.dueDate != null)
                  Text(
                    'Son tarih: '
                    '${_formatDate(expense.dueDate!)}',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            if (_canManage(expense)) ...[
              const Divider(height: 24),
              _buildExpenseActions(context, expense),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(
            _categoryIcon(_selectedCategory),
            size: 48,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text('Henüz gider kaydı yok', style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            _selectedCategory == null
                ? 'Ortak harcamalarınız burada görünecek.'
                : 'Bu kategoride henüz harcama bulunmuyor.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () {
              widget.onAdd(_selectedCategory);
            },
            icon: const Icon(Icons.add),
            label: const Text('Gider Ekle'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filteredExpenses = _filteredExpenses;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummary(context),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () {
            widget.onAdd(_selectedCategory);
          },
          icon: const Icon(Icons.add),
          label: const Text('Yeni Gider Ekle'),
        ),
        const SizedBox(height: 24),
        Text(
          'Gider kategorileri',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        _buildCategories(context),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                _selectedCategory == null
                    ? 'Tüm harcamalar'
                    : '${_categoryLabel(_selectedCategory)} giderleri',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text('${filteredExpenses.length} kayıt'),
          ],
        ),
        const SizedBox(height: 12),
        if (filteredExpenses.isEmpty)
          _buildEmptyState(context)
        else
          for (final expense in filteredExpenses)
            _buildExpenseCard(context, expense),
      ],
    );
  }
}

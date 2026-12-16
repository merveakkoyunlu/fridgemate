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
  final TextEditingController _searchController = TextEditingController();

  ExpenseCategory? _selectedCategory;

  int _selectedMonth = -1;
  String _searchQuery = '';

  static const List<String> _monthNames = [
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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

  // Tarihi ay ve yıl bazında karşılaştırılabilir hale getirir.
  int _monthKey(DateTime date) {
    final local = date.toLocal();

    return local.year * 12 + local.month - 1;
  }

  String _monthLabel(int key) {
    if (key == -1) {
      return 'Tüm aylar';
    }

    final year = key ~/ 12;
    final monthIndex = key % 12;

    return '${_monthNames[monthIndex]} $year';
  }

  List<int> get _availableMonths {
    final months = <int>{
      _monthKey(DateTime.now()),
      for (final expense in widget.expenses) _monthKey(expense.expenseDate),
    };

    if (_selectedMonth != -1) {
      months.add(_selectedMonth);
    }

    final sorted = months.toList()
      ..sort((first, second) => second.compareTo(first));

    return [-1, ...sorted];
  }

  // Türkçe karakterleri arama için normalleştirir.
  String _normalizeSearch(String value) {
    return value
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .trim();
  }

  // Seçilen aya ait giderleri döndürür.
  List<ExpenseModel> get _periodExpenses {
    if (_selectedMonth == -1) {
      return widget.expenses;
    }

    return widget.expenses
        .where((expense) => _monthKey(expense.expenseDate) == _selectedMonth)
        .toList();
  }

  // Ay, kategori ve arama filtrelerini birlikte uygular.
  List<ExpenseModel> get _filteredExpenses {
    final query = _normalizeSearch(_searchQuery);

    return _periodExpenses.where((expense) {
      if (_selectedCategory != null && expense.category != _selectedCategory) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      final searchableText = _normalizeSearch(
        [
          expense.title,
          expense.categoryLabel,
          expense.billTypeLabel ?? '',
          _memberName(expense.paidBy),
        ].join(' '),
      );

      return searchableText.contains(query);
    }).toList();
  }

  bool get _hasActiveFilters =>
      _selectedCategory != null ||
      _selectedMonth != -1 ||
      _searchQuery.trim().isNotEmpty;

  void _clearFilters() {
    setState(() {
      _selectedCategory = null;
      _selectedMonth = -1;
      _searchQuery = '';
      _searchController.clear();
    });
  }

  String _categoryLabel(ExpenseCategory? category) {
    return switch (category) {
      ExpenseCategory.rent => 'Kira',
      ExpenseCategory.bill => 'Fatura',
      ExpenseCategory.groceries => 'Market',
      ExpenseCategory.household => 'Ev ihtiyaçları',
      ExpenseCategory.other => 'Diğer',
      null => 'Tümü',
    };
  }

  IconData _categoryIcon(ExpenseCategory? category) {
    return switch (category) {
      ExpenseCategory.rent => Icons.home_outlined,
      ExpenseCategory.bill => Icons.receipt_long_outlined,
      ExpenseCategory.groceries => Icons.shopping_cart_outlined,
      ExpenseCategory.household => Icons.chair_outlined,
      ExpenseCategory.other => Icons.more_horiz,
      null => Icons.grid_view,
    };
  }

  Color _categoryColor(ExpenseCategory? category) {
    return switch (category) {
      ExpenseCategory.rent => const Color(0xFF7161C5),
      ExpenseCategory.bill => const Color(0xFFD97706),
      ExpenseCategory.groceries => const Color(0xFF16836D),
      ExpenseCategory.household => const Color(0xFF2563EB),
      ExpenseCategory.other => const Color(0xFF64748B),
      null => const Color(0xFF7161C5),
    };
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');

    return '$day.$month.${local.year}';
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final expenses = _periodExpenses;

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
                  formatExpenseAmount(_totalAmount(expenses)),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_monthLabel(_selectedMonth)}'
                  ' • ${expenses.length} gider',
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

  // Aylık harcama filtresini oluşturur.
  Widget _buildMonthFilter(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.calendar_today_outlined, color: colors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                key: const ValueKey('expense-month-filter'),
                value: _selectedMonth,
                isExpanded: true,
                items: [
                  for (final month in _availableMonths)
                    DropdownMenuItem<int>(
                      value: month,
                      child: Text(_monthLabel(month)),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _selectedMonth = value;
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      key: const ValueKey('expense-search-field'),
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onChanged: (value) {
        setState(() {
          _searchQuery = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Giderlerde ara...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Aramayı temizle',
                onPressed: () {
                  setState(() {
                    _searchController.clear();
                    _searchQuery = '';
                  });
                },
                icon: const Icon(Icons.close),
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _buildCategoryCard(BuildContext context, ExpenseCategory? category) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isSelected = _selectedCategory == category;
    final color = _categoryColor(category);

    final expenses = category == null
        ? _periodExpenses
        : _periodExpenses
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
        key: ValueKey('expense-category-${category?.name ?? 'all'}'),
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

  Widget _buildExpenseActions(BuildContext context, ExpenseModel expense) {
    if (!_canManage(expense)) {
      return const SizedBox.shrink();
    }

    final colors = Theme.of(context).colorScheme;

    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        spacing: 4,
        children: [
          TextButton.icon(
            onPressed: () => widget.onEdit(expense),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Düzenle'),
          ),
          TextButton.icon(
            onPressed: () => widget.onDelete(expense),
            style: TextButton.styleFrom(foregroundColor: colors.error),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Sil'),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseCard(BuildContext context, ExpenseModel expense) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = _categoryColor(expense.category);

    return Card(
      key: ValueKey('expense-${expense.id}'),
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
                    'Son tarih: ${_formatDate(expense.dueDate!)}',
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

    final hasExpenses = widget.expenses.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(
            hasExpenses ? Icons.search_off : _categoryIcon(_selectedCategory),
            size: 48,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            hasExpenses ? 'Gider bulunamadı' : 'Henüz gider kaydı yok',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            hasExpenses
                ? 'Seçilen filtrelere uygun gider bulunamadı.'
                : 'Ortak harcamalarınız burada görünecek.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (_hasActiveFilters)
            OutlinedButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.refresh),
              label: const Text('Filtreleri Temizle'),
            )
          else
            OutlinedButton.icon(
              onPressed: () => widget.onAdd(_selectedCategory),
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
          onPressed: () => widget.onAdd(_selectedCategory),
          icon: const Icon(Icons.add),
          label: const Text('Yeni Gider Ekle'),
        ),
        const SizedBox(height: 20),
        Text('Harcama dönemi', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        _buildMonthFilter(context),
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
        _buildSearchField(),
        if (_hasActiveFilters)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Filtreleri temizle'),
            ),
          ),
        const SizedBox(height: 16),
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

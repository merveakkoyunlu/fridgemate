import 'package:material_ui/material_ui.dart';

import '../../algorithms/monthly_expense_analysis.dart';
import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';
import '../../widgets/expense_analysis_charts.dart';

import 'expense_list_view.dart';
import 'monthly_budget_view.dart';

const _monthNames = [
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

class ExpenseAnalysisView extends StatefulWidget {
  final String houseId;
  final String currentUserId;
  final List<ExpenseModel> expenses;
  final List<HouseMemberModel> members;

  final Widget Function(MonthlyExpenseSummary summary, bool isOwner)?
  budgetBuilder;

  const ExpenseAnalysisView({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.expenses,
    required this.members,
    this.budgetBuilder,
  });

  @override
  State<ExpenseAnalysisView> createState() => _ExpenseAnalysisViewState();
}

class _ExpenseAnalysisViewState extends State<ExpenseAnalysisView> {
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _selectedMonth = DateTime(now.year, now.month);
  }

  bool get _isOwner {
    return widget.members.any(
      (member) => member.userId == widget.currentUserId && member.isOwner,
    );
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();

    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  bool get _canGoNext {
    final now = DateTime.now();

    return _selectedMonth.isBefore(DateTime(now.year, now.month));
  }

  bool get _canGoPrevious {
    return _selectedMonth.year > 1 || _selectedMonth.month > 1;
  }

  // Analiz dönemini değiştirir.
  void _changeMonth(int offset) {
    final nextMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + offset,
    );

    final now = DateTime.now();

    final currentMonth = DateTime(now.year, now.month);

    if (nextMonth.year < 1 || nextMonth.isAfter(currentMonth)) {
      return;
    }

    setState(() {
      _selectedMonth = nextMonth;
    });
  }

  void _goToCurrentMonth() {
    final now = DateTime.now();

    setState(() {
      _selectedMonth = DateTime(now.year, now.month);
    });
  }

  String _memberName(String userId) {
    for (final member in widget.members) {
      if (member.userId == userId) {
        return userId == widget.currentUserId
            ? '${member.displayName} (Siz)'
            : member.displayName;
      }
    }

    final shortId = userId.length > 8 ? userId.substring(0, 8) : userId;

    return 'Eski üye ($shortId)';
  }

  Widget _buildMonthSelector(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('analysis-previous-month'),
                  onPressed: _canGoPrevious ? () => _changeMonth(-1) : null,
                  tooltip: 'Önceki ay',
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    '${_monthNames[_selectedMonth.month - 1]} '
                    '${_selectedMonth.year}',
                    key: const ValueKey('analysis-selected-month'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('analysis-next-month'),
                  onPressed: _canGoNext ? () => _changeMonth(1) : null,
                  tooltip: 'Sonraki ay',
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            if (!_isCurrentMonth)
              TextButton.icon(
                onPressed: _goToCurrentMonth,
                icon: const Icon(Icons.calendar_today, size: 16),
                label: const Text('Bu aya dön'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem({
    required BuildContext context,
    required String title,
    required String value,
    required IconData icon,
  }) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.onPrimary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: theme.colorScheme.onPrimary),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(color: theme.colorScheme.onPrimary, fontSize: 12),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: theme.colorScheme.onPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlySummary(
    BuildContext context,
    MonthlyExpenseSummary summary,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final averageKurus = summary.expenseCount == 0
        ? 0
        : (summary.totalKurus / summary.expenseCount).round();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: colors.onPrimary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Aylık toplam harcama',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatExpenseAmount(summary.totalKurus),
              key: const ValueKey('analysis-monthly-total'),
              style: theme.textTheme.headlineLarge?.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildSummaryItem(
                  context: context,
                  title: 'Gider sayısı',
                  value: '${summary.expenseCount}',
                  icon: Icons.receipt_long,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildSummaryItem(
                  context: context,
                  title: 'Ortalama gider',
                  value: formatExpenseAmount(averageKurus),
                  icon: Icons.calculate_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Harcamaları ödeme yapan ev üyelerine göre gösterir.
  Widget _buildPayerSummary(
    BuildContext context,
    MonthlyExpenseSummary summary,
  ) {
    final theme = Theme.of(context);

    final payerIds = <String>{
      for (final member in widget.members) member.userId,
      ...summary.payerTotals.keys,
    };

    final sortedIds = payerIds.toList()
      ..sort((first, second) {
        final amountComparison = summary
            .payerTotal(second)
            .compareTo(summary.payerTotal(first));

        if (amountComparison != 0) {
          return amountComparison;
        }

        return first.compareTo(second);
      });

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.people_outline, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Üyelere göre harcamalar',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Seçilen ayda üyelerin ödediği ortak giderler.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            if (!summary.hasExpenses)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text('Bu ay için harcama kaydı bulunmuyor.'),
                ),
              )
            else
              for (final userId in sortedIds)
                _buildPayerRow(context, userId, summary),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              'Bu tutarlar üyelerin yaptığı harcamaları gösterir. '
              'Kişisel borç veya alacak tutarlarını ifade etmez.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPayerRow(
    BuildContext context,
    String userId,
    MonthlyExpenseSummary summary,
  ) {
    final theme = Theme.of(context);

    final amount = summary.payerTotal(userId);

    final ratio = summary.totalKurus == 0
        ? 0.0
        : (amount / summary.totalKurus).clamp(0.0, 1.0).toDouble();

    final percentage = (ratio * 100).toStringAsFixed(1).replaceAll('.', ',');

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: theme.colorScheme.primary.withValues(
                  alpha: 0.10,
                ),
                child: Icon(
                  Icons.person_outline,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _memberName(userId),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatExpenseAmount(amount),
                      textAlign: TextAlign.end,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('%$percentage', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              color: theme.colorScheme.primary,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 46),
            SizedBox(height: 12),
            Text(
              'Harcama analizi oluşturulamadı.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MonthlyExpenseSummary summary;

    try {
      summary = MonthlyExpenseAnalysis.calculate(
        houseId: widget.houseId,
        year: _selectedMonth.year,
        month: _selectedMonth.month,
        expenses: widget.expenses,
      );
    } on FormatException {
      return _buildError();
    }

    final budgetView =
        widget.budgetBuilder?.call(summary, _isOwner) ??
        MonthlyBudgetView(
          houseId: widget.houseId,
          summary: summary,
          isOwner: _isOwner,
        );

    return ListView(
      key: const PageStorageKey('expense-analysis-list'),
      padding: const EdgeInsets.all(16),
      children: [
        _buildMonthSelector(context),
        const SizedBox(height: 16),
        _buildMonthlySummary(context, summary),
        const SizedBox(height: 16),
        budgetView,
        const SizedBox(height: 16),
        ExpenseAnalysisCharts(summary: summary),
        const SizedBox(height: 16),
        _buildPayerSummary(context, summary),
        const SizedBox(height: 20),
      ],
    );
  }
}

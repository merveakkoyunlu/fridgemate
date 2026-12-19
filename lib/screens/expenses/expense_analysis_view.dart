import 'package:material_ui/material_ui.dart';

import '../../algorithms/monthly_expense_analysis.dart';
import '../../core/theme/app_colors.dart';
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
    return Card(
      margin: EdgeInsets.zero,
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shadowColor: const Color(0x1555449C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  key: const ValueKey('analysis-previous-month'),
                  onPressed: _canGoPrevious ? () => _changeMonth(-1) : null,
                  tooltip: 'Önceki ay',
                  color: AppColors.primaryDark,
                  icon: const Icon(Icons.chevron_left_rounded, size: 26),
                ),

                Expanded(
                  child: Text(
                    '${_monthNames[_selectedMonth.month - 1]} '
                    '${_selectedMonth.year}',
                    key: const ValueKey('analysis-selected-month'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF29106A),
                    ),
                  ),
                ),

                IconButton(
                  key: const ValueKey('analysis-next-month'),
                  onPressed: _canGoNext ? () => _changeMonth(1) : null,
                  tooltip: 'Sonraki ay',
                  color: AppColors.primaryDark,
                  icon: const Icon(Icons.chevron_right_rounded, size: 26),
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

    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.softLavender,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: AppColors.primaryDark),
        ),

        const SizedBox(width: 8),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 4),

              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF29106A),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonthlySummary(
    BuildContext context,
    MonthlyExpenseSummary summary,
  ) {
    final theme = Theme.of(context);

    final averageKurus = summary.expenseCount == 0
        ? 0
        : (summary.totalKurus / summary.expenseCount).round();

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2255449C),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                  colors: [
                    AppColors.primaryDark,
                    AppColors.primary,
                    Color(0xFF9C75D5),
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -34,
                    top: -78,
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: const BoxDecoration(
                        color: Color(0x28FFFFFF),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),

                  Positioned(
                    right: -16,
                    bottom: -112,
                    child: Container(
                      width: 190,
                      height: 190,
                      decoration: const BoxDecoration(
                        color: Color(0x20FFFFFF),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Aylık toplam harcama',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: AppColors.softLavender,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),

                              const SizedBox(height: 8),

                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  formatExpenseAmount(summary.totalKurus),
                                  key: const ValueKey('analysis-monthly-total'),
                                  style: theme.textTheme.headlineLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(width: 12),

                        const Icon(
                          Icons.bar_chart_rounded,
                          color: Colors.white,
                          size: 46,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1255449C),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildSummaryItem(
                  context: context,
                  title: 'Gider sayısı',
                  value: '${summary.expenseCount}',
                  icon: Icons.receipt_long_outlined,
                ),
              ),

              Container(
                width: 1,
                height: 42,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: AppColors.border,
              ),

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
        ),
      ],
    );
  }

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
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shadowColor: const Color(0x2055449C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.softLavender,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.people_outline,
                    color: AppColors.primaryDark,
                    size: 22,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    'Üyelere göre harcamalar',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF29106A),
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

            const SizedBox(height: 18),

            if (!summary.hasExpenses)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    'Bu ay için harcama kaydı bulunmuyor.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              for (final userId in sortedIds)
                _buildPayerRow(context, userId, summary),

            const Divider(color: AppColors.border),

            const SizedBox(height: 6),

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
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.softLavender,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.person_outline,
                  color: AppColors.primaryDark,
                  size: 20,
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
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF29106A),
                      ),
                    ),

                    Text('%$percentage', style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              color: AppColors.primary,
              backgroundColor: AppColors.softLavender,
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

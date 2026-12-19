import 'package:material_ui/material_ui.dart';

import '../../algorithms/budget_calculator.dart';
import '../../algorithms/monthly_expense_analysis.dart';
import '../../core/theme/app_colors.dart';
import '../../models/monthly_budget_model.dart';
import '../../services/budget_service.dart';

import 'expense_list_view.dart';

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

class MonthlyBudgetView extends StatefulWidget {
  final String houseId;
  final MonthlyExpenseSummary summary;
  final bool isOwner;

  const MonthlyBudgetView({
    super.key,
    required this.houseId,
    required this.summary,
    required this.isOwner,
  });

  @override
  State<MonthlyBudgetView> createState() => _MonthlyBudgetViewState();
}

class _MonthlyBudgetViewState extends State<MonthlyBudgetView> {
  late final BudgetService _service;
  late Stream<MonthlyBudgetModel?> _budgetStream;

  bool _busy = false;

  @override
  void initState() {
    super.initState();

    _service = BudgetService();

    _budgetStream = _createStream();
  }

  Stream<MonthlyBudgetModel?> _createStream() {
    return _service.watchBudget(
      houseId: widget.houseId,
      year: widget.summary.year,
      month: widget.summary.month,
    );
  }

  @override
  void didUpdateWidget(covariant MonthlyBudgetView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.houseId != widget.houseId ||
        oldWidget.summary.year != widget.summary.year ||
        oldWidget.summary.month != widget.summary.month) {
      _budgetStream = _createStream();
    }
  }

  void _retry() {
    setState(() {
      _budgetStream = _createStream();
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  bool _matchesPeriod(String houseId, int year, int month) {
    return widget.houseId == houseId &&
        widget.summary.year == year &&
        widget.summary.month == month;
  }

  // Bütçe ekleme, düzenleme ve kaldırma işlemlerini yönetir.
  Future<void> _changeBudget(
    MonthlyBudgetModel? budget, {
    bool remove = false,
  }) async {
    if (_busy || !widget.isOwner) return;

    if (remove && budget == null) return;

    final houseId = widget.houseId;
    final year = widget.summary.year;
    final month = widget.summary.month;

    setState(() {
      _busy = true;
    });

    try {
      if (remove) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Bütçeyi Kaldır'),
              content: Text(
                '${_monthNames[month - 1]} $year '
                'bütçesini kaldırmak istediğinizden '
                'emin misiniz?\n\n'
                'Mevcut harcama ve borç kayıtları '
                'bu işlemden etkilenmez.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Vazgeç'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: const Text('Kaldır'),
                ),
              ],
            );
          },
        );

        if (!mounted ||
            confirmed != true ||
            !widget.isOwner ||
            !_matchesPeriod(houseId, year, month)) {
          return;
        }

        await _service.deleteBudget(houseId: houseId, year: year, month: month);

        _showMessage('Aylık bütçe kaldırıldı.');
      } else {
        final amount = await showDialog<int>(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return _BudgetAmountDialog(
              year: year,
              month: month,
              initialAmountKurus: budget?.amountKurus,
            );
          },
        );

        if (!mounted ||
            amount == null ||
            !widget.isOwner ||
            !_matchesPeriod(houseId, year, month)) {
          return;
        }

        await _service.saveBudget(
          houseId: houseId,
          year: year,
          month: month,
          amountKurus: amount,
        );

        _showMessage(
          budget == null
              ? 'Aylık bütçe oluşturuldu.'
              : 'Aylık bütçe güncellendi.',
        );
      }
    } catch (error) {
      _showMessage(
        error is BudgetServiceException
            ? error.message
            : 'Bütçe işlemi başarısız. Lütfen tekrar deneyin.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Widget _buildError() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.error_outline, size: 38),
            const SizedBox(height: 12),
            const Text(
              'Bütçe bilgileri yüklenemedi.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.refresh),
              label: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MonthlyBudgetModel?>(
      key: ValueKey(_budgetStream),
      stream: _budgetStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildError();
        }

        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final budget = snapshot.data;

        try {
          final result = BudgetCalculator.calculate(
            houseId: widget.houseId,
            summary: widget.summary,
            budget: budget,
          );

          return MonthlyBudgetCard(
            year: widget.summary.year,
            month: widget.summary.month,
            result: result,
            isOwner: widget.isOwner,
            busy: _busy,
            onEdit: () => _changeBudget(budget),
            onDelete: () => _changeBudget(budget, remove: true),
          );
        } on FormatException {
          return _buildError();
        }
      },
    );
  }
}

class MonthlyBudgetCard extends StatelessWidget {
  final int year;
  final int month;
  final BudgetCalculationResult result;
  final bool isOwner;
  final bool busy;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const MonthlyBudgetCard({
    super.key,
    required this.year,
    required this.month,
    required this.result,
    required this.isOwner,
    this.busy = false,
    this.onEdit,
    this.onDelete,
  });

  static const Color _headingColor = Color(0xFF29106A);
  static const Color _softBackground = Color(0xFFF5F2FC);

  Color _statusColor(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return switch (result.status) {
      BudgetStatus.notConfigured => colors.primary,
      BudgetStatus.normal => const Color(0xFF15803D),
      BudgetStatus.warning => const Color(0xFFD97706),
      BudgetStatus.reached => colors.error,
      BudgetStatus.exceeded => colors.error,
    };
  }

  IconData get _statusIcon {
    return switch (result.status) {
      BudgetStatus.notConfigured => Icons.info_outline,
      BudgetStatus.normal => Icons.check_circle_outline,
      BudgetStatus.warning => Icons.warning_amber_rounded,
      BudgetStatus.reached => Icons.warning_amber_rounded,
      BudgetStatus.exceeded => Icons.error_outline,
    };
  }

  Widget _buildAmount(
    BuildContext context, {
    required String label,
    required int amount,
    required Color color,
  }) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formatExpenseAmount(amount),
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatus(BuildContext context) {
    final theme = Theme.of(context);
    final color = _statusColor(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_statusIcon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.statusLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  result.message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnconfigured(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _softBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              Text(
                'Bu ayın toplam harcaması',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                formatExpenseAmount(result.spentKurus),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: _headingColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        _buildStatus(context),

        const SizedBox(height: 12),

        if (isOwner)
          FilledButton.icon(
            onPressed: busy ? null : onEdit,
            icon: const Icon(Icons.add_rounded, size: 19),
            label: const Text('Bütçe Belirle'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          )
        else
          Text(
            'Aylık bütçeyi ev yöneticisi belirleyebilir.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }

  Widget _buildConfigured(BuildContext context) {
    final theme = Theme.of(context);
    final color = _statusColor(context);

    final exceeded = result.status == BudgetStatus.exceeded;

    final usage = result.usagePercentage!
        .toStringAsFixed(1)
        .replaceAll('.', ',');

    final spentAmount = _buildAmount(
      context,
      label: 'Toplam harcama',
      amount: result.spentKurus,
      color: AppColors.primary,
    );

    final remainingAmount = _buildAmount(
      context,
      label: exceeded ? 'Bütçe aşımı' : 'Kalan bütçe',
      amount: exceeded ? result.exceededKurus! : result.remainingKurus!,
      color: exceeded ? theme.colorScheme.error : const Color(0xFF15803D),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Belirlenen bütçe',
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          formatExpenseAmount(result.budgetKurus!),
          style: theme.textTheme.headlineSmall?.copyWith(
            color: _headingColor,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 14),

        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 260) {
              return Column(
                children: [
                  spentAmount,
                  const SizedBox(height: 8),
                  remainingAmount,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: spentAmount),
                const SizedBox(width: 10),
                Expanded(child: remainingAmount),
              ],
            );
          },
        ),

        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: Text(
                'Bütçe kullanımı',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '%$usage',
              style: theme.textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            key: const ValueKey('budget-progress'),
            value: result.progressRatio,
            minHeight: 8,
            color: color,
            backgroundColor: AppColors.border,
          ),
        ),

        const SizedBox(height: 14),

        _buildStatus(context),

        if (isOwner) ...[
          const SizedBox(height: 12),

          const Divider(color: AppColors.border, height: 1),

          const SizedBox(height: 10),

          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Düzenle'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(0, 42),
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              TextButton.icon(
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline, size: 17),
                label: const Text('Kaldır'),
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: AppColors.primary.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border, width: 0.8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _softBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aylık bütçe',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: _headingColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 3),

                      Text(
                        '${_monthNames[month - 1]} $year',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            if (busy) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 12),
            ],

            if (result.hasBudget)
              _buildConfigured(context)
            else
              _buildUnconfigured(context),
          ],
        ),
      ),
    );
  }
}

class _BudgetAmountDialog extends StatefulWidget {
  final int year;
  final int month;
  final int? initialAmountKurus;

  const _BudgetAmountDialog({
    required this.year,
    required this.month,
    this.initialAmountKurus,
  });

  @override
  State<_BudgetAmountDialog> createState() => _BudgetAmountDialogState();
}

class _BudgetAmountDialogState extends State<_BudgetAmountDialog> {
  late final TextEditingController _controller;

  String? _error;

  @override
  void initState() {
    super.initState();

    final amount = widget.initialAmountKurus;

    _controller = TextEditingController(
      text: amount == null
          ? ''
          : '${amount ~/ 100},'
                '${(amount % 100).toString().padLeft(2, '0')}',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _parseAmount(String value) {
    final normalized = value.trim().replaceAll(',', '.');

    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(normalized)) {
      return null;
    }

    final parts = normalized.split('.');

    final whole = int.parse(parts.first);

    final fraction = parts.length == 2
        ? int.parse(parts.last.padRight(2, '0'))
        : 0;

    return whole * 100 + fraction;
  }

  void _submit() {
    final amount = _parseAmount(_controller.text);

    if (amount == null || amount <= 0) {
      setState(() {
        _error = 'Geçerli ve pozitif bir bütçe tutarı girin.';
      });
      return;
    }

    if (amount > MonthlyBudgetModel.maxAmountKurus) {
      setState(() {
        _error = 'Bütçe tutarı izin verilen sınırı aşıyor.';
      });
      return;
    }

    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(
        widget.initialAmountKurus == null ? 'Bütçe Belirle' : 'Bütçeyi Düzenle',
      ),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_monthNames[widget.month - 1]} ${widget.year}',
                style: theme.textTheme.titleMedium,
              ),

              const SizedBox(height: 14),

              const Text(
                'Bu ay için evinizin toplam harcama '
                'bütçesini belirleyin.',
              ),

              const SizedBox(height: 18),

              TextField(
                controller: _controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) {
                  if (_error != null) {
                    setState(() {
                      _error = null;
                    });
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Aylık bütçe tutarı',
                  hintText: '15000,00',
                  suffixText: 'TL',
                  errorText: _error,
                  errorMaxLines: 3,
                  border: const OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 18),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Bütçenin %80’ine ulaşıldığında uyarı '
                  'gösterilir. Bütçe belirlemek mevcut '
                  'harcama kayıtlarını değiştirmez.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.check),
          label: const Text('Kaydet'),
        ),
      ],
    );
  }
}

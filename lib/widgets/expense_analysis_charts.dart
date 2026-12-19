import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../algorithms/monthly_expense_analysis.dart';
import '../core/theme/app_colors.dart';
import '../models/expense_model.dart';
import '../screens/expenses/expense_list_view.dart';

const _headingColor = Color(0xFF29106A);
const _softBackground = Color(0xFFF5F2FC);
const _trackColor = Color(0xFFF0EDF6);

const _categoryColors = <ExpenseCategory, Color>{
  ExpenseCategory.rent: Color(0xFF7161C5),
  ExpenseCategory.bill: Color(0xFFEA580C),
  ExpenseCategory.groceries: Color(0xFF16A34A),
  ExpenseCategory.household: Color(0xFF2563EB),
  ExpenseCategory.other: Color(0xFF94A3B8),
};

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

String _categoryName(ExpenseCategory category) {
  return switch (category) {
    ExpenseCategory.rent => 'Kira',
    ExpenseCategory.bill => 'Faturalar',
    ExpenseCategory.groceries => 'Market',
    ExpenseCategory.household => 'Ev ihtiyaçları',
    ExpenseCategory.other => 'Diğer',
  };
}

String _billTypeName(BillType type) {
  return switch (type) {
    BillType.electricity => 'Elektrik',
    BillType.water => 'Su',
    BillType.naturalGas => 'Doğalgaz',
    BillType.internet => 'İnternet',
    BillType.maintenance => 'Aidat ve bakım',
    BillType.other => 'Diğer faturalar',
  };
}

String _percentage(double value) {
  return '%${value.toStringAsFixed(1).replaceAll('.', ',')}';
}

class ExpenseAnalysisCharts extends StatelessWidget {
  final MonthlyExpenseSummary summary;

  const ExpenseAnalysisCharts({super.key, required this.summary});

  Widget _buildCategoryChart(BuildContext context) {
    final theme = Theme.of(context);

    if (!summary.hasExpenses) {
      return const _ChartCard(
        title: 'Kategori dağılımı',
        icon: Icons.pie_chart_outline,
        child: _EmptyChart(message: 'Bu ay için harcama kaydı bulunmuyor.'),
      );
    }

    final categories =
        ExpenseCategory.values
            .where((category) => summary.categoryTotal(category) > 0)
            .toList()
          ..sort((first, second) {
            final comparison = summary
                .categoryTotal(second)
                .compareTo(summary.categoryTotal(first));

            if (comparison != 0) {
              return comparison;
            }

            return first.index.compareTo(second.index);
          });

    final values = categories.map(summary.categoryTotal).toList();

    final colors = categories
        .map((category) => _categoryColors[category]!)
        .toList();

    return _ChartCard(
      title: 'Kategori dağılımı',
      icon: Icons.pie_chart_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _softBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 94,
                  height: 94,
                  child: CustomPaint(
                    key: const ValueKey('category-donut-chart'),
                    painter: _CategoryDonutPainter(
                      values: values,
                      colors: colors,
                    ),
                  ),
                ),

                const SizedBox(width: 16),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Toplam harcama',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),

                      const SizedBox(height: 6),

                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatExpenseAmount(summary.totalKurus),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: _headingColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          for (final category in categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _CategoryAmountRow(
                label: _categoryName(category),
                amount: summary.categoryTotal(category),
                percentage: summary.categoryPercentage(category),
                color: _categoryColors[category]!,
              ),
            ),

          if (summary.highestCategory != null)
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: _softBackground,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: AppColors.primary,
                    size: 18,
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      'En fazla harcama yapılan kategori: '
                      '${_categoryName(summary.highestCategory!)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDailyChart(BuildContext context) {
    final theme = Theme.of(context);

    final values = [
      for (var day = 1; day <= summary.daysInMonth; day++)
        summary.dailyTotal(day),
    ];

    final maxAmount = values.fold<int>(
      0,
      (highest, value) => math.max(highest, value),
    );

    if (maxAmount == 0) {
      return const _ChartCard(
        title: 'Günlük harcamalar',
        icon: Icons.bar_chart,
        child: _EmptyChart(message: 'Günlük harcama verisi bulunmuyor.'),
      );
    }

    final highestDay = values.indexOf(maxAmount) + 1;

    final averageKurus = (summary.totalKurus / summary.daysInMonth).round();

    return _ChartCard(
      title: 'Günlük harcamalar',
      icon: Icons.bar_chart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_monthNames[summary.month - 1]} ${summary.year}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            formatExpenseAmount(maxAmount),
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            height: 140,
            child: CustomPaint(
              key: const ValueKey('daily-expense-chart'),
              painter: _DailyExpensePainter(
                values: values,
                maxAmount: maxAmount,
                barColor: AppColors.primary,
                gridColor: AppColors.border,
              ),
            ),
          ),

          const SizedBox(height: 6),

          SizedBox(
            width: double.infinity,
            height: MediaQuery.textScalerOf(context).scale(22),
            child: Stack(
              children: [
                for (final day in [1, 5, 10, 15, 20, 25, summary.daysInMonth])
                  Align(
                    alignment: Alignment(
                      (day - 0.5) * 2 / summary.daysInMonth - 1,
                      0,
                    ),
                    child: Text(
                      '$day',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.textHint,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _softBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _ChartInformationRow(
                  title: 'En yüksek harcama günü',
                  value: '$highestDay ${_monthNames[summary.month - 1]}',
                ),

                const SizedBox(height: 10),

                const Divider(height: 1, color: AppColors.border),

                const SizedBox(height: 10),

                _ChartInformationRow(
                  title: 'En yüksek günlük harcama',
                  value: formatExpenseAmount(maxAmount),
                ),

                const SizedBox(height: 10),

                const Divider(height: 1, color: AppColors.border),

                const SizedBox(height: 10),

                _ChartInformationRow(
                  title: 'Takvim günü başına ortalama',
                  value: formatExpenseAmount(averageKurus),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyComparison(BuildContext context) {
    final theme = Theme.of(context);

    final previousMonth = DateTime(summary.year, summary.month - 1);

    final previousLabel =
        '${_monthNames[previousMonth.month - 1]} '
        '${previousMonth.year}';

    final currentLabel =
        '${_monthNames[summary.month - 1]} '
        '${summary.year}';

    final maxAmount = math.max(summary.totalKurus, summary.previousTotalKurus);

    final change = summary.changePercentage;

    final changeColor = summary.changeKurus > 0
        ? theme.colorScheme.error
        : summary.changeKurus < 0
        ? const Color(0xFF15803D)
        : theme.colorScheme.onSurfaceVariant;

    final String changeText;

    if (change == null) {
      changeText =
          'Önceki ayın harcaması sıfır olduğu için '
          'yüzde değişimi hesaplanamadı.';
    } else if (change > 0) {
      changeText =
          'Önceki aya göre '
          '${_percentage(change)} artış';
    } else if (change < 0) {
      changeText =
          'Önceki aya göre '
          '${_percentage(change.abs())} azalış';
    } else {
      changeText = 'Önceki aya göre değişim yok.';
    }

    final now = DateTime.now();

    final isCurrentMonth =
        summary.year == now.year && summary.month == now.month;

    return _ChartCard(
      title: 'Aylık karşılaştırma',
      icon: Icons.show_chart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AmountBar(
            label: previousLabel,
            amount: summary.previousTotalKurus,
            maxAmount: maxAmount,
            color: const Color(0xFFB6B0D0),
          ),

          const SizedBox(height: 16),

          _AmountBar(
            label: currentLabel,
            amount: summary.totalKurus,
            maxAmount: maxAmount,
            color: AppColors.primary,
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: changeColor.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      summary.changeKurus > 0
                          ? Icons.trending_up
                          : summary.changeKurus < 0
                          ? Icons.trending_down
                          : Icons.trending_flat,
                      color: changeColor,
                      size: 22,
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        changeText,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: changeColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Divider(height: 1, color: changeColor.withValues(alpha: 0.15)),

                const SizedBox(height: 12),

                _ChartInformationRow(
                  title: 'Harcama farkı',
                  value: formatExpenseAmount(summary.changeKurus),
                ),
              ],
            ),
          ),

          if (isCurrentMonth) ...[
            const SizedBox(height: 12),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 17,
                  color: AppColors.textHint,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'İçinde bulunduğumuz ay henüz tamamlanmadı. '
                    'Karşılaştırma mevcut kayıtlar üzerinden yapılmaktadır.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBillChart(BuildContext context) {
    final theme = Theme.of(context);

    final types =
        BillType.values
            .where((type) => summary.billTypeTotal(type) > 0)
            .toList()
          ..sort((first, second) {
            final comparison = summary
                .billTypeTotal(second)
                .compareTo(summary.billTypeTotal(first));

            if (comparison != 0) {
              return comparison;
            }

            return first.index.compareTo(second.index);
          });

    if (types.isEmpty) {
      return const _ChartCard(
        title: 'Fatura türleri',
        icon: Icons.receipt_long,
        child: _EmptyChart(message: 'Bu ay için fatura harcaması bulunmuyor.'),
      );
    }

    final maxAmount = summary.billTypeTotal(types.first);

    final totalBills = summary.categoryTotal(ExpenseCategory.bill);

    return _ChartCard(
      title: 'Fatura türleri',
      icon: Icons.receipt_long,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _softBackground,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Toplam fatura harcaması',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        formatExpenseAmount(totalBills),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: _headingColor,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCEBDD),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: Color(0xFFEA580C),
                    size: 22,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          for (var index = 0; index < types.length; index++)
            Padding(
              padding: EdgeInsets.only(
                bottom: index == types.length - 1 ? 0 : 16,
              ),
              child: _AmountBar(
                label: _billTypeName(types[index]),
                amount: summary.billTypeTotal(types[index]),
                maxAmount: maxAmount,
                color: const Color(0xFFEA580C),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCategoryChart(context),
        const SizedBox(height: 14),
        _buildDailyChart(context),
        const SizedBox(height: 14),
        _buildMonthlyComparison(context),
        const SizedBox(height: 14),
        _buildBillChart(context),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _ChartCard({
    required this.title,
    required this.icon,
    required this.child,
  });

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
                  width: 39,
                  height: 39,
                  decoration: BoxDecoration(
                    color: _softBackground,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 21),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: _headingColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            child,
          ],
        ),
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  final String message;

  const _EmptyChart({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: _softBackground,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.bar_chart,
                size: 30,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartInformationRow extends StatelessWidget {
  final String title;
  final String value;

  const _ChartInformationRow({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),

        const SizedBox(width: 12),

        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: _headingColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryAmountRow extends StatelessWidget {
  final String label;
  final int amount;
  final double percentage;
  final Color color;

  const _CategoryAmountRow({
    required this.label,
    required this.amount,
    required this.percentage,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final ratio = (percentage / 100).clamp(0.0, 1.0).toDouble();

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),

            const SizedBox(width: 9),

            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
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
                      color: _headingColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 2),

                  Text(
                    _percentage(percentage),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textHint,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        SizedBox(
          width: double.infinity,
          height: 7,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: _trackColor),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: ratio,
                  child: ColoredBox(color: color),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AmountBar extends StatelessWidget {
  final String label;
  final int amount;
  final int maxAmount;
  final Color color;

  const _AmountBar({
    required this.label,
    required this.amount,
    required this.maxAmount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final ratio = maxAmount == 0
        ? 0.0
        : (amount / maxAmount).clamp(0.0, 1.0).toDouble();

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            const SizedBox(width: 8),

            Flexible(
              child: Text(
                formatExpenseAmount(amount),
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _headingColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            color: color,
            backgroundColor: _trackColor,
          ),
        ),
      ],
    );
  }
}

// Kategorilerin dairesel grafiğini çizer.
class _CategoryDonutPainter extends CustomPainter {
  final List<int> values;
  final List<Color> colors;

  _CategoryDonutPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (sum, value) => sum + value);

    if (total <= 0) return;

    final strokeWidth = math.min(size.width, size.height) * 0.17;

    final center = Offset(size.width / 2, size.height / 2);

    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    if (radius <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2;

    for (var index = 0; index < values.length; index++) {
      final value = values[index];

      if (value <= 0) continue;

      final sweepAngle = value / total * math.pi * 2;

      final paint = Paint()
        ..color = colors[index]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt
        ..isAntiAlias = true;

      canvas.drawArc(rect, startAngle, sweepAngle, false, paint);

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _CategoryDonutPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.colors != colors;
  }
}

// Günlük harcamaların sütun grafiğini çizer.
class _DailyExpensePainter extends CustomPainter {
  final List<int> values;
  final int maxAmount;
  final Color barColor;
  final Color gridColor;

  _DailyExpensePainter({
    required this.values,
    required this.maxAmount,
    required this.barColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || maxAmount <= 0) return;

    if (size.width <= 0 || size.height <= 0) return;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (var index = 0; index <= 4; index++) {
      final y = size.height * index / 4;

      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slotWidth = size.width / values.length;
    final barWidth = slotWidth * 0.68;

    final barPaint = Paint()
      ..color = barColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    for (var index = 0; index < values.length; index++) {
      final value = values[index];

      if (value <= 0) continue;

      final barHeight = value / maxAmount * size.height;

      final left = slotWidth * index + (slotWidth - barWidth) / 2;

      final rect = Rect.fromLTWH(
        left,
        size.height - barHeight,
        barWidth,
        barHeight,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DailyExpensePainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.maxAmount != maxAmount ||
        oldDelegate.barColor != barColor ||
        oldDelegate.gridColor != gridColor;
  }
}

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../algorithms/monthly_expense_analysis.dart';
import '../models/expense_model.dart';
import '../screens/expenses/expense_list_view.dart';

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

  // Kategori harcamalarını dairesel grafikle gösterir.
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
        children: [
          Center(
            child: SizedBox(
              width: 180,
              height: 180,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      key: const ValueKey('category-donut-chart'),
                      painter: _CategoryDonutPainter(
                        values: values,
                        colors: colors,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 116,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Toplam harcama',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatExpenseAmount(summary.totalKurus),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          for (final category in categories)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: _categoryColors[category],
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _categoryName(category),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatExpenseAmount(summary.categoryTotal(category)),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        _percentage(summary.categoryPercentage(category)),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (summary.highestCategory != null) ...[
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'En fazla harcama yapılan kategori: '
                    '${_categoryName(summary.highestCategory!)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // Seçilen ayın günlük harcama dağılımını gösterir.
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
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Text(
            formatExpenseAmount(maxAmount),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 150,
            child: CustomPaint(
              key: const ValueKey('daily-expense-chart'),
              painter: _DailyExpensePainter(
                values: values,
                maxAmount: maxAmount,
                barColor: theme.colorScheme.primary,
                gridColor: theme.colorScheme.outlineVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final day in [1, 5, 10, 15, 20, 25, summary.daysInMonth])
                Expanded(
                  child: Text(
                    '$day',
                    textAlign: day == 1
                        ? TextAlign.start
                        : day == summary.daysInMonth
                        ? TextAlign.end
                        : TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          _ChartInformationRow(
            title: 'En yüksek harcama günü',
            value: '$highestDay ${_monthNames[summary.month - 1]}',
          ),
          const SizedBox(height: 10),
          _ChartInformationRow(
            title: 'En yüksek günlük harcama',
            value: formatExpenseAmount(maxAmount),
          ),
          const SizedBox(height: 10),
          _ChartInformationRow(
            title: 'Takvim günü başına ortalama',
            value: formatExpenseAmount(averageKurus),
          ),
        ],
      ),
    );
  }

  // Mevcut ay ile önceki ayı karşılaştırır.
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AmountBar(
            label: previousLabel,
            amount: summary.previousTotalKurus,
            maxAmount: maxAmount,
            color: const Color(0xFF94A3B8),
          ),
          const SizedBox(height: 18),
          _AmountBar(
            label: currentLabel,
            amount: summary.totalKurus,
            maxAmount: maxAmount,
            color: theme.colorScheme.primary,
          ),
          const Divider(height: 32),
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
          _ChartInformationRow(
            title: 'Harcama farkı',
            value: formatExpenseAmount(summary.changeKurus),
          ),
          if (isCurrentMonth) ...[
            const SizedBox(height: 14),
            Text(
              'İçinde bulunduğumuz ay henüz tamamlanmadı. '
              'Karşılaştırma mevcut kayıtlar üzerinden yapılmaktadır.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  // Fatura harcamalarını alt türlerine göre gösterir.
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Toplam fatura harcaması', style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(
            formatExpenseAmount(totalBills),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          for (final type in types)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: _AmountBar(
                label: _billTypeName(type),
                amount: summary.billTypeTotal(type),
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
        const SizedBox(height: 16),
        _buildDailyChart(context),
        const SizedBox(height: 16),
        _buildMonthlyComparison(context),
        const SizedBox(height: 16),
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
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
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
        padding: const EdgeInsets.symmetric(vertical: 22),
        child: Column(
          children: [
            Icon(Icons.bar_chart, size: 42, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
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
        Expanded(child: Text(title, style: theme.textTheme.bodySmall)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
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
            Expanded(child: Text(label)),
            const SizedBox(width: 8),
            Text(
              formatExpenseAmount(amount),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 10,
            color: color,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

// Harcama kategorilerinin dairesel grafiğini çizer.
class _CategoryDonutPainter extends CustomPainter {
  final List<int> values;
  final List<Color> colors;

  _CategoryDonutPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<int>(0, (sum, value) => sum + value);

    if (total <= 0) return;

    const strokeWidth = 24.0;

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

    final barWidth = slotWidth * 0.65;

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
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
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

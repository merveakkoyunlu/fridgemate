import 'package:material_ui/material_ui.dart';

import '../../algorithms/debt_calculator.dart';
import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';

import 'expense_list_view.dart';
import '../../models/settlement_model.dart';
import 'settlement_history_view.dart';

class DebtSummaryView extends StatelessWidget {
  final String houseId;
  final String currentUserId;
  final List<ExpenseModel> expenses;
  final List<HouseMemberModel> members;
  final List<SettlementModel> settlements;

  final Widget? paymentRequests;
  final ValueChanged<DebtTransfer>? onReportPayment;
  final bool Function(DebtTransfer)? canReportPayment;

  const DebtSummaryView({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.expenses,
    required this.members,
    this.settlements = const [],
    this.paymentRequests,
    this.onReportPayment,
    this.canReportPayment,
  });

  String _memberName(String userId) {
    for (final member in members) {
      if (member.userId == userId) {
        return member.displayName;
      }
    }

    final shortId = userId.length > 8 ? userId.substring(0, 8) : userId;

    return 'Eski üye ($shortId)';
  }

  String _displayName(String userId) {
    final name = _memberName(userId);

    return userId == currentUserId ? '$name (Siz)' : name;
  }

  Color _balanceColor(BuildContext context, int balance) {
    final colors = Theme.of(context).colorScheme;

    if (balance > 0) {
      return const Color(0xFF15803D);
    }

    if (balance < 0) {
      return colors.error;
    }

    return colors.onSurfaceVariant;
  }

  String _balanceLabel(int balance) {
    if (balance > 0) return 'Alacaklı';
    if (balance < 0) return 'Borçlu';

    return 'Dengede';
  }

  String _signedAmount(int balance) {
    final amount = formatExpenseAmount(balance);

    return balance > 0 ? '+$amount' : amount;
  }

  Set<String> _calculationMemberIds() {
    return {
      currentUserId,
      for (final member in members) member.userId,
      for (final expense in expenses) ...[
        expense.paidBy,
        ...expense.participantIds,
      ],
      for (final settlement in settlements)
        if (settlement.isApproved) ...[
          settlement.fromUserId,
          settlement.toUserId,
        ],
    };
  }

  Widget _buildSummaryItem(
    BuildContext context, {
    required String label,
    required int amount,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.onPrimary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.onPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            formatExpenseAmount(amount),
            style: theme.textTheme.titleMedium?.copyWith(
              color: colors.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Kullanıcının kişisel borç ve alacak özetini gösterir.
  Widget _buildPersonalSummary(
    BuildContext context,
    DebtCalculationResult result,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final balance = result.balanceOf(currentUserId);

    final paid = result.paidAmounts[currentUserId] ?? 0;
    final share = result.shareAmounts[currentUserId] ?? 0;

    final label = balance > 0
        ? 'Net alacağınız'
        : balance < 0
        ? 'Net borcunuz'
        : 'Borç ve alacak durumunuz';

    final icon = balance > 0
        ? Icons.trending_up
        : balance < 0
        ? Icons.trending_down
        : Icons.check_circle_outline;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatExpenseAmount(balance.abs()),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: colors.onPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (balance == 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Borç ve alacağınız bulunmuyor.',
                        style: TextStyle(color: colors.onPrimary),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(icon, color: colors.onPrimary, size: 42),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildSummaryItem(
                  context,
                  label: 'Ödediğiniz tutar',
                  amount: paid,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildSummaryItem(
                  context,
                  label: 'Harcama payınız',
                  amount: share,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Ev üyesinin net bakiyesini gösterir.
  Widget _buildMemberCard(
    BuildContext context,
    String userId,
    DebtCalculationResult result,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final balance = result.balanceOf(userId);
    final paid = result.paidAmounts[userId] ?? 0;
    final share = result.shareAmounts[userId] ?? 0;

    final color = _balanceColor(context, balance);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: userId == currentUserId
              ? colors.primary
              : colors.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person_outline, color: colors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName(userId),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _balanceLabel(balance),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w500,
                        ),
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
                _signedAmount(balance),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ödediği tutar', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(formatExpenseAmount(paid)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Harcama payı', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(formatExpenseAmount(share)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransferPerson(
    BuildContext context, {
    required String userId,
    required bool isDebtor,
  }) {
    final theme = Theme.of(context);

    final color = isDebtor ? theme.colorScheme.error : const Color(0xFF15803D);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.person_outline, color: color),
        ),
        const SizedBox(height: 8),
        Text(
          _displayName(userId),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(isDebtor ? 'Borçlu' : 'Alacaklı', style: TextStyle(color: color)),
      ],
    );
  }

  // Sadeleştirilmiş ödeme önerisini gösterir.
  Widget _buildTransferCard(BuildContext context, DebtTransfer transfer) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isPersonal =
        transfer.fromUserId == currentUserId ||
        transfer.toUserId == currentUserId;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isPersonal ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildTransferPerson(
                    context,
                    userId: transfer.fromUserId,
                    isDebtor: true,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 20, left: 8, right: 8),
                  child: Icon(
                    Icons.arrow_forward,
                    color: colors.primary,
                    size: 30,
                  ),
                ),
                Expanded(
                  child: _buildTransferPerson(
                    context,
                    userId: transfer.toUserId,
                    isDebtor: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              formatExpenseAmount(transfer.amountKurus),
              style: theme.textTheme.titleLarge?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (isPersonal) ...[
              const SizedBox(height: 8),
              Text(
                transfer.fromUserId == currentUserId
                    ? 'Ödemeniz gereken tutar'
                    : 'Almanız gereken tutar',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (transfer.fromUserId == currentUserId &&
                onReportPayment != null &&
                members.any(
                  (member) => member.userId == transfer.toUserId,
                )) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: canReportPayment?.call(transfer) == true
                      ? () => onReportPayment!(transfer)
                      : null,
                  icon: const Icon(Icons.payments_outlined),
                  label: const Text('Ödeme Bildir'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBalancedState(BuildContext context) {
    final theme = Theme.of(context);
    const color = Color(0xFF15803D);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(Icons.check_circle_outline, color: color, size: 48),
          const SizedBox(height: 12),
          Text(
            'Tüm bakiyeler dengede',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Şu anda önerilen bir borç ödemesi bulunmuyor.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            const Text(
              'Borç ve alacak hesapları oluşturulamadı.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    late final DebtCalculationResult result;

    try {
      result = DebtCalculator.calculateWithSettlements(
        houseId: houseId,
        memberIds: _calculationMemberIds(),
        expenses: expenses,
        settlements: settlements,
      );
    } on FormatException {
      return _buildErrorState(context);
    }

    final userIds = result.balances.keys.toList()
      ..sort((first, second) {
        if (first == second) return 0;
        if (first == currentUserId) return -1;
        if (second == currentUserId) return 1;

        return _memberName(first).compareTo(_memberName(second));
      });

    final transfers = result.transfers.toList()
      ..sort((first, second) {
        final firstPersonal =
            first.fromUserId == currentUserId ||
            first.toUserId == currentUserId;

        final secondPersonal =
            second.fromUserId == currentUserId ||
            second.toUserId == currentUserId;

        if (firstPersonal != secondPersonal) {
          return firstPersonal ? -1 : 1;
        }

        return second.amountKurus.compareTo(first.amountKurus);
      });

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildPersonalSummary(context, result),
        const SizedBox(height: 12),
        ?paymentRequests,
        Text(
          'Bakiyeler tüm harcamalar ve onaylanan ödemeler üzerinden hesaplanır.',
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        Text(
          'Ev üyelerinin bakiyeleri',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        for (final userId in userIds) _buildMemberCard(context, userId, result),
        const SizedBox(height: 20),
        Text(
          'Önerilen ödemeler',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Karşılıklı borçlar sadeleştirilerek '
          'ödeme önerileri oluşturulur.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        if (transfers.isEmpty)
          _buildBalancedState(context)
        else
          for (final transfer in transfers)
            _buildTransferCard(context, transfer),

        SettlementHistoryView(
          currentUserId: currentUserId,
          settlements: settlements,
          members: members,
        ),

        const SizedBox(height: 16),
        Text(
          'Uygulama gerçek para transferi gerçekleştirmez.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

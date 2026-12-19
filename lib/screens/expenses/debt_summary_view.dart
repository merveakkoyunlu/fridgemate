import 'package:material_ui/material_ui.dart';

import '../../algorithms/debt_calculator.dart';
import '../../core/theme/app_colors.dart';
import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';
import '../../models/settlement_model.dart';

import 'expense_list_view.dart';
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

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: const Color(0xFF29106A),
      ),
    );
  }

  Widget _buildSummaryItem(
    BuildContext context, {
    required String label,
    required int amount,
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
          child: Icon(icon, color: AppColors.primaryDark, size: 20),
        ),

        const SizedBox(width: 8),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),

              const SizedBox(height: 4),

              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatExpenseAmount(amount),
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

  Widget _buildPersonalSummary(
    BuildContext context,
    DebtCalculationResult result,
  ) {
    final theme = Theme.of(context);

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
                                label,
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
                                  formatExpenseAmount(balance.abs()),
                                  style: theme.textTheme.headlineLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),

                              if (balance == 0) ...[
                                const SizedBox(height: 6),
                                const Text(
                                  'Borç ve alacağınız bulunmuyor.',
                                  style: TextStyle(
                                    color: AppColors.softLavender,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(width: 12),

                        Icon(icon, color: Colors.white, size: 44),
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
                  context,
                  label: 'Ödediğiniz tutar',
                  amount: paid,
                  icon: Icons.account_balance_wallet_outlined,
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
                  context,
                  label: 'Harcama payınız',
                  amount: share,
                  icon: Icons.layers_outlined,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMemberCard(
    BuildContext context,
    String userId,
    DebtCalculationResult result,
  ) {
    final theme = Theme.of(context);

    final balance = result.balanceOf(userId);
    final paid = result.paidAmounts[userId] ?? 0;
    final share = result.shareAmounts[userId] ?? 0;

    final color = _balanceColor(context, balance);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shadowColor: const Color(0x2055449C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: userId == currentUserId
              ? AppColors.secondary
              : AppColors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.softLavender,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.person_outline,
                    color: AppColors.primaryDark,
                    size: 23,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName(userId),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _balanceLabel(balance),
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                Flexible(
                  flex: 4,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      _signedAmount(balance),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ).copyWith(color: color),
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 22, color: AppColors.border),

            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ödediği tutar', style: theme.textTheme.bodySmall),

                      const SizedBox(height: 4),

                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatExpenseAmount(paid),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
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

                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          formatExpenseAmount(share),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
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
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.person_outline, color: color, size: 20),
        ),

        const SizedBox(height: 6),

        Text(
          _displayName(userId),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          isDebtor ? 'Borçlu' : 'Alacaklı',
          style: TextStyle(color: color, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildTransferCard(BuildContext context, DebtTransfer transfer) {
    final theme = Theme.of(context);

    final isPersonal =
        transfer.fromUserId == currentUserId ||
        transfer.toUserId == currentUserId;

    final showReport =
        transfer.fromUserId == currentUserId &&
        onReportPayment != null &&
        members.any((member) => member.userId == transfer.toUserId);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shadowColor: const Color(0x2055449C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isPersonal ? AppColors.secondary : AppColors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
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

                const Padding(
                  padding: EdgeInsets.only(top: 12, left: 8, right: 8),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primary,
                    size: 26,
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

            const Divider(height: 22, color: AppColors.border),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.softLavender.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    formatExpenseAmount(transfer.amountKurus),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF29106A),
                    ),
                    textAlign: TextAlign.center,
                  ),

                  if (isPersonal) ...[
                    const SizedBox(height: 4),

                    Text(
                      transfer.fromUserId == currentUserId
                          ? 'Ödemeniz gereken tutar'
                          : 'Almanız gereken tutar',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),

            if (showReport) ...[
              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: canReportPayment?.call(transfer) == true
                      ? () => onReportPayment!(transfer)
                      : null,
                  icon: const Icon(Icons.payments_outlined, size: 20),
                  label: const Text('Ödeme Bildir'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(fontWeight: FontWeight.w600),
                  ),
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

        _buildSectionTitle(context, 'Ev üyelerinin bakiyeleri'),

        const SizedBox(height: 12),

        for (final userId in userIds) _buildMemberCard(context, userId, result),

        const SizedBox(height: 20),

        _buildSectionTitle(context, 'Önerilen ödemeler'),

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

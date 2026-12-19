import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/settlement_model.dart';
import '../../models/house_member_model.dart';

import 'expense_list_view.dart';

class SettlementHistoryView extends StatelessWidget {
  final String currentUserId;
  final List<SettlementModel> settlements;
  final List<HouseMemberModel> members;

  const SettlementHistoryView({
    super.key,
    required this.currentUserId,
    required this.settlements,
    required this.members,
  });

  String _memberName(String userId) {
    for (final member in members) {
      if (member.userId == userId) {
        return userId == currentUserId
            ? '${member.displayName} (Siz)'
            : member.displayName;
      }
    }

    final shortId = userId.length > 8 ? userId.substring(0, 8) : userId;

    return 'Eski üye ($shortId)';
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$day.$month.${local.year} • $hour:$minute';
  }

  int get _totalSent {
    return settlements
        .where(
          (settlement) =>
              settlement.isApproved && settlement.fromUserId == currentUserId,
        )
        .fold<int>(0, (total, settlement) => total + settlement.amountKurus);
  }

  int get _totalReceived {
    return settlements
        .where(
          (settlement) =>
              settlement.isApproved && settlement.toUserId == currentUserId,
        )
        .fold<int>(0, (total, settlement) => total + settlement.amountKurus);
  }

  Widget _buildSummaryCard(
    BuildContext context, {
    required String title,
    required int amount,
    required IconData icon,
    required Color color,
  }) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 22),
          ),

          const SizedBox(height: 8),

          Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),

          const SizedBox(height: 6),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatExpenseAmount(amount),
              style: theme.textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard(BuildContext context, SettlementModel settlement) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final approved = settlement.isApproved;

    final statusColor = approved ? const Color(0xFF15803D) : colors.error;

    final isPersonal = settlement.involvesUser(currentUserId);

    return Card(
      key: ValueKey('settlement-${settlement.id}'),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    approved
                        ? Icons.check_circle_outline
                        : Icons.cancel_outlined,
                    color: statusColor,
                    size: 23,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    approved ? 'Onaylanan ödeme' : 'Reddedilen ödeme',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.softLavender.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Gönderen', style: theme.textTheme.bodySmall),

                        const SizedBox(height: 4),

                        Text(
                          _memberName(settlement.fromUserId),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.primaryDark,
                      size: 22,
                    ),
                  ),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Alıcı', style: theme.textTheme.bodySmall),

                        const SizedBox(height: 4),

                        Text(
                          _memberName(settlement.toUserId),
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatExpenseAmount(settlement.amountKurus),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF29106A),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    settlement.statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 24, color: AppColors.border),

            Text(
              'Bildirim: ${_formatDate(settlement.createdAt)}',
              style: theme.textTheme.bodySmall,
            ),

            if (settlement.resolvedAt != null) ...[
              const SizedBox(height: 6),

              Text(
                'Sonuç: ${_formatDate(settlement.resolvedAt!)}',
                style: theme.textTheme.bodySmall,
              ),
            ],

            const SizedBox(height: 8),

            Text(
              approved
                  ? 'Net bakiyelere yansıtıldı.'
                  : 'Borç ve alacak hesaplarını etkilemedi.',
              style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final history =
        settlements.where((settlement) => !settlement.isPending).toList()
          ..sort((first, second) {
            final dateComparison = second.resolvedAt!.compareTo(
              first.resolvedAt!,
            );

            if (dateComparison != 0) {
              return dateComparison;
            }

            return first.id.compareTo(second.id);
          });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),

        Text(
          'Ödeme geçmişi',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xFF29106A),
          ),
        ),

        const SizedBox(height: 6),

        Text(
          'Sonuçlandırılan borç ödeme bildirimleri',
          style: theme.textTheme.bodySmall,
        ),

        const SizedBox(height: 14),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildSummaryCard(
                context,
                title: 'Gönderdiğiniz ödeme',
                amount: _totalSent,
                icon: Icons.arrow_upward_rounded,
                color: AppColors.primaryDark,
              ),
            ),

            const SizedBox(width: 10),

            Expanded(
              child: _buildSummaryCard(
                context,
                title: 'Aldığınız ödeme',
                amount: _totalReceived,
                icon: Icons.arrow_downward_rounded,
                color: const Color(0xFF15803D),
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: Text(
                'Geçmiş işlemler',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: const Color(0xFF29106A),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            Text('${history.length} kayıt', style: theme.textTheme.bodySmall),
          ],
        ),

        const SizedBox(height: 12),

        if (history.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppColors.softLavender,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.history_rounded,
                    color: AppColors.primaryDark,
                    size: 30,
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'Henüz ödeme geçmişi bulunmuyor.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          )
        else
          for (final settlement in history)
            _buildPaymentCard(context, settlement),
      ],
    );
  }
}

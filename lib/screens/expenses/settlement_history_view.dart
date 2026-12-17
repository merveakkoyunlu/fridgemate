import 'package:material_ui/material_ui.dart';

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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(height: 10),
          Text(title, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(
            formatExpenseAmount(amount),
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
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
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isPersonal ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    approved
                        ? Icons.check_circle_outline
                        : Icons.cancel_outlined,
                    color: statusColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    approved ? 'Onaylanan ödeme' : 'Reddedilen ödeme',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Gönderen', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 5),
                      Text(_memberName(settlement.fromUserId)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward, color: colors.primary),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Alıcı', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 5),
                      Text(
                        _memberName(settlement.toUserId),
                        textAlign: TextAlign.end,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              formatExpenseAmount(settlement.amountKurus),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                settlement.statusLabel,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Divider(height: 24),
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
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Sonuçlandırılan borç ödeme bildirimleri',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildSummaryCard(
                context,
                title: 'Gönderdiğiniz ödeme',
                amount: _totalSent,
                icon: Icons.arrow_upward,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildSummaryCard(
                context,
                title: 'Aldığınız ödeme',
                amount: _totalReceived,
                icon: Icons.arrow_downward,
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
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text('${history.length} kayıt'),
          ],
        ),
        const SizedBox(height: 12),
        if (history.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.history,
                    color: theme.colorScheme.primary,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Henüz ödeme geçmişi bulunmuyor.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          for (final settlement in history)
            _buildPaymentCard(context, settlement),
      ],
    );
  }
}

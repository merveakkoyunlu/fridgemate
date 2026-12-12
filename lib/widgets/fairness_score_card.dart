import 'package:material_ui/material_ui.dart';

import '../algorithms/fairness_score.dart';

class FairnessScoreCard extends StatelessWidget {
  final FairnessScoreResult result;
  final String? currentUserId;

  const FairnessScoreCard({
    super.key,
    required this.result,
    this.currentUserId,
  });

  // ==================================================
  // 1. SAYI VE TARIH FORMATLAMA
  // ==================================================

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }

    return value.toStringAsFixed(1).replaceAll('.', ',');
  }

  String _formatPercentage(double value) {
    return '%${_formatNumber(value)}';
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day.$month.${date.year}';
  }

  String get _weekLabel {
    final end = result.weekEndExclusive;

    final lastDay = DateTime(end.year, end.month, end.day - 1);

    return '${_formatDate(result.weekStart)}'
        ' – ${_formatDate(lastDay)}';
  }

  // ==================================================
  // 2. KART BASLIGI
  // ==================================================

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.balance, color: theme.colorScheme.primary, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Haftalık Adalet Skoru', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                _weekLabel,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==================================================
  // 3. GENEL ADALET SKORU
  // ==================================================

  Widget _buildScore(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final score = result.score;

    if (score == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(
              Icons.insights_outlined,
              size: 40,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text('Veri Yok', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              result.members.isEmpty
                  ? 'Henüz ev üyesi bilgisi bulunmuyor.'
                  : 'Bu hafta henüz tamamlanan görev bulunmuyor.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            _formatPercentage(score),
            key: const ValueKey('fairness-score-value'),
            style: theme.textTheme.displaySmall?.copyWith(
              color: colors.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Haftalık katkı dengesi',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onPrimaryContainer,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (score / 100).clamp(0.0, 1.0).toDouble(),
              minHeight: 10,
              color: colors.primary,
              backgroundColor: colors.onPrimaryContainer.withValues(
                alpha: 0.12,
              ),
              semanticsLabel: 'Haftalık adalet skoru',
              semanticsValue: score.toStringAsFixed(1),
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 4. HAFTALIK KATKI OZETI
  // ==================================================

  Widget _buildMetric(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary(BuildContext context) {
    final idealWeight = result.idealWeightPerMember;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _buildMetric(
            context,
            label: 'Toplam katkı',
            value: '${result.totalCompletedWeight} puan',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMetric(
            context,
            label: 'İdeal kişi başı katkı',
            value: idealWeight == null
                ? '—'
                : '${_formatNumber(idealWeight)} puan',
          ),
        ),
      ],
    );
  }

  // ==================================================
  // 5. UYE KATKI GOSTERGESI
  // ==================================================

  Widget _buildContributionBar(
    BuildContext context,
    FairnessMemberResult member,
  ) {
    final colors = Theme.of(context).colorScheme;

    final actualShare = member.actualShare;

    if (actualShare == null) {
      return const SizedBox.shrink();
    }

    final actualValue = actualShare.clamp(0.0, 1.0).toDouble();

    final idealValue = member.idealShare.clamp(0.0, 1.0).toDouble();

    return SizedBox(
      height: 16,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: actualValue,
              minHeight: 8,
              color: colors.primary,
              backgroundColor: colors.surfaceContainerHighest,
              semanticsLabel: '${member.displayName} katkısı',
              semanticsValue: (actualValue * 100).toStringAsFixed(1),
            ),
          ),

          // Ideal katki payini gosteren isaret.
          Align(
            alignment: Alignment((idealValue * 2) - 1, 0),
            child: Container(
              width: 2,
              height: 16,
              decoration: BoxDecoration(
                color: colors.onSurface,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMember(BuildContext context, FairnessMemberResult member) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isCurrentUser = member.userId == currentUserId;

    final actualPercentage = member.actualPercentage;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        key: ValueKey('fairness-member-${member.userId}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: colors.primaryContainer,
                child: Icon(
                  Icons.person_outline,
                  color: colors.onPrimaryContainer,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isCurrentUser
                      ? '${member.displayName} (Siz)'
                      : member.displayName,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${member.completedWeight} puan',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (member.actualShare != null) ...[
            _buildContributionBar(context, member),
            const SizedBox(height: 6),
          ],

          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text(
                actualPercentage == null
                    ? 'Gerçek: —'
                    : 'Gerçek: ${_formatPercentage(actualPercentage)}',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                'İdeal: ${_formatPercentage(member.idealPercentage)}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 6. UYELERIN HAFTALIK KATKILARI
  // ==================================================

  Widget _buildMembers(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Üyelerin Haftalık Katkıları', style: theme.textTheme.titleMedium),

        const SizedBox(height: 8),

        if (result.members.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('Gösterilecek ev üyesi bulunmuyor.'),
          )
        else
          for (var index = 0; index < result.members.length; index++) ...[
            if (index > 0) const Divider(),

            _buildMember(context, result.members[index]),
          ],
      ],
    );
  }

  // ==================================================
  // 7. BILGILENDIRME
  // ==================================================

  Widget _buildExplanation(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 20, color: colors.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Adalet skoru yalnızca bu hafta tamamlanan '
            'görevlerin ağırlıklarına göre hesaplanır. '
            '100 puan eşit katkıyı ifade eder. '
            'Katkı çubuklarındaki çizgi ideal payı gösterir.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  // ==================================================
  // 8. ANA KART
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('fairness-score-card'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),

            const SizedBox(height: 20),

            _buildScore(context),

            const SizedBox(height: 16),

            _buildSummary(context),

            const SizedBox(height: 12),

            const Divider(),

            const SizedBox(height: 12),

            _buildMembers(context),

            const Divider(),

            const SizedBox(height: 12),

            _buildExplanation(context),
          ],
        ),
      ),
    );
  }
}

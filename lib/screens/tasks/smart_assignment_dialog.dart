import 'package:material_ui/material_ui.dart';

import '../../algorithms/smart_task_assignment.dart';
import '../../services/task_service.dart';

class SmartAssignmentDialog extends StatefulWidget {
  final String currentUserId;

  // Oneri ve kayit islemleri ust ekran tarafindan yonetilir.
  final Future<SmartAssignmentPreview> Function() onLoad;

  final Future<void> Function(SmartAssignmentPreview preview) onConfirm;

  const SmartAssignmentDialog({
    super.key,
    required this.currentUserId,
    required this.onLoad,
    required this.onConfirm,
  });

  @override
  State<SmartAssignmentDialog> createState() => _SmartAssignmentDialogState();
}

class _SmartAssignmentDialogState extends State<SmartAssignmentDialog> {
  SmartAssignmentPreview? _preview;

  bool _isLoading = true;
  bool _isSaving = false;

  String? _errorMessage;

  static const _dayNames = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  static const _monthNames = [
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

  // ==================================================
  // 1. BASLANGIC AYARLARI
  // ==================================================

  @override
  void initState() {
    super.initState();

    _loadPreview();
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();

    return '${localDate.day} '
        '${_monthNames[localDate.month - 1]} '
        '${localDate.year}, '
        '${_dayNames[localDate.weekday - 1]}';
  }

  String _memberLabel(AssignmentCandidate candidate) {
    if (candidate.member.userId == widget.currentUserId) {
      return '${candidate.member.displayName} (Siz)';
    }

    return candidate.member.displayName;
  }

  String _describeError(Object error) {
    if (error is TaskServiceException) {
      return error.message;
    }

    if (error is FormatException) {
      return error.message;
    }

    return 'Akıllı atama işlemi gerçekleştirilemedi. '
        'Lütfen tekrar deneyin.';
  }

  // ==================================================
  // 2. ATAMA ONERISINI GETIRME
  // ==================================================

  Future<void> _loadPreview() async {
    if (!mounted || _isSaving) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _preview = null;
    });

    try {
      final preview = await widget.onLoad();

      if (!mounted) {
        return;
      }

      setState(() {
        _preview = preview;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = _describeError(error);
      });
    }
  }

  // ==================================================
  // 3. ATAMA ONAYLAMA
  // ==================================================

  Future<void> _confirmAssignment() async {
    final preview = _preview;

    if (_isLoading ||
        _isSaving ||
        preview == null ||
        !preview.result.hasRecommendation) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await widget.onConfirm(preview);

      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
      });

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;

        // Basarisiz veya gecersiz oneri tekrar
        // onaylanamaz. Yeni oneri alinmalidir.
        _preview = null;

        _errorMessage = _describeError(error);
      });
    }
  }

  // ==================================================
  // 4. BILGILENDIRME BILESENI
  // ==================================================

  Widget _buildMessage({
    required BuildContext context,
    required String message,
    bool isError = false,
  }) {
    final colors = Theme.of(context).colorScheme;

    final color = isError ? colors.error : colors.primary;

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.info_outline,
              color: color,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: TextStyle(color: color)),
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 5. GOREV OZETI
  // ==================================================

  Widget _buildTaskSummary(
    BuildContext context,
    SmartAssignmentPreview preview,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(preview.task.title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Görev ağırlığı: '
            '${preview.task.weight} / 5 · '
            '${preview.task.weightLabel}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Son tarih: '
            '${_formatDate(preview.task.dueDate)}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 6. IS YUKU KARTLARI
  // ==================================================

  Widget _buildWorkloadStat({
    required BuildContext context,
    required String title,
    required int points,
    required Color color,
  }) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Text(
            '$points puan',
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 7. ONERILEN UYE KARTI
  // ==================================================

  Widget _buildRecommendation(
    BuildContext context,
    SmartAssignmentPreview preview,
    AssignmentCandidate candidate,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final projectedWeight = candidate.totalWeight + preview.task.weight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.primary.withValues(alpha: 0.20)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                child: const Icon(Icons.person_outline),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Önerilen üye', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 5),
                    Text(
                      _memberLabel(candidate),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildWorkloadStat(
                context: context,
                title: 'Mevcut haftalık yük',
                points: candidate.totalWeight,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildWorkloadStat(
                context: context,
                title: 'Atama sonrası tahmini yük',
                points: projectedWeight,
                color: colors.primary,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Text(
          'Bekleyen görev yükü: '
          '${candidate.workload.pendingWeight} puan',
          style: theme.textTheme.bodyMedium,
        ),

        const SizedBox(height: 6),

        Text(
          'Tamamlanan görev yükü: '
          '${candidate.workload.completedWeight} puan',
          style: theme.textTheme.bodyMedium,
        ),

        const SizedBox(height: 14),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              color: colors.primary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'İlk uygun gün: '
                '${_formatDate(candidate.firstAvailableDate)}',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        Text('Neden bu üye?', style: theme.textTheme.titleMedium),

        const SizedBox(height: 8),

        _buildMessage(
          context: context,
          message: preview.result.candidates.length == 1
              ? 'Görevin son tarihine kadar müsait olan '
                    'tek ev üyesidir.'
              : 'Müsait üyeler arasında en düşük haftalık '
                    'iş yüküne sahiptir. Eşitlik durumunda '
                    'son atama zamanı, ardından kullanıcı '
                    'kimliği dikkate alınır.',
        ),
      ],
    );
  }

  // ==================================================
  // 8. UYGUN ADAYLARIN LISTESI
  // ==================================================

  Widget _buildCandidates(
    BuildContext context,
    SmartAssignmentPreview preview,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final candidates = preview.result.candidates;

    final selectedId = preview.result.recommendedUserId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Uygun üyeler (${candidates.length})',
          style: theme.textTheme.titleMedium,
        ),

        const SizedBox(height: 10),

        for (final candidate in candidates)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: candidate.member.userId == selectedId
                      ? colors.primary
                      : colors.outline.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    candidate.member.userId == selectedId
                        ? Icons.check_circle_outline
                        : Icons.person_outline,
                    color: candidate.member.userId == selectedId
                        ? colors.primary
                        : colors.onSurfaceVariant,
                    size: 21,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      _memberLabel(candidate),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),

                  const SizedBox(width: 8),

                  Text(
                    '${candidate.totalWeight} puan',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ==================================================
  // 9. PENCERE ICERIGI
  // ==================================================

  Widget _buildContent(BuildContext context) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 18),
            Text(
              'Haftalık iş yükleri ve müsaitlik '
              'bilgileri değerlendiriliyor...',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return _buildMessage(
        context: context,
        message: _errorMessage!,
        isError: true,
      );
    }

    final preview = _preview;

    if (preview == null) {
      return _buildMessage(
        context: context,
        message: 'Atama önerisi alınamadı.',
        isError: true,
      );
    }

    final candidate = preview.result.recommendation;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildTaskSummary(context, preview),

        const SizedBox(height: 16),

        if (candidate == null)
          _buildMessage(context: context, message: preview.result.message)
        else ...[
          _buildRecommendation(context, preview, candidate),

          const SizedBox(height: 20),

          _buildCandidates(context, preview),

          const SizedBox(height: 10),

          _buildMessage(
            context: context,
            message:
                'Atama yalnızca sizin onayınızdan sonra '
                'kaydedilir. Onay sırasında öneri yeniden '
                'kontrol edilir.',
          ),
        ],

        if (_isSaving) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
        ],
      ],
    );
  }

  // ==================================================
  // 10. ANA AKILLI ATAMA PENCERESI
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final hasRecommendation = _preview?.result.hasRecommendation ?? false;

    return PopScope<bool>(
      canPop: !_isSaving,
      child: AlertDialog(
        scrollable: true,

        title: Row(
          children: [
            Icon(Icons.auto_awesome, color: colors.primary),
            const SizedBox(width: 10),
            const Expanded(child: Text('Akıllı Görev Atama')),
          ],
        ),

        content: SizedBox(width: 420, child: _buildContent(context)),

        actions: [
          TextButton(
            onPressed: _isSaving
                ? null
                : () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),

          if (hasRecommendation)
            FilledButton(
              onPressed: _isLoading || _isSaving ? null : _confirmAssignment,
              child: Text(_isSaving ? 'Atanıyor...' : 'Atamayı Onayla'),
            )
          else if (!_isLoading)
            FilledButton(
              onPressed: _isSaving ? null : _loadPreview,
              child: const Text('Yeni Öneri Al'),
            ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../models/house_member_model.dart';
import '../../models/task_model.dart';

class TaskAssignmentDialog extends StatefulWidget {
  final TaskModel task;

  final List<HouseMemberModel> members;

  final String currentUserId;

  // Null deger, gorev atamasinin kaldirilmasini ifade eder.
  final Future<void> Function(String? userId) onSave;

  const TaskAssignmentDialog({
    super.key,
    required this.task,
    required this.members,
    required this.currentUserId,
    required this.onSave,
  });

  @override
  State<TaskAssignmentDialog> createState() => _TaskAssignmentDialogState();
}

class _TaskAssignmentDialogState extends State<TaskAssignmentDialog> {
  late String? _selectedUserId;

  bool _isSaving = false;

  String? _errorMessage;

  static const _dayNames = {
    1: 'Pzt',
    2: 'Sal',
    3: 'Çar',
    4: 'Per',
    5: 'Cum',
    6: 'Cmt',
    7: 'Paz',
  };

  // ==================================================
  // 1. BASLANGIC AYARLARI
  // ==================================================

  @override
  void initState() {
    super.initState();

    // Mevcut gorev atamasi secili olarak acilir.
    _selectedUserId = widget.task.assignedTo;
  }

  // Ayni evdeki uyeleri tekrar eden kayitlardan arindirir.
  List<HouseMemberModel> get _members {
    final membersById = {
      for (final member in widget.members)
        if (member.houseId == widget.task.houseId) member.userId: member,
    };

    return membersById.values.toList();
  }

  // Mevcut atamadan farkli bir secim yapildi mi?
  bool get _hasChanges => _selectedUserId != widget.task.assignedTo;

  bool get _hasValidSelection =>
      _selectedUserId == null ||
      _members.any((member) => member.userId == _selectedUserId);

  bool get _canSave =>
      !_isSaving && widget.task.isPending && _hasChanges && _hasValidSelection;

  // ==================================================
  // 2. UYE BILGILERI
  // ==================================================

  String _memberLabel(HouseMemberModel member) {
    if (member.userId == widget.currentUserId) {
      return '${member.displayName} (Siz)';
    }

    return member.displayName;
  }

  String _availabilityLabel(HouseMemberModel member) {
    if (!member.hasAvailability) {
      return 'Müsaitlik günü belirtilmemiş';
    }

    final days = member.availableDays.map((day) => _dayNames[day]!).join(', ');

    return 'Müsait: $days';
  }

  // ==================================================
  // 3. UYE SECIMI
  // ==================================================

  void _selectMember(String? userId) {
    if (_isSaving || !widget.task.isPending) {
      return;
    }

    setState(() {
      _selectedUserId = userId;
      _errorMessage = null;
    });
  }

  // ==================================================
  // 4. GOREV ATAMASINI KAYDETME
  // ==================================================

  Future<void> _saveAssignment() async {
    if (!_canSave) {
      return;
    }

    final selectedUserId = _selectedUserId;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      // Atama islemi ust ekran tarafindan gerceklestirilir.
      await widget.onSave(selectedUserId);
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;

        _errorMessage =
            'Görev ataması kaydedilemedi. '
            'Lütfen tekrar deneyin.';
      });

      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isSaving = false;
    });

    // Basarili kayit sonrasinda pencere kapatilir.
    Navigator.of(context).pop(true);
  }

  // ==================================================
  // 5. GOREV BILGI KARTI
  // ==================================================

  Widget _buildTaskSummary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.assignment_outlined, color: colors.primary),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  widget.task.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Text(
            'Görev ağırlığı: '
            '${widget.task.weight} / 5 · '
            '${widget.task.weightLabel}',
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 6. UYE SECIM KARTI
  // ==================================================

  Widget _buildOption({
    required BuildContext context,
    required String? userId,
    required String title,
    required String subtitle,
    required IconData icon,
    bool isCurrentAssignment = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isSelected = _selectedUserId == userId;

    final isEnabled = !_isSaving && widget.task.isPending;

    final borderColor = isSelected
        ? colors.primary
        : colors.outline.withValues(alpha: 0.35);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        selected: isSelected,
        child: Material(
          color: isSelected
              ? colors.primary.withValues(alpha: 0.09)
              : colors.surface,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: borderColor, width: isSelected ? 1.5 : 1),
          ),

          clipBehavior: Clip.antiAlias,

          child: InkWell(
            onTap: isEnabled ? () => _selectMember(userId) : null,

            child: Padding(
              padding: const EdgeInsets.all(14),

              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Icon(
                    isSelected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: isSelected
                        ? colors.primary
                        : colors.onSurfaceVariant,
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          title,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? colors.primary
                                : colors.onSurface,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Text(
                          subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),

                        if (isCurrentAssignment) ...[
                          const SizedBox(height: 6),

                          Text(
                            'Mevcut atama',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  Icon(icon, color: colors.primary, size: 22),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==================================================
  // 7. BILGILENDIRME VE HATA MESAJLARI
  // ==================================================

  Widget _buildMessage({
    required BuildContext context,
    required String message,
    bool isError = false,
  }) {
    final colors = Theme.of(context).colorScheme;

    final color = isError ? colors.error : colors.primary;

    return Semantics(
      liveRegion: isError,

      child: Container(
        width: double.infinity,

        padding: const EdgeInsets.all(12),

        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Icon(
              isError ? Icons.error_outline : Icons.info_outline,
              color: color,
              size: 20,
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Text(
                message,
                style: TextStyle(color: color, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 8. ATAMA PENCERESI
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final members = _members;

    return PopScope<bool>(
      canPop: !_isSaving,

      child: AlertDialog(
        scrollable: true,

        title: Row(
          children: [
            Icon(Icons.people_outline, color: colors.primary),

            const SizedBox(width: 10),

            Expanded(
              child: Text(
                widget.task.isAssigned ? 'Atamayı Yönet' : 'Görev Ata',
              ),
            ),
          ],
        ),

        content: SizedBox(
          width: 420,

          child: Column(
            mainAxisSize: MainAxisSize.min,

            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              _buildTaskSummary(context),

              const SizedBox(height: 18),

              if (!widget.task.isPending) ...[
                _buildMessage(
                  context: context,
                  message:
                      'Tamamlanmış görevlerin ataması '
                      'değiştirilemez.',
                  isError: true,
                ),

                const SizedBox(height: 12),
              ],

              Text(
                'Görevin sorumlusunu seçin.',
                style: theme.textTheme.bodyMedium,
              ),

              const SizedBox(height: 14),

              // Atamayi kaldirma secenegi.
              _buildOption(
                context: context,
                userId: null,
                title: 'Atanmamış',
                subtitle: widget.task.isAssigned
                    ? 'Görev atamasını kaldır'
                    : 'Görevi atamadan bırak',
                icon: Icons.person_off_outlined,
                isCurrentAssignment: widget.task.isUnassigned,
              ),

              // Ev uyelerinin listesi.
              ...members.map(
                (member) => _buildOption(
                  context: context,
                  userId: member.userId,
                  title: _memberLabel(member),
                  subtitle: _availabilityLabel(member),
                  icon: Icons.person_outline,
                  isCurrentAssignment: widget.task.assignedTo == member.userId,
                ),
              ),

              if (members.isEmpty) ...[
                _buildMessage(
                  context: context,
                  message:
                      'Atama yapılabilecek ev üyesi '
                      'bulunamadı.',
                ),

                const SizedBox(height: 10),
              ],

              if (!_hasValidSelection) ...[
                _buildMessage(
                  context: context,
                  message:
                      'Mevcut görev sorumlusu üye '
                      'listesinde bulunamadı. '
                      'Lütfen yeni bir seçim yapın.',
                  isError: true,
                ),

                const SizedBox(height: 10),
              ],

              const SizedBox(height: 4),

              _buildMessage(
                context: context,
                message:
                    'Müsaitlik günleri seçim yapmanıza '
                    'yardımcı olmak için gösterilmektedir. '
                    'Bu işlem manuel görev atamasıdır.',
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 12),

                _buildMessage(
                  context: context,
                  message: _errorMessage!,
                  isError: true,
                ),
              ],

              if (_isSaving) ...[
                const SizedBox(height: 16),

                const LinearProgressIndicator(),
              ],
            ],
          ),
        ),

        actions: [
          TextButton(
            onPressed: _isSaving
                ? null
                : () {
                    Navigator.of(context).pop(false);
                  },

            child: const Text('İptal'),
          ),

          FilledButton(
            onPressed: _canSave ? _saveAssignment : null,

            child: Text(_isSaving ? 'Kaydediliyor...' : 'Atamayı Kaydet'),
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';
import '../../models/recurring_bill_model.dart';
import '../../models/upcoming_bill_model.dart';
import '../../services/recurring_bill_service.dart';

import 'expense_list_view.dart';
import 'upcoming_bill_form_dialog.dart';

const _headingColor = Color(0xFF29106A);
const _pageBackground = Color(0xFFF8F6FC);
const _softBackground = Color(0xFFF5F2FC);

class RecurringBillScreen extends StatefulWidget {
  final String houseId;
  final String currentUserId;
  final List<HouseMemberModel> members;

  const RecurringBillScreen({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.members,
  });

  @override
  State<RecurringBillScreen> createState() => _RecurringBillScreenState();
}

class _RecurringBillScreenState extends State<RecurringBillScreen> {
  late final RecurringBillService _service;

  late Stream<List<RecurringBillModel>> _templatesStream;

  bool _busy = false;

  bool get _isOwner {
    return widget.members.any(
      (member) => member.userId == widget.currentUserId && member.isOwner,
    );
  }

  @override
  void initState() {
    super.initState();

    _service = RecurringBillService();

    _templatesStream = _service.watchTemplates(widget.houseId);
  }

  void _retry() {
    setState(() {
      _templatesStream = _service.watchTemplates(widget.houseId);
    });
  }

  bool _canManage(RecurringBillModel template) {
    return _isOwner || template.createdBy == widget.currentUserId;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;

    setState(() {
      _busy = true;
    });

    try {
      await action();
    } catch (error) {
      _showMessage(
        error is RecurringBillServiceException
            ? error.message
            : 'Şablon işlemi başarısız. Tekrar deneyin.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // Şablonun dönemini ve fatura bilgilerini alır.
  Future<void> _openForm({RecurringBillModel? template}) async {
    if (template != null && !_canManage(template)) {
      return;
    }

    await _perform(() async {
      final now = DateTime.now();

      final schedule = await showDialog<_RecurringSchedule>(
        context: context,
        builder: (context) {
          return _RecurringScheduleDialog(
            initialYear: template?.startYear ?? now.year,
            initialMonth: template?.startMonth ?? now.month,
            initialDay: template?.dueDay ?? 15,
          );
        },
      );

      if (!mounted || schedule == null) return;

      final UpcomingBillModel? initialBill;

      if (template == null) {
        initialBill = null;
      } else {
        initialBill = UpcomingBillModel(
          id: template.id,
          houseId: template.houseId,
          title: template.title,
          billType: template.billType,
          amountKurus: template.amountKurus,
          participantIds: template.participantIds,
          dueDate: template.dueDateForMonth(
            template.startYear,
            template.startMonth,
          ),
          createdBy: template.createdBy,
          createdAt: template.createdAt,
          updatedAt: template.updatedAt,
        );
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return UpcomingBillFormDialog(
            members: widget.members,
            currentUserId: widget.currentUserId,
            bill: initialBill,
            isRecurringTemplate: true,
            onSave: (data) async {
              if (!mounted) {
                throw const RecurringBillServiceException(
                  'Şablon ekranı artık aktif değil.',
                );
              }

              if (template == null) {
                await _service.addTemplate(
                  houseId: widget.houseId,
                  title: data.title,
                  billType: data.billType,
                  amountKurus: data.amountKurus,
                  participantIds: data.participantIds,
                  dueDay: schedule.day,
                  startYear: schedule.year,
                  startMonth: schedule.month,
                );

                _showMessage('Fatura şablonu oluşturuldu.');
              } else {
                await _service.updateTemplate(
                  houseId: widget.houseId,
                  templateId: template.id,
                  title: data.title,
                  billType: data.billType,
                  amountKurus: data.amountKurus,
                  participantIds: data.participantIds,
                  dueDay: schedule.day,
                  startYear: schedule.year,
                  startMonth: schedule.month,
                );

                _showMessage('Fatura şablonu güncellendi.');
              }
            },
          );
        },
      );
    });
  }

  // Şablonu duraklatır veya yeniden etkinleştirir.
  Future<void> _toggleTemplate(RecurringBillModel template) async {
    if (!_canManage(template)) return;

    await _perform(() async {
      final newStatus = !template.isActive;

      await _service.setActive(
        houseId: widget.houseId,
        templateId: template.id,
        isActive: newStatus,
      );

      _showMessage(
        newStatus ? 'Şablon etkinleştirildi.' : 'Şablon duraklatıldı.',
      );
    });
  }

  // Şablonu kullanıcı onayıyla siler.
  Future<void> _deleteTemplate(RecurringBillModel template) async {
    if (!_canManage(template)) return;

    await _perform(() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Şablonu Sil'),
            content: Text(
              '"${template.title}" şablonunu silmek '
              'istediğinizden emin misiniz?\n\n'
              'Daha önce oluşturulmuş faturalar ve '
              'gider kayıtları silinmeyecektir.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(false);
                },
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
                child: const Text('Sil'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) return;

      await _service.deleteTemplate(
        houseId: widget.houseId,
        templateId: template.id,
      );

      _showMessage('Fatura şablonu silindi.');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground,

      appBar: AppBar(
        title: const Text(
          'Tekrarlanan Faturalar',
          style: TextStyle(color: _headingColor, fontWeight: FontWeight.w700),
        ),
        centerTitle: false,
        backgroundColor: _pageBackground,
        foregroundColor: _headingColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),

      body: StreamBuilder<List<RecurringBillModel>>(
        key: ValueKey(_templatesStream),
        stream: _templatesStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.error_outline,
                      size: 32,
                      color: AppColors.error,
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text('Fatura şablonları yüklenemedi.'),

                  const SizedBox(height: 12),

                  OutlinedButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar Dene'),
                  ),
                ],
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          return RecurringBillListView(
            templates: snapshot.data!,
            currentUserId: widget.currentUserId,
            isOwner: _isOwner,
            busy: _busy,
            onAdd: () => _openForm(),
            onEdit: (template) {
              _openForm(template: template);
            },
            onToggle: _toggleTemplate,
            onDelete: _deleteTemplate,
          );
        },
      ),
    );
  }
}

class RecurringBillListView extends StatelessWidget {
  final List<RecurringBillModel> templates;
  final String currentUserId;
  final bool isOwner;
  final bool busy;

  final VoidCallback onAdd;
  final ValueChanged<RecurringBillModel> onEdit;
  final ValueChanged<RecurringBillModel> onToggle;
  final ValueChanged<RecurringBillModel> onDelete;

  const RecurringBillListView({
    super.key,
    required this.templates,
    required this.currentUserId,
    required this.isOwner,
    required this.onAdd,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
    this.busy = false,
  });

  IconData _billIcon(BillType type) {
    return switch (type) {
      BillType.electricity => Icons.bolt_rounded,
      BillType.water => Icons.water_drop_outlined,
      BillType.naturalGas => Icons.local_fire_department_outlined,
      BillType.internet => Icons.wifi_rounded,
      BillType.maintenance => Icons.build_outlined,
      BillType.other => Icons.receipt_long_outlined,
    };
  }

  Color _billColor(BillType type) {
    return switch (type) {
      BillType.electricity => const Color(0xFFD97706),
      BillType.water => const Color(0xFF2563EB),
      BillType.naturalGas => const Color(0xFFEA580C),
      BillType.internet => AppColors.primary,
      BillType.maintenance => const Color(0xFF15803D),
      BillType.other => AppColors.textSecondary,
    };
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);

    final activeTemplates = templates
        .where((template) => template.isActive)
        .toList();

    final total = activeTemplates.fold<int>(
      0,
      (sum, template) => sum + template.amountKurus,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.bottomRight,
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
              right: -35,
              top: -68,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.13),
                ),
              ),
            ),

            Positioned(
              right: -20,
              bottom: -100,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Aylık aktif şablon toplamı',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.92),
                          ),
                        ),

                        const SizedBox(height: 8),

                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatExpenseAmount(total),
                            key: const ValueKey('recurring-template-total'),
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),

                        const SizedBox(height: 11),

                        Wrap(
                          spacing: 12,
                          runSpacing: 5,
                          children: [
                            Text(
                              '${activeTemplates.length} aktif şablon',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white,
                              ),
                            ),

                            Text(
                              '${templates.length - activeTemplates.length} '
                              'pasif şablon',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.90),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 12),

                  const Icon(
                    Icons.repeat_rounded,
                    size: 42,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        gradient: busy
            ? null
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
      ),
      child: FilledButton.icon(
        onPressed: busy ? null : onAdd,
        icon: const Icon(Icons.add_rounded, size: 21),
        label: const Text('Şablon Ekle'),
        style: FilledButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildStatus(BuildContext context, RecurringBillModel template) {
    final theme = Theme.of(context);

    final statusColor = template.isActive
        ? const Color(0xFF15803D)
        : theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        template.isActive ? 'Aktif' : 'Pasif',
        style: theme.textTheme.bodySmall?.copyWith(
          color: statusColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildInformation(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppColors.textSecondary),

        const SizedBox(width: 6),

        Flexible(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  ButtonStyle _actionStyle({bool destructive = false}) {
    final color = destructive ? AppColors.error : AppColors.primary;

    return TextButton.styleFrom(
      foregroundColor: color,
      backgroundColor: color.withValues(alpha: 0.06),
      minimumSize: const Size(0, 38),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: color.withValues(alpha: 0.12)),
      ),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    );
  }

  Widget _buildTemplateCard(BuildContext context, RecurringBillModel template) {
    final theme = Theme.of(context);

    final canManage = isOwner || template.createdBy == currentUserId;

    final startMonth = template.startMonth.toString().padLeft(2, '0');

    final color = _billColor(template.billType);

    return Card(
      key: ValueKey('recurring-template-${template.id}'),
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _billIcon(template.billType),
                    color: color,
                    size: 25,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        template.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        template.billTypeLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          formatExpenseAmount(template.amountKurus),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: _headingColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),

                      const SizedBox(height: 6),

                      _buildStatus(context, template),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 15),

            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                _buildInformation(
                  context,
                  icon: Icons.calendar_today_outlined,
                  text: 'Her ayın ${template.dueDay}. günü',
                ),

                _buildInformation(
                  context,
                  icon: Icons.event_outlined,
                  text: 'Başlangıç: $startMonth/${template.startYear}',
                ),

                _buildInformation(
                  context,
                  icon: Icons.people_outline,
                  text: '${template.participantCount} katılımcı',
                ),
              ],
            ),

            if (canManage) ...[
              const SizedBox(height: 14),

              const Divider(height: 1, color: AppColors.border),

              const SizedBox(height: 10),

              Wrap(
                spacing: 7,
                runSpacing: 7,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : () => onEdit(template),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Düzenle'),
                    style: _actionStyle(),
                  ),

                  TextButton.icon(
                    onPressed: busy ? null : () => onToggle(template),
                    icon: Icon(
                      template.isActive
                          ? Icons.pause_circle_outline
                          : Icons.play_circle_outline,
                      size: 17,
                    ),
                    label: Text(template.isActive ? 'Duraklat' : 'Etkinleştir'),
                    style: _actionStyle(),
                  ),

                  TextButton.icon(
                    onPressed: busy ? null : () => onDelete(template),
                    icon: const Icon(Icons.delete_outline, size: 17),
                    label: const Text('Sil'),
                    style: _actionStyle(destructive: true),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: AppColors.primary.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border, width: 0.8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Column(
          children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: _softBackground,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.repeat_rounded,
                size: 35,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(height: 15),

            Text(
              'Henüz fatura şablonu bulunmuyor.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: _headingColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDescription(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.textHint),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              'Şablonlar doğrudan harcama oluşturmaz. '
              'Oluşturulan faturalar ödeme yapıldıktan sonra '
              'giderlere dahil edilir.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
      children: [
        _buildSummary(context),

        const SizedBox(height: 14),

        _buildAddButton(),

        const SizedBox(height: 16),

        if (busy) ...[
          const LinearProgressIndicator(color: AppColors.primary),

          const SizedBox(height: 12),
        ],

        if (templates.isEmpty)
          _buildEmptyState(context)
        else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Fatura şablonları',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: _headingColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              Text(
                '${templates.length} kayıt',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          for (final template in templates)
            _buildTemplateCard(context, template),
        ],

        const SizedBox(height: 12),

        _buildDescription(context),
      ],
    );
  }
}

class _RecurringSchedule {
  final int year;
  final int month;
  final int day;

  const _RecurringSchedule({
    required this.year,
    required this.month,
    required this.day,
  });
}

class _RecurringScheduleDialog extends StatefulWidget {
  final int initialYear;
  final int initialMonth;
  final int initialDay;

  const _RecurringScheduleDialog({
    required this.initialYear,
    required this.initialMonth,
    required this.initialDay,
  });

  @override
  State<_RecurringScheduleDialog> createState() =>
      _RecurringScheduleDialogState();
}

class _RecurringScheduleDialogState extends State<_RecurringScheduleDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _yearController;
  late final TextEditingController _monthController;
  late final TextEditingController _dayController;

  @override
  void initState() {
    super.initState();

    _yearController = TextEditingController(text: '${widget.initialYear}');

    _monthController = TextEditingController(text: '${widget.initialMonth}');

    _dayController = TextEditingController(text: '${widget.initialDay}');
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();

    super.dispose();
  }

  String? _validateNumber(String? value, int minimum, int maximum) {
    final number = int.tryParse(value?.trim() ?? '');

    if (number == null || number < minimum || number > maximum) {
      return '$minimum–$maximum arasında değer girin.';
    }

    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop(
      _RecurringSchedule(
        year: int.parse(_yearController.text.trim()),
        month: int.parse(_monthController.text.trim()),
        day: int.parse(_dayController.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tekrarlama Ayarları'),
      content: SizedBox(
        width: 320,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _yearController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Başlangıç yılı',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    return _validateNumber(value, 1, 9999);
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _monthController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Başlangıç ayı (1–12)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    return _validateNumber(value, 1, 12);
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _dayController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Aylık ödeme günü (1–31)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    return _validateNumber(value, 1, 31);
                  },
                ),

                const SizedBox(height: 16),

                const Text(
                  'Seçilen ödeme günü ilgili ayda yoksa '
                  'ayın son günü kullanılacaktır.',
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),

        FilledButton(onPressed: _submit, child: const Text('Devam Et')),
      ],
    );
  }
}

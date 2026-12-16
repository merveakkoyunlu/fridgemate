import 'package:material_ui/material_ui.dart';

import '../../models/house_member_model.dart';
import '../../models/recurring_bill_model.dart';
import '../../models/upcoming_bill_model.dart';
import '../../services/recurring_bill_service.dart';

import 'expense_list_view.dart';
import 'upcoming_bill_form_dialog.dart';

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
      appBar: AppBar(title: const Text('Tekrarlanan Faturalar')),
      body: StreamBuilder<List<RecurringBillModel>>(
        key: ValueKey(_templatesStream),
        stream: _templatesStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48),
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
            return const Center(child: CircularProgressIndicator());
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

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final activeTemplates = templates
        .where((template) => template.isActive)
        .toList();

    final total = activeTemplates.fold<int>(
      0,
      (sum, template) => sum + template.amountKurus,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Aylık aktif şablon toplamı',
            style: TextStyle(color: colors.onPrimary),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatExpenseAmount(total),
              key: const ValueKey('recurring-template-total'),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${activeTemplates.length} aktif şablon',
            style: TextStyle(color: colors.onPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            '${templates.length - activeTemplates.length} '
            'pasif şablon',
            style: TextStyle(color: colors.onPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateCard(BuildContext context, RecurringBillModel template) {
    final theme = Theme.of(context);

    final canManage = isOwner || template.createdBy == currentUserId;

    final statusColor = template.isActive
        ? const Color(0xFF15803D)
        : theme.colorScheme.onSurfaceVariant;

    final startMonth = template.startMonth.toString().padLeft(2, '0');

    return Card(
      key: ValueKey('recurring-template-${template.id}'),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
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
                Icon(Icons.repeat, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    template.title,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  template.isActive ? 'Aktif' : 'Pasif',
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(template.billTypeLabel),
            const SizedBox(height: 8),
            Text(
              formatExpenseAmount(template.amountKurus),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text('Her ayın ${template.dueDay}. günü'),
            const SizedBox(height: 6),
            Text('Başlangıç: $startMonth/${template.startYear}'),
            const SizedBox(height: 6),
            Text(
              '${template.participantCount} katılımcı',
              style: theme.textTheme.bodySmall,
            ),
            if (canManage) ...[
              const Divider(),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : () => onEdit(template),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Düzenle'),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : () => onToggle(template),
                    icon: Icon(
                      template.isActive
                          ? Icons.pause_circle_outline
                          : Icons.play_circle_outline,
                    ),
                    label: Text(template.isActive ? 'Duraklat' : 'Etkinleştir'),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : () => onDelete(template),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Sil'),
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummary(context),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: busy ? null : onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Şablon Ekle'),
        ),
        const SizedBox(height: 16),
        if (busy) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        if (templates.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(Icons.repeat, size: 48),
                SizedBox(height: 16),
                Text('Henüz fatura şablonu bulunmuyor.'),
              ],
            ),
          )
        else
          for (final template in templates)
            _buildTemplateCard(context, template),
        const SizedBox(height: 12),
        const Text(
          'Şablonlar doğrudan harcama oluşturmaz. '
          'Oluşturulan faturalar ödeme yapıldıktan sonra '
          'giderlere dahil edilir.',
          textAlign: TextAlign.center,
        ),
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

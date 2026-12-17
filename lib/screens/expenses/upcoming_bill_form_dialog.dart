import 'package:material_ui/material_ui.dart';

import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';
import '../../models/upcoming_bill_model.dart';

String formatUpcomingBillDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');

  return '$day.$month.${date.year}';
}

String _billTypeName(BillType type) {
  return switch (type) {
    BillType.electricity => 'Elektrik',
    BillType.water => 'Su',
    BillType.naturalGas => 'Doğalgaz',
    BillType.internet => 'İnternet',
    BillType.maintenance => 'Aidat ve bakım',
    BillType.other => 'Diğer',
  };
}

class UpcomingBillFormData {
  final String title;
  final BillType billType;
  final int amountKurus;
  final List<String> participantIds;
  final DateTime dueDate;

  const UpcomingBillFormData({
    required this.title,
    required this.billType,
    required this.amountKurus,
    required this.participantIds,
    required this.dueDate,
  });
}

class UpcomingBillFormDialog extends StatefulWidget {
  final List<HouseMemberModel> members;
  final String currentUserId;
  final UpcomingBillModel? bill;
  final bool isRecurringTemplate;
  final Future<void> Function(UpcomingBillFormData) onSave;

  const UpcomingBillFormDialog({
    super.key,
    required this.members,
    required this.currentUserId,
    required this.onSave,
    this.bill,
    this.isRecurringTemplate = false,
  });

  @override
  State<UpcomingBillFormDialog> createState() => _UpcomingBillFormDialogState();
}

class _UpcomingBillFormDialogState extends State<UpcomingBillFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;

  late BillType _billType;
  late DateTime _dueDate;
  late Set<String> _participantIds;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    final bill = widget.bill;
    final now = DateTime.now();

    _titleController = TextEditingController(text: bill?.title ?? '');

    final amount = bill?.amountKurus;

    _amountController = TextEditingController(
      text: amount == null
          ? ''
          : '${amount ~/ 100},'
                '${(amount % 100).toString().padLeft(2, '0')}',
    );

    _billType = bill?.billType ?? BillType.electricity;

    final date = bill?.dueDate ?? now;

    _dueDate = DateTime(date.year, date.month, date.day);

    _participantIds = bill != null
        ? bill.participantIds.toSet()
        : widget.members.length <= ExpenseModel.maxParticipants
        ? widget.members.map((member) => member.userId).toSet()
        : {widget.currentUserId};
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();

    super.dispose();
  }

  int? _parseAmount() {
    final value = _amountController.text.trim().replaceAll(',', '.');

    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(value)) {
      return null;
    }

    final parts = value.split('.');

    final whole = int.parse(parts.first);

    final fraction = parts.length == 2
        ? int.parse(parts.last.padRight(2, '0'))
        : 0;

    return whole * 100 + fraction;
  }

  Future<void> _chooseDate() async {
    if (_saving || widget.isRecurringTemplate) return;

    final date = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: _dueDate.year < 2000
          ? DateTime(_dueDate.year)
          : DateTime(2000),
      lastDate: _dueDate.year > 2100
          ? DateTime(_dueDate.year, 12, 31)
          : DateTime(2100, 12, 31),
      helpText: 'Son ödeme tarihini seçin',
    );

    if (!mounted || date == null) return;

    setState(() {
      _dueDate = date;
    });
  }

  void _showError(String message) {
    setState(() {
      _error = message;
    });
  }

  Future<void> _submit() async {
    if (_saving) return;

    final title = _titleController.text.trim();
    final amount = _parseAmount();

    if (title.isEmpty || title.length > ExpenseModel.maxTitleLength) {
      _showError('Geçerli bir fatura başlığı girin.');
      return;
    }

    if (amount == null || amount <= 0 || amount > ExpenseModel.maxAmountKurus) {
      _showError('Geçerli ve pozitif bir fatura tutarı girin.');
      return;
    }

    if (_participantIds.isEmpty ||
        _participantIds.length > ExpenseModel.maxParticipants) {
      _showError(
        'En az bir, en fazla '
        '${ExpenseModel.maxParticipants} katılımcı seçin.',
      );

      return;
    }

    final currentMembers = widget.members
        .map((member) => member.userId)
        .toSet();

    if (!currentMembers.containsAll(_participantIds)) {
      _showError('Eski ev üyelerini katılımcı listesinden çıkarın.');

      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.onSave(
        UpcomingBillFormData(
          title: title,
          billType: _billType,
          amountKurus: amount,
          participantIds: _participantIds.toList()..sort(),
          dueDate: _dueDate,
        ),
      );

      if (!mounted) return;

      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;

      _showError(error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  String get _dialogTitle {
    if (widget.isRecurringTemplate) {
      return widget.bill == null ? 'Şablon Ekle' : 'Şablonu Düzenle';
    }

    return widget.bill == null ? 'Fatura Ekle' : 'Faturayı Düzenle';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final memberIds = widget.members.map((member) => member.userId).toSet();

    final formerMembers = _participantIds
        .where((id) => !memberIds.contains(id))
        .toList();

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(_dialogTitle),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _titleController,
                  enabled: !_saving,
                  maxLength: ExpenseModel.maxTitleLength,
                  decoration: const InputDecoration(
                    labelText: 'Fatura başlığı',
                    hintText: 'Elektrik faturası',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Fatura türü', style: theme.textTheme.titleSmall),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final type in BillType.values)
                      ChoiceChip(
                        label: Text(_billTypeName(type)),
                        selected: _billType == type,
                        onSelected: _saving
                            ? null
                            : (_) {
                                setState(() {
                                  _billType = type;
                                });
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _amountController,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: widget.isRecurringTemplate
                        ? 'Aylık fatura tutarı'
                        : 'Fatura tutarı',
                    suffixText: 'TL',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                if (!widget.isRecurringTemplate) ...[
                  Text('Son ödeme tarihi', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : _chooseDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(formatUpcomingBillDate(_dueDate)),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                Text(
                  'Faturayı paylaşacak üyeler',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final member in widget.members)
                      FilterChip(
                        label: Text(
                          member.userId == widget.currentUserId
                              ? '${member.displayName} (Siz)'
                              : member.displayName,
                        ),
                        selected: _participantIds.contains(member.userId),
                        onSelected: _saving
                            ? null
                            : (selected) {
                                setState(() {
                                  if (selected) {
                                    _participantIds.add(member.userId);
                                  } else {
                                    _participantIds.remove(member.userId);
                                  }
                                });
                              },
                      ),
                    for (final id in formerMembers)
                      FilterChip(
                        label: Text('Eski üye ($id)'),
                        selected: true,
                        onSelected: _saving
                            ? null
                            : (_) {
                                setState(() {
                                  _participantIds.remove(id);
                                });
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  widget.isRecurringTemplate
                      ? 'Bu şablon aylık bekleyen fatura '
                            'oluşturmak için kullanılır. '
                            'Doğrudan harcama kaydı oluşturmaz.'
                      : 'Bu fatura ödendi olarak işaretlenene kadar '
                            'harcama ve borç hesaplarına dahil edilmez.',
                  style: theme.textTheme.bodySmall,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                if (_saving) ...[
                  const SizedBox(height: 14),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Vazgeç'),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: const Icon(Icons.check),
            label: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

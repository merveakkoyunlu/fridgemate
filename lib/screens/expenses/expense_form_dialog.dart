import 'package:material_ui/material_ui.dart';

import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';
import '../../services/expense_service.dart';

import 'expense_list_view.dart';

class ExpenseFormData {
  final String title;
  final ExpenseCategory category;
  final BillType? billType;
  final int amountKurus;
  final String paidBy;
  final List<String> participantIds;
  final DateTime expenseDate;
  final DateTime? dueDate;

  const ExpenseFormData({
    required this.title,
    required this.category,
    required this.billType,
    required this.amountKurus,
    required this.paidBy,
    required this.participantIds,
    required this.expenseDate,
    required this.dueDate,
  });
}

class ExpenseFormDialog extends StatefulWidget {
  final List<HouseMemberModel> members;
  final String currentUserId;
  final ExpenseModel? expense;
  final ExpenseCategory? initialCategory;
  final Future<void> Function(ExpenseFormData data) onSave;

  const ExpenseFormDialog({
    super.key,
    required this.members,
    required this.currentUserId,
    required this.onSave,
    this.expense,
    this.initialCategory,
  });

  @override
  State<ExpenseFormDialog> createState() => _ExpenseFormDialogState();
}

class _ExpenseFormDialogState extends State<ExpenseFormDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;

  late ExpenseCategory _category;
  BillType? _billType;
  String? _paidBy;

  late Set<String> _participants;

  late DateTime _expenseDate;
  DateTime? _dueDate;

  bool _saving = false;
  String? _errorMessage;

  bool get _isEditing => widget.expense != null;

  @override
  void initState() {
    super.initState();

    final expense = widget.expense;

    _titleController = TextEditingController(text: expense?.title ?? '');

    _amountController = TextEditingController(
      text: expense == null
          ? ''
          : '${expense.amountKurus ~/ 100},'
                '${(expense.amountKurus % 100).toString().padLeft(2, '0')}',
    );

    _category =
        expense?.category ??
        widget.initialCategory ??
        ExpenseCategory.groceries;

    _billType = expense?.billType;

    _paidBy = expense?.paidBy ?? widget.currentUserId;

    _participants = expense != null
        ? expense.participantIds.toSet()
        : widget.members.length <= ExpenseModel.maxParticipants
        ? widget.members.map((member) => member.userId).toSet()
        : {widget.currentUserId};

    _expenseDate = expense?.expenseDate.toLocal() ?? DateTime.now();

    _dueDate = expense?.dueDate?.toLocal();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  String _categoryLabel(ExpenseCategory category) {
    return switch (category) {
      ExpenseCategory.rent => 'Kira',
      ExpenseCategory.bill => 'Fatura',
      ExpenseCategory.groceries => 'Market',
      ExpenseCategory.household => 'Ev ihtiyaçları',
      ExpenseCategory.other => 'Diğer',
    };
  }

  IconData _categoryIcon(ExpenseCategory category) {
    return switch (category) {
      ExpenseCategory.rent => Icons.home_outlined,
      ExpenseCategory.bill => Icons.receipt_long_outlined,
      ExpenseCategory.groceries => Icons.shopping_cart_outlined,
      ExpenseCategory.household => Icons.chair_outlined,
      ExpenseCategory.other => Icons.more_horiz,
    };
  }

  String _billTypeLabel(BillType billType) {
    return switch (billType) {
      BillType.electricity => 'Elektrik',
      BillType.water => 'Su',
      BillType.naturalGas => 'Doğalgaz',
      BillType.internet => 'İnternet',
      BillType.maintenance => 'Aidat',
      BillType.other => 'Diğer',
    };
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day.$month.${date.year}';
  }

  // TL girişini yuvarlama hatası olmadan kuruşa dönüştürür.
  int? _parseAmount(String text) {
    final normalized = text.trim().replaceAll(',', '.');

    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(normalized)) {
      return null;
    }

    final parts = normalized.split('.');

    final whole = int.parse(parts.first);

    final fraction = parts.length == 2
        ? int.parse(parts.last.padRight(2, '0'))
        : 0;

    final amount = whole * 100 + fraction;

    if (amount <= 0 || amount > ExpenseModel.maxAmountKurus) {
      return null;
    }

    return amount;
  }

  Future<void> _selectDate({required bool isDueDate}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final firstDate = DateTime(1900);
    final lastDate = isDueDate ? DateTime(2200, 12, 31) : today;

    final selected = isDueDate ? _dueDate ?? today : _expenseDate;

    final initialDate = selected.isBefore(firstDate)
        ? firstDate
        : selected.isAfter(lastDate)
        ? lastDate
        : selected;

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (!mounted || date == null) return;

    setState(() {
      if (isDueDate) {
        _dueDate = date;
      } else {
        _expenseDate = date;
      }
    });
  }

  void _showError(String message) {
    setState(() {
      _errorMessage = message;
    });
  }

  Future<void> _save() async {
    if (_saving) return;

    final title = _titleController.text.trim();
    final amount = _parseAmount(_amountController.text);

    if (title.isEmpty || title.length > ExpenseModel.maxTitleLength) {
      _showError('Gider adı 1 ile 100 karakter arasında olmalıdır.');
      return;
    }

    if (_category == ExpenseCategory.bill && _billType == null) {
      _showError('Lütfen fatura türünü seçin.');
      return;
    }

    if (amount == null) {
      _showError('Geçerli bir tutar girin. Örnek: 150,50');
      return;
    }

    final memberIds = widget.members.map((member) => member.userId).toSet();

    if (_paidBy == null || !memberIds.contains(_paidBy)) {
      _showError('Lütfen geçerli bir ödeyen kişi seçin.');
      return;
    }

    if (_participants.isEmpty ||
        _participants.length > ExpenseModel.maxParticipants) {
      _showError('En az 1, en fazla 8 katılımcı seçilmelidir.');
      return;
    }

    if (!memberIds.containsAll(_participants)) {
      _showError('Katılımcılar arasında artık ev üyesi olmayan kişiler var.');
      return;
    }

    final now = DateTime.now();

    final tomorrow = DateTime(now.year, now.month, now.day + 1);

    if (!_expenseDate.isBefore(tomorrow)) {
      _showError('Gerçekleşmiş gider tarihi gelecekte olamaz.');
      return;
    }

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      await widget.onSave(
        ExpenseFormData(
          title: title,
          category: _category,
          billType: _category == ExpenseCategory.bill ? _billType : null,
          amountKurus: amount,
          paidBy: _paidBy!,
          participantIds: _participants.toList()..sort(),
          expenseDate: _expenseDate,
          dueDate: _dueDate,
        ),
      );

      if (!mounted) return;

      setState(() {
        _saving = false;
      });

      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _saving = false;

        _errorMessage =
            error is ExpenseServiceException || error is FormatException
            ? error.toString()
            : 'Gider kaydedilemedi. Lütfen tekrar deneyin.';
      });
    }
  }

  Widget _buildCategories() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final category in ExpenseCategory.values)
          ChoiceChip(
            avatar: Icon(_categoryIcon(category), size: 18),
            label: Text(_categoryLabel(category)),
            selected: _category == category,
            onSelected: _saving
                ? null
                : (selected) {
                    if (!selected) return;

                    setState(() {
                      _category = category;

                      if (category != ExpenseCategory.bill) {
                        _billType = null;
                      }

                      _errorMessage = null;
                    });
                  },
          ),
      ],
    );
  }

  Widget _buildBillTypes() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final type in BillType.values)
          ChoiceChip(
            label: Text(_billTypeLabel(type)),
            selected: _billType == type,
            onSelected: _saving
                ? null
                : (selected) {
                    if (!selected) return;

                    setState(() {
                      _billType = type;
                    });
                  },
          ),
      ],
    );
  }

  Widget _buildShareSummary(BuildContext context) {
    final amount = _parseAmount(_amountController.text);

    if (amount == null || _participants.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    final participants = _participants.toList()..sort();

    final baseShare = amount ~/ participants.length;
    final remainder = amount % participants.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paylaşım özeti', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          for (final member in widget.members)
            if (participants.contains(member.userId))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(member.displayName)),
                    Text(
                      formatExpenseAmount(
                        baseShare +
                            (participants.indexOf(member.userId) < remainder
                                ? 1
                                : 0),
                      ),
                    ),
                  ],
                ),
              ),
          const Divider(),
          Row(
            children: [
              const Expanded(child: Text('Toplam')),
              Text(
                formatExpenseAmount(amount),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final memberIds = widget.members.map((member) => member.userId).toSet();

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(_isEditing ? 'Gideri Düzenle' : 'Yeni Gider Ekle'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Gider kategorisi', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                _buildCategories(),
                if (_category == ExpenseCategory.bill) ...[
                  const SizedBox(height: 16),
                  Text('Fatura türü', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  _buildBillTypes(),
                ],
                const SizedBox(height: 18),
                TextField(
                  controller: _titleController,
                  enabled: !_saving,
                  maxLength: ExpenseModel.maxTitleLength,
                  decoration: const InputDecoration(
                    labelText: 'Gider adı',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountController,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Tutar',
                    hintText: '150,50',
                    suffixText: 'TL',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Ödeyen kişi', style: theme.textTheme.titleSmall),
                DropdownButton<String>(
                  isExpanded: true,
                  value: memberIds.contains(_paidBy) ? _paidBy : null,
                  hint: const Text('Ödeyen kişiyi seçin'),
                  items: [
                    for (final member in widget.members)
                      DropdownMenuItem(
                        value: member.userId,
                        child: Text(member.displayName),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          setState(() {
                            _paidBy = value;
                          });
                        },
                ),
                const SizedBox(height: 16),
                Text(
                  'Gideri paylaşacak üyeler',
                  style: theme.textTheme.titleSmall,
                ),
                if (!memberIds.containsAll(_participants))
                  Text(
                    'Eski ev üyeleri katılımcı listesinde bulunuyor.',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                for (final member in widget.members)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(member.displayName),
                    subtitle: member.userId == _paidBy
                        ? const Text('Ödeyen kişi')
                        : null,
                    value: _participants.contains(member.userId),
                    onChanged: _saving
                        ? null
                        : (selected) {
                            setState(() {
                              if (selected == true) {
                                if (_participants.length <
                                    ExpenseModel.maxParticipants) {
                                  _participants.add(member.userId);
                                } else {
                                  _errorMessage =
                                      'En fazla 8 katılımcı seçilebilir.';
                                }
                              } else {
                                _participants.remove(member.userId);
                              }
                            });
                          },
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _selectDate(isDueDate: false),
                  icon: const Icon(Icons.calendar_today),
                  label: Text(
                    'Harcama tarihi: '
                    '${_formatDate(_expenseDate)}',
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => _selectDate(isDueDate: true),
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          _dueDate == null
                              ? 'Son ödeme tarihi seç'
                              : _formatDate(_dueDate!),
                        ),
                      ),
                    ),
                    if (_dueDate != null)
                      IconButton(
                        tooltip: 'Son ödeme tarihini kaldır',
                        onPressed: _saving
                            ? null
                            : () {
                                setState(() {
                                  _dueDate = null;
                                });
                              },
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildShareSummary(context),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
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
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(_saving ? 'Kaydediliyor...' : 'Kaydet'),
          ),
        ],
      ),
    );
  }
}

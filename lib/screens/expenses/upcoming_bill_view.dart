import 'package:material_ui/material_ui.dart';

import '../../models/house_member_model.dart';
import '../../models/upcoming_bill_model.dart';
import '../../services/upcoming_bill_service.dart';

import 'expense_list_view.dart';
import 'upcoming_bill_form_dialog.dart';
import 'recurring_bill_screen.dart';

class UpcomingBillView extends StatefulWidget {
  final String houseId;
  final String currentUserId;
  final List<HouseMemberModel> members;

  const UpcomingBillView({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.members,
  });

  @override
  State<UpcomingBillView> createState() => _UpcomingBillViewState();
}

class _UpcomingBillViewState extends State<UpcomingBillView> {
  late final UpcomingBillService _service;
  late Stream<List<UpcomingBillModel>> _billsStream;

  bool _busy = false;

  bool get _isOwner {
    return widget.members.any(
      (member) => member.userId == widget.currentUserId && member.isOwner,
    );
  }

  @override
  void initState() {
    super.initState();

    _service = UpcomingBillService();
    _billsStream = _service.watchBills(widget.houseId);
  }

  @override
  void didUpdateWidget(covariant UpcomingBillView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.houseId != widget.houseId ||
        oldWidget.currentUserId != widget.currentUserId) {
      _billsStream = _service.watchBills(widget.houseId);
    }
  }

  void _retry() {
    setState(() {
      _billsStream = _service.watchBills(widget.houseId);
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  bool _canManage(UpcomingBillModel bill) {
    return _isOwner || bill.createdBy == widget.currentUserId;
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
        error is UpcomingBillServiceException
            ? error.message
            : 'Fatura işlemi başarısız. Lütfen tekrar deneyin.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // Fatura ekleme ve düzenleme formunu açar.
  Future<void> _openForm({UpcomingBillModel? bill}) async {
    if (bill != null && !_canManage(bill)) return;

    final houseId = widget.houseId;
    final userId = widget.currentUserId;

    await _perform(() async {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return UpcomingBillFormDialog(
            members: widget.members,
            currentUserId: userId,
            bill: bill,
            onSave: (data) async {
              if (!mounted ||
                  widget.houseId != houseId ||
                  widget.currentUserId != userId ||
                  (bill != null && !_canManage(bill))) {
                throw const UpcomingBillServiceException(
                  'Ev veya kullanıcı bilgisi değişti.',
                );
              }

              if (bill == null) {
                await _service.addBill(
                  houseId: houseId,
                  title: data.title,
                  billType: data.billType,
                  amountKurus: data.amountKurus,
                  participantIds: data.participantIds,
                  dueDate: data.dueDate,
                );

                _showMessage('Fatura başarıyla eklendi.');
              } else {
                await _service.updateBill(
                  houseId: houseId,
                  billId: bill.id,
                  title: data.title,
                  billType: data.billType,
                  amountKurus: data.amountKurus,
                  participantIds: data.participantIds,
                  dueDate: data.dueDate,
                );

                _showMessage('Fatura güncellendi.');
              }
            },
          );
        },
      );
    });
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String actionLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(actionLabel),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // Bekleyen faturayı siler.
  Future<void> _deleteBill(UpcomingBillModel bill) async {
    if (!_canManage(bill)) return;

    final houseId = widget.houseId;
    final userId = widget.currentUserId;

    await _perform(() async {
      final confirmed = await _confirm(
        title: 'Faturayı Sil',
        message:
            '"${bill.title}" adlı faturayı silmek '
            'istediğinizden emin misiniz?',
        actionLabel: 'Sil',
      );

      if (!mounted ||
          !confirmed ||
          widget.houseId != houseId ||
          widget.currentUserId != userId ||
          !_canManage(bill)) {
        return;
      }

      await _service.deleteBill(houseId: houseId, billId: bill.id);

      _showMessage('Fatura silindi.');
    });
  }

  // Ödenen faturayı gider kaydına dönüştürür.
  Future<void> _markAsPaid(UpcomingBillModel bill) async {
    final currentMembers = widget.members
        .map((member) => member.userId)
        .toSet();

    if (!currentMembers.containsAll(bill.participantIds)) {
      _showMessage(
        'Faturada eski ev üyeleri bulunuyor. '
        'Önce katılımcıları güncelleyin.',
      );

      return;
    }

    final houseId = widget.houseId;
    final userId = widget.currentUserId;

    await _perform(() async {
      final now = DateTime.now();

      final paymentDate = await showDatePicker(
        context: context,
        initialDate: now,
        firstDate: DateTime(2000),
        lastDate: now,
        helpText: 'Faturanın ödendiği tarihi seçin',
      );

      if (!mounted ||
          paymentDate == null ||
          widget.houseId != houseId ||
          widget.currentUserId != userId) {
        return;
      }

      final confirmed = await _confirm(
        title: 'Fatura Ödemesini Kaydet',
        message:
            '${bill.title}\n\n'
            'Tutar: ${formatExpenseAmount(bill.amountKurus)}\n'
            'Ödeme tarihi: '
            '${formatUpcomingBillDate(paymentDate)}\n\n'
            'Faturayı kendi paranızla ödediğinizi '
            'onaylıyor musunuz?\n\n'
            'Bu işlem faturayı harcamalara ekler ve '
            'ortak borç hesaplarını günceller.',
        actionLabel: 'Ödemeyi Kaydet',
      );

      if (!mounted ||
          !confirmed ||
          widget.houseId != houseId ||
          widget.currentUserId != userId) {
        return;
      }

      await _service.markAsPaid(
        houseId: houseId,
        billId: bill.id,
        paymentDate: paymentDate,
        expectedUpdatedAt: bill.updatedAt,
        expectedAmountKurus: bill.amountKurus,
      );

      _showMessage('Fatura ödendi olarak kaydedildi ve giderlere eklendi.');
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<UpcomingBillModel>>(
      key: ValueKey(_billsStream),
      stream: _billsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 42),
                const SizedBox(height: 12),
                const Text('Faturalar yüklenemedi.'),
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

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) {
                                return RecurringBillScreen(
                                  houseId: widget.houseId,
                                  currentUserId: widget.currentUserId,
                                  members: widget.members,
                                );
                              },
                            ),
                          );
                        },
                  icon: const Icon(Icons.repeat),
                  label: const Text('Tekrarlanan Faturalar'),
                ),
              ),
            ),
            Expanded(
              child: UpcomingBillListView(
                bills: snapshot.data!,
                currentUserId: widget.currentUserId,
                isOwner: _isOwner,
                now: DateTime.now(),
                busy: _busy,
                onAdd: () => _openForm(),
                onEdit: (bill) => _openForm(bill: bill),
                onDelete: _deleteBill,
                onPay: _markAsPaid,
              ),
            ),
          ],
        );
      },
    );
  }
}

class UpcomingBillListView extends StatelessWidget {
  final List<UpcomingBillModel> bills;
  final String currentUserId;
  final bool isOwner;
  final DateTime now;
  final bool busy;

  final VoidCallback onAdd;
  final ValueChanged<UpcomingBillModel> onEdit;
  final ValueChanged<UpcomingBillModel> onDelete;
  final ValueChanged<UpcomingBillModel> onPay;

  const UpcomingBillListView({
    super.key,
    required this.bills,
    required this.currentUserId,
    required this.isOwner,
    required this.now,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onPay,
    this.busy = false,
  });

  int get _totalKurus {
    return bills.fold<int>(0, (total, bill) => total + bill.amountKurus);
  }

  int get _urgentCount {
    return bills.where((bill) {
      return bill.statusAt(now) != UpcomingBillStatus.upcoming;
    }).length;
  }

  Color _statusColor(BuildContext context, UpcomingBillStatus status) {
    return switch (status) {
      UpcomingBillStatus.overdue => Theme.of(context).colorScheme.error,
      UpcomingBillStatus.dueToday => Theme.of(context).colorScheme.error,
      UpcomingBillStatus.dueSoon => const Color(0xFFD97706),
      UpcomingBillStatus.upcoming => const Color(0xFF15803D),
    };
  }

  Widget _buildSummary(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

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
            'Bekleyen toplam ödeme',
            style: TextStyle(color: colors.onPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            formatExpenseAmount(_totalKurus),
            key: const ValueKey('upcoming-bills-total'),
            style: theme.textTheme.headlineMedium?.copyWith(
              color: colors.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${bills.length} bekleyen fatura',
            style: TextStyle(color: colors.onPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            '$_urgentCount acil veya yaklaşan ödeme',
            style: TextStyle(color: colors.onPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildBillCard(BuildContext context, UpcomingBillModel bill) {
    final theme = Theme.of(context);

    final status = bill.statusAt(now);
    final color = _statusColor(context, status);

    final canManage = isOwner || bill.createdBy == currentUserId;

    return Card(
      key: ValueKey('upcoming-bill-${bill.id}'),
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
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.receipt_long,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bill.title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        bill.billTypeLabel,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              formatExpenseAmount(bill.amountKurus),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Son ödeme: '
              '${formatUpcomingBillDate(bill.dueDate)}',
            ),
            const SizedBox(height: 6),
            Text(
              '${bill.participantCount} katılımcı',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                bill.statusLabelAt(now),
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy ? null : () => onPay(bill),
                icon: const Icon(Icons.check),
                label: const Text('Ödendi Olarak İşaretle'),
              ),
            ),
            if (canManage)
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : () => onEdit(bill),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Düzenle'),
                  ),
                  TextButton.icon(
                    onPressed: busy ? null : () => onDelete(bill),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Sil'),
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortedBills = bills.toList()
      ..sort((first, second) {
        final comparison = first.dueDate.compareTo(second.dueDate);

        return comparison != 0 ? comparison : first.id.compareTo(second.id);
      });

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummary(context),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: busy ? null : onAdd,
          icon: const Icon(Icons.add),
          label: const Text('Fatura Ekle'),
        ),
        const SizedBox(height: 16),
        if (busy) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        if (sortedBills.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(Icons.receipt_long, size: 48),
                SizedBox(height: 16),
                Text('Bekleyen fatura bulunmuyor.'),
              ],
            ),
          )
        else
          for (final bill in sortedBills) _buildBillCard(context, bill),
        const SizedBox(height: 16),
        const Text(
          'Bekleyen faturalar harcama ve borç toplamlarına '
          'dahil edilmez. Yalnızca ödendi olarak kaydedilen '
          'faturalar giderlere aktarılır.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

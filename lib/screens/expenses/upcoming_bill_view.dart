import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/house_member_model.dart';
import '../../models/upcoming_bill_model.dart';
import '../../services/upcoming_bill_service.dart';

import 'expense_list_view.dart';
import 'upcoming_bill_form_dialog.dart';
import 'recurring_bill_generation_panel.dart';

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
                Container(
                  width: 64,
                  height: 64,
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
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        return Column(
          children: [
            RecurringBillGenerationPanel(
              houseId: widget.houseId,
              currentUserId: widget.currentUserId,
              members: widget.members,
              busy: _busy,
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

  static const Color _headingColor = Color(0xFF29106A);
  static const Color _softBackground = Color(0xFFF5F2FC);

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
              top: -66,
              child: Container(
                width: 166,
                height: 166,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
            ),

            Positioned(
              right: -18,
              bottom: -96,
              child: Container(
                width: 178,
                height: 178,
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
                          'Bekleyen toplam ödeme',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.90),
                          ),
                        ),

                        const SizedBox(height: 7),

                        Text(
                          formatExpenseAmount(_totalKurus),
                          key: const ValueKey('upcoming-bills-total'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),

                        const SizedBox(height: 11),

                        Text(
                          '${bills.length} bekleyen fatura',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          '$_urgentCount acil veya yaklaşan ödeme',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.90),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 10),

                  const Icon(
                    Icons.receipt_long_outlined,
                    color: Colors.white,
                    size: 40,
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
        label: const Text('Fatura Ekle'),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, UpcomingBillModel bill) {
    final theme = Theme.of(context);
    final status = bill.statusAt(now);
    final color = _statusColor(context, status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        bill.statusLabelAt(now),
        style: theme.textTheme.bodySmall?.copyWith(
          color: color,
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
        Icon(icon, color: AppColors.textSecondary, size: 17),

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

  Widget _buildBillCard(BuildContext context, UpcomingBillModel bill) {
    final theme = Theme.of(context);

    final canManage = isOwner || bill.createdBy == currentUserId;

    return Card(
      key: ValueKey('upcoming-bill-${bill.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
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
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFCEDDF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.receipt_long_outlined,
                    color: Color(0xFFD97706),
                    size: 24,
                  ),
                ),

                const SizedBox(width: 11),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        bill.billTypeLabel,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: _softBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  Text(
                    formatExpenseAmount(bill.amountKurus),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: _headingColor,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  _buildStatusBadge(context, bill),
                ],
              ),
            ),

            const SizedBox(height: 13),

            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _buildInformation(
                  context,
                  icon: Icons.calendar_today_outlined,
                  text:
                      'Son ödeme: '
                      '${formatUpcomingBillDate(bill.dueDate)}',
                ),

                _buildInformation(
                  context,
                  icon: Icons.people_outline,
                  text: '${bill.participantCount} katılımcı',
                ),
              ],
            ),

            const SizedBox(height: 13),

            const Divider(height: 1, color: AppColors.border),

            const SizedBox(height: 12),

            FilledButton.icon(
              onPressed: busy ? null : () => onPay(bill),
              icon: const Icon(Icons.check_circle_outline, size: 19),
              label: const Text('Ödendi Olarak İşaretle'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 43),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            if (canManage) ...[
              const SizedBox(height: 4),

              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : () => onEdit(bill),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Düzenle'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                    ),
                  ),

                  TextButton.icon(
                    onPressed: busy ? null : () => onDelete(bill),
                    icon: const Icon(Icons.delete_outline, size: 17),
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
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: _softBackground,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.receipt_long_outlined,
                size: 36,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(height: 15),

            Text(
              'Bekleyen fatura bulunmuyor.',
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
              'Bekleyen faturalar harcama ve borç toplamlarına '
              'dahil edilmez. Yalnızca ödendi olarak kaydedilen '
              'faturalar giderlere aktarılır.',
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

    final sortedBills = bills.toList()
      ..sort((first, second) {
        final comparison = first.dueDate.compareTo(second.dueDate);

        return comparison != 0 ? comparison : first.id.compareTo(second.id);
      });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: [
        _buildSummary(context),

        const SizedBox(height: 14),

        _buildAddButton(),

        const SizedBox(height: 16),

        if (busy) ...[
          const LinearProgressIndicator(color: AppColors.primary),
          const SizedBox(height: 12),
        ],

        if (sortedBills.isEmpty)
          _buildEmptyState(context)
        else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bekleyen faturalar',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: _headingColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              Text(
                '${sortedBills.length} kayıt',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          for (final bill in sortedBills) _buildBillCard(context, bill),
        ],

        const SizedBox(height: 12),

        _buildDescription(context),
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../algorithms/debt_calculator.dart';
import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';
import '../../models/settlement_model.dart';
import '../../services/settlement_service.dart';

import 'debt_summary_view.dart';
import 'expense_list_view.dart';
import '../../core/theme/app_colors.dart';

class SettlementDebtView extends StatefulWidget {
  final String houseId;
  final String currentUserId;
  final List<ExpenseModel> expenses;
  final List<HouseMemberModel> members;

  const SettlementDebtView({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.expenses,
    required this.members,
  });

  @override
  State<SettlementDebtView> createState() => _SettlementDebtViewState();
}

class _SettlementDebtViewState extends State<SettlementDebtView> {
  late final SettlementService _service;
  late Stream<List<SettlementModel>> _settlementsStream;

  bool _busy = false;

  @override
  void initState() {
    super.initState();

    _service = SettlementService();

    _settlementsStream = _service.watchSettlements(widget.houseId);
  }

  void _retry() {
    setState(() {
      _settlementsStream = _service.watchSettlements(widget.houseId);
    });
  }

  String _memberName(String userId) {
    for (final member in widget.members) {
      if (member.userId == userId) {
        return member.displayName;
      }
    }

    return 'Eski ev üyesi';
  }

  bool _isMember(String userId) {
    return widget.members.any((member) => member.userId == userId);
  }

  bool _hasPendingPayment(
    DebtTransfer transfer,
    List<SettlementModel> settlements,
  ) {
    return settlements.any(
      (settlement) =>
          settlement.isPending &&
          settlement.fromUserId == transfer.fromUserId &&
          settlement.toUserId == transfer.toUserId,
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object error) {
    if (error is SettlementServiceException) {
      return error.message;
    }

    if (error is FormatException) {
      return error.message;
    }

    return 'Ödeme işlemi başarısız. Lütfen tekrar deneyin.';
  }

  // Yeni ödeme bildirimi oluşturur.
  Future<void> _reportPayment(
    DebtTransfer transfer,
    List<SettlementModel> settlements,
  ) async {
    if (_busy) return;

    if (transfer.fromUserId != widget.currentUserId) {
      return;
    }

    if (!_isMember(transfer.toUserId)) {
      _showMessage('Ödeme yapılacak kişi artık ev üyesi değil.');
      return;
    }

    if (_hasPendingPayment(transfer, settlements)) {
      _showMessage(
        'Bu kişiye gönderilmiş bekleyen bir ödeme bildiriminiz var.',
      );
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      final maxAmount = transfer.amountKurus > SettlementModel.maxAmountKurus
          ? SettlementModel.maxAmountKurus
          : transfer.amountKurus;

      final amount = await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return _PaymentAmountDialog(
            recipientName: _memberName(transfer.toUserId),
            maxAmountKurus: maxAmount,
          );
        },
      );

      if (!mounted || amount == null) return;

      await _service.reportPayment(
        houseId: widget.houseId,
        toUserId: transfer.toUserId,
        amountKurus: amount,
      );

      _showMessage('Ödeme bildirimi gönderildi. Alacaklının onayı bekleniyor.');
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // Alınan ödeme bildirimini sonuçlandırır.
  Future<void> _resolvePayment(
    SettlementModel settlement, {
    required bool approve,
  }) async {
    if (_busy ||
        !settlement.isPending ||
        !settlement.isReceiver(widget.currentUserId)) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text(approve ? 'Ödemeyi Onayla' : 'Ödemeyi Reddet'),
            content: Text(
              '${_memberName(settlement.fromUserId)} tarafından '
              'bildirilen ${formatExpenseAmount(settlement.amountKurus)} '
              'tutarındaki ödemeyi '
              '${approve ? 'onaylamak' : 'reddetmek'} '
              'istediğinizden emin misiniz?'
              '${approve ? '\n\nYalnızca gerçekten aldığınız ödemeleri onaylayın.' : ''}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: approve
                    ? null
                    : FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                child: Text(approve ? 'Onayla' : 'Reddet'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) return;

      if (approve) {
        await _service.approveSettlement(
          houseId: widget.houseId,
          settlementId: settlement.id,
        );
      } else {
        await _service.rejectSettlement(
          houseId: widget.houseId,
          settlementId: settlement.id,
        );
      }

      _showMessage(
        approve ? 'Ödeme başarıyla onaylandı.' : 'Ödeme bildirimi reddedildi.',
      );
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Widget _buildPendingCard(BuildContext context, SettlementModel settlement) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final incoming = settlement.isReceiver(widget.currentUserId);

    const pendingColor = Color(0xFFD97706);

    final otherUserId = incoming ? settlement.fromUserId : settlement.toUserId;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      shadowColor: const Color(0x2055449C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    incoming
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    color: pendingColor,
                    size: 22,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        incoming
                            ? 'Gelen ödeme bildirimi'
                            : 'Gönderilen ödeme bildirimi',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        _memberName(otherUserId),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatExpenseAmount(settlement.amountKurus),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF29106A),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Onay bekliyor',
                    style: TextStyle(
                      color: pendingColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 24, color: AppColors.border),

            if (incoming)
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _resolvePayment(settlement, approve: true),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Onayla'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),

                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _resolvePayment(settlement, approve: false),
                    icon: const Icon(Icons.close, size: 18),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                      side: BorderSide(color: colors.error),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    label: const Text('Reddet'),
                  ),
                ],
              )
            else
              Text(
                'Alacaklının ödeme bildiriminizi '
                'sonuçlandırması bekleniyor.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentRequests(
    BuildContext context,
    List<SettlementModel> settlements,
  ) {
    final theme = Theme.of(context);

    final pending = settlements
        .where(
          (settlement) =>
              settlement.isPending &&
              settlement.involvesUser(widget.currentUserId),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),

        Text(
          'Ödeme bildirimleri',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xFF29106A),
          ),
        ),

        const SizedBox(height: 12),

        if (_busy) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],

        if (pending.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.softLavender,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.primaryDark,
                  size: 23,
                ),

                SizedBox(width: 10),

                Expanded(
                  child: Text(
                    'Bekleyen ödeme bildiriminiz bulunmuyor.',
                    style: TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          for (final settlement in pending)
            _buildPendingCard(context, settlement),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SettlementModel>>(
      stream: _settlementsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 48),
                  const SizedBox(height: 12),
                  const Text(
                    'Ödeme kayıtları yüklenemedi.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar Dene'),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting ||
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final settlements = snapshot.data!;

        return DebtSummaryView(
          houseId: widget.houseId,
          currentUserId: widget.currentUserId,
          expenses: widget.expenses,
          members: widget.members,
          settlements: settlements,
          paymentRequests: _buildPaymentRequests(context, settlements),
          canReportPayment: (transfer) =>
              !_busy &&
              _isMember(transfer.toUserId) &&
              !_hasPendingPayment(transfer, settlements),
          onReportPayment: (transfer) {
            _reportPayment(transfer, settlements);
          },
        );
      },
    );
  }
}

class _PaymentAmountDialog extends StatefulWidget {
  final String recipientName;
  final int maxAmountKurus;

  const _PaymentAmountDialog({
    required this.recipientName,
    required this.maxAmountKurus,
  });

  @override
  State<_PaymentAmountDialog> createState() => _PaymentAmountDialogState();
}

class _PaymentAmountDialogState extends State<_PaymentAmountDialog> {
  late final TextEditingController _amountController;

  String? _error;

  @override
  void initState() {
    super.initState();

    final amount = widget.maxAmountKurus;

    _amountController = TextEditingController(
      text:
          '${amount ~/ 100},'
          '${(amount % 100).toString().padLeft(2, '0')}',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  int? _parseAmount(String value) {
    final normalized = value.trim().replaceAll(',', '.');

    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(normalized)) {
      return null;
    }

    final parts = normalized.split('.');

    final whole = int.parse(parts.first);

    final fraction = parts.length == 2
        ? int.parse(parts.last.padRight(2, '0'))
        : 0;

    return whole * 100 + fraction;
  }

  void _submit() {
    final amount = _parseAmount(_amountController.text);

    if (amount == null || amount <= 0) {
      setState(() {
        _error = 'Geçerli ve pozitif bir tutar girin.';
      });
      return;
    }

    if (amount > widget.maxAmountKurus) {
      setState(() {
        _error = 'Ödeme tutarı önerilen borcu aşamaz.';
      });
      return;
    }

    Navigator.of(context).pop(amount);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Ödeme Bildir'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ödemeyi alan kişi', style: theme.textTheme.bodySmall),
              const SizedBox(height: 5),
              Text(widget.recipientName, style: theme.textTheme.titleLarge),
              const SizedBox(height: 16),
              Text(
                'Bildirilebilecek en yüksek tutar',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 5),
              Text(
                formatExpenseAmount(widget.maxAmountKurus),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) {
                  if (_error != null) {
                    setState(() {
                      _error = null;
                    });
                  }
                },
                decoration: InputDecoration(
                  labelText: 'Ödediğiniz tutar',
                  suffixText: 'TL',
                  errorText: _error,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Borcunuzun tamamını veya bir kısmını '
                'ödediğinizi bildirebilirsiniz.',
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Bu işlem para transferi gerçekleştirmez. '
                  'Yalnızca uygulama dışında yaptığınız '
                  'ödemenin bildirimini oluşturur.',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.send),
          label: const Text('Bildir'),
        ),
      ],
    );
  }
}

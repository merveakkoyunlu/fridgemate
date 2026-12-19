import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/house_member_model.dart';
import '../../services/recurring_bill_generation_service.dart';

import 'recurring_bill_screen.dart';

class RecurringBillGenerationPanel extends StatefulWidget {
  final String houseId;
  final String currentUserId;
  final List<HouseMemberModel> members;
  final bool busy;

  final Future<RecurringBillGenerationResult> Function(String houseId)?
  generate;

  final Future<void> Function()? openTemplates;

  const RecurringBillGenerationPanel({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.members,
    this.busy = false,
    this.generate,
    this.openTemplates,
  });

  @override
  State<RecurringBillGenerationPanel> createState() =>
      _RecurringBillGenerationPanelState();
}

class _RecurringBillGenerationPanelState
    extends State<RecurringBillGenerationPanel> {
  RecurringBillGenerationService? _service;

  RecurringBillGenerationResult? _result;

  bool _generating = false;
  bool _openingTemplates = false;

  String? _error;

  int _version = 0;

  static const Color _headingColor = Color(0xFF29106A);
  static const Color _softBackground = Color(0xFFF0ECFA);

  bool get _busy => widget.busy || _generating || _openingTemplates;

  @override
  void initState() {
    super.initState();

    _scheduleGeneration();
  }

  @override
  void didUpdateWidget(covariant RecurringBillGenerationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.houseId != widget.houseId ||
        oldWidget.currentUserId != widget.currentUserId) {
      _version++;

      _result = null;
      _error = null;
      _generating = false;
      _openingTemplates = false;

      _scheduleGeneration();
    }
  }

  // Ekran açıldığında aylık faturaları kontrol eder.
  void _scheduleGeneration() {
    final version = _version;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || version != _version) return;

      _generate();
    });
  }

  Future<RecurringBillGenerationResult> _runGeneration(String houseId) {
    final generator = widget.generate;

    if (generator != null) {
      return generator(houseId);
    }

    _service ??= RecurringBillGenerationService();

    return _service!.generateCurrentMonth(houseId: houseId);
  }

  // İçinde bulunulan ayın faturalarını oluşturur.
  Future<void> _generate() async {
    if (!mounted || _generating) return;

    final houseId = widget.houseId;
    final version = _version;

    setState(() {
      _generating = true;
      _error = null;
      _result = null;
    });

    try {
      final result = await _runGeneration(houseId);

      if (!mounted || version != _version) return;

      setState(() {
        _result = result;
      });
    } catch (error) {
      if (!mounted || version != _version) return;

      setState(() {
        _error = error is RecurringBillGenerationException
            ? error.message
            : 'Aylık faturalar kontrol edilemedi.';
      });
    } finally {
      if (mounted && version == _version) {
        setState(() {
          _generating = false;
        });
      }
    }
  }

  // Şablon ekranından dönüldüğünde faturaları yeniler.
  Future<void> _openTemplates() async {
    if (_busy) return;

    final version = _version;

    setState(() {
      _openingTemplates = true;
    });

    try {
      final opener = widget.openTemplates;

      if (opener != null) {
        await opener();
      } else {
        await Navigator.of(context).push(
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
      }
    } finally {
      if (mounted && version == _version) {
        setState(() {
          _openingTemplates = false;
        });
      }
    }

    if (!mounted || version != _version) return;

    await _generate();
  }

  Widget _buildTemplatesButton() {
    return OutlinedButton.icon(
      onPressed: _busy ? null : _openTemplates,
      icon: const Icon(Icons.repeat_rounded, size: 18),
      label: const Text('Tekrarlanan Faturalar', textAlign: TextAlign.center),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.primary,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildCheckButton() {
    return TextButton.icon(
      onPressed: _busy ? null : _generate,
      icon: const Icon(Icons.sync_rounded, size: 18),
      label: const Text(
        'Aylık Faturaları Kontrol Et',
        textAlign: TextAlign.center,
      ),
      style: TextButton.styleFrom(
        backgroundColor: _softBackground,
        foregroundColor: AppColors.primaryDark,
        disabledBackgroundColor: AppColors.border,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildLoading(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _softBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.sync_rounded,
                size: 18,
                color: AppColors.primary,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Aylık faturalar kontrol ediliyor...',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 9),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: const LinearProgressIndicator(
              minHeight: 4,
              color: AppColors.primary,
              backgroundColor: AppColors.lightLavender,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 19, color: AppColors.error),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResult(BuildContext context) {
    final theme = Theme.of(context);

    if (_generating) {
      return _buildLoading(context);
    }

    if (_error != null) {
      return _buildError(context);
    }

    final result = _result;

    if (result == null) {
      return const SizedBox.shrink();
    }

    final period = '${result.month.toString().padLeft(2, '0')}/${result.year}';

    final String message;

    if (result.hasErrors) {
      message =
          '${result.generatedCount} yeni fatura oluşturuldu.\n'
          '${result.failedCount} şablon işlenemedi. '
          'Tekrar deneyin.';
    } else if (result.generatedCount > 0) {
      message = '${result.generatedCount} yeni fatura oluşturuldu.';
    } else if (result.totalCount == 0) {
      message = 'Henüz fatura şablonu bulunmuyor.';
    } else {
      message = 'Bu dönem için yeni fatura bulunmuyor.';
    }

    final Color statusColor;
    final Color backgroundColor;
    final IconData statusIcon;

    if (result.hasErrors) {
      statusColor = AppColors.error;
      backgroundColor = AppColors.errorLight;
      statusIcon = Icons.error_outline;
    } else if (result.generatedCount > 0) {
      statusColor = const Color(0xFF15803D);
      backgroundColor = AppColors.successLight;
      statusIcon = Icons.check_circle_outline;
    } else {
      statusColor = AppColors.primary;
      backgroundColor = _softBackground;
      statusIcon = Icons.info_outline;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: statusColor.withValues(alpha: 0.10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(statusIcon, color: statusColor, size: 19),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dönem: $period',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: result.hasErrors ? statusColor : _headingColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: result.hasErrors
                        ? statusColor
                        : AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 280) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTemplatesButton(),
                    const SizedBox(height: 8),
                    _buildCheckButton(),
                  ],
                );
              }

              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _buildTemplatesButton()),

                    const SizedBox(width: 8),

                    Expanded(child: _buildCheckButton()),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 10),

          _buildResult(context),
        ],
      ),
    );
  }
}

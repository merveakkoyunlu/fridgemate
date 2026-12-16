import 'package:material_ui/material_ui.dart';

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

  Widget _buildResult(BuildContext context) {
    final theme = Theme.of(context);

    if (_generating) {
      return const Column(
        children: [
          LinearProgressIndicator(),
          SizedBox(height: 8),
          Text('Aylık faturalar kontrol ediliyor...'),
        ],
      );
    }

    if (_error != null) {
      return Text(
        _error!,
        textAlign: TextAlign.center,
        style: TextStyle(color: theme.colorScheme.error),
      );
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

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: result.hasErrors
            ? theme.colorScheme.errorContainer
            : theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text('Dönem: $period', style: theme.textTheme.labelMedium),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: result.hasErrors
                  ? theme.colorScheme.onErrorContainer
                  : theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _openTemplates,
              icon: const Icon(Icons.repeat),
              label: const Text('Tekrarlanan Faturalar'),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _busy ? null : _generate,
              icon: const Icon(Icons.sync),
              label: const Text('Aylık Faturaları Kontrol Et'),
            ),
          ),
          const SizedBox(height: 8),
          _buildResult(context),
        ],
      ),
    );
  }
}

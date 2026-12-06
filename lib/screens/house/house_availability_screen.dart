import 'package:material_ui/material_ui.dart';

import '../../services/house_service.dart';

class HouseAvailabilityScreen extends StatefulWidget {
  final List<int> initialAvailableDays;

  final Future<void> Function(List<int> days) onSave;

  const HouseAvailabilityScreen({
    super.key,
    required this.initialAvailableDays,
    required this.onSave,
  });

  @override
  State<HouseAvailabilityScreen> createState() =>
      _HouseAvailabilityScreenState();
}

class _HouseAvailabilityScreenState extends State<HouseAvailabilityScreen> {
  late final Set<int> _initialDays;
  late final Set<int> _selectedDays;

  bool _isSaving = false;

  static const List<String> _dayNames = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];

  @override
  void initState() {
    super.initState();

    _initialDays = widget.initialAvailableDays
        .where((day) => day >= 1 && day <= 7)
        .toSet();

    _selectedDays = Set<int>.from(_initialDays);
  }

  // Kullanıcının seçimlerini değiştirip
  // değiştirmediğini kontrol eder.
  bool get _hasChanges {
    return _initialDays.length != _selectedDays.length ||
        !_initialDays.containsAll(_selectedDays);
  }

  // Tek bir günün seçilmesi veya kaldırılması.
  void _toggleDay(int day) {
    if (_isSaving) return;

    setState(() {
      if (_selectedDays.contains(day)) {
        _selectedDays.remove(day);
      } else {
        _selectedDays.add(day);
      }
    });
  }

  // Haftanın bütün günlerini seçer.
  void _selectAll() {
    if (_isSaving) return;

    setState(() {
      _selectedDays
        ..clear()
        ..addAll([1, 2, 3, 4, 5, 6, 7]);
    });
  }

  // Bütün seçimleri temizler.
  void _clearAll() {
    if (_isSaving) return;

    setState(() {
      _selectedDays.clear();
    });
  }

  // Kullanıcıya bilgi veya hata mesajı gösterir.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Müsaitlik bilgilerinin kaydedilmesi.
  Future<void> _saveAvailability() async {
    if (_isSaving || !_hasChanges) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final days = _selectedDays.toList()..sort();

      await widget.onSave(days);

      if (!mounted) return;

      setState(() {
        _initialDays
          ..clear()
          ..addAll(days);
      });

      Navigator.of(context).pop(true);
    } on HouseServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage(
        'Müsaitlik bilgileri kaydedilemedi. '
        'Lütfen tekrar deneyin.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Kaydedilmemiş değişiklikler varsa
  // kullanıcıdan çıkış onayı alır.
  Future<void> _confirmExit() async {
    if (_isSaving) return;

    if (!_hasChanges) {
      Navigator.of(context).pop();
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Kaydedilmemiş Değişiklikler'),

          content: const Text(
            'Müsaitlik günlerinde yaptığınız '
            'değişiklikler kaydedilmedi. '
            'Çıkmak istediğinize emin misiniz?',
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Vazgeç'),
            ),

            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Çık'),
            ),
          ],
        );
      },
    );

    if (!mounted || shouldExit != true) return;

    Navigator.of(context).pop();
  }

  // Ekranın üst başlık bölümü.
  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      children: [
        Container(
          width: 88,
          height: 88,

          decoration: BoxDecoration(
            color: colors.primaryContainer,
            shape: BoxShape.circle,
          ),

          child: Icon(
            Icons.calendar_month_outlined,
            color: colors.primary,
            size: 46,
          ),
        ),

        const SizedBox(height: 16),

        Text(
          'Haftalık Müsaitlik',
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 8),

        Text(
          'Ev işlerini yapabileceğiniz günleri seçin.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  // Seçilen gün sayısı ve toplu seçim butonları.
  Widget _buildSelectionHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        Text(
          '${_selectedDays.length} / 7 gün seçildi',
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        LinearProgressIndicator(
          value: _selectedDays.length / 7,
          minHeight: 7,
          borderRadius: BorderRadius.circular(10),
        ),

        const SizedBox(height: 12),

        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,

          children: [
            TextButton(
              onPressed: _isSaving || _selectedDays.length == 7
                  ? null
                  : _selectAll,

              child: const Text('Tümünü Seç'),
            ),

            TextButton(
              onPressed: _isSaving || _selectedDays.isEmpty ? null : _clearAll,

              child: const Text('Temizle'),
            ),
          ],
        ),
      ],
    );
  }

  // DÜZELTİLDİ:
  // CheckboxListTile için ayrı Material kullanılır.
  // Böylece arka plan ve tıklama efektleri engellenmez.
  Widget _buildDayItem(BuildContext context, int day) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isSelected = _selectedDays.contains(day);

    final borderRadius = BorderRadius.circular(12);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),

      child: Material(
        color: isSelected
            ? colors.primaryContainer
            : colors.surfaceContainerLow,

        borderRadius: borderRadius,

        clipBehavior: Clip.antiAlias,

        child: CheckboxListTile(
          value: isSelected,

          onChanged: _isSaving ? null : (_) => _toggleDay(day),

          controlAffinity: ListTileControlAffinity.trailing,

          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),

          secondary: Icon(
            Icons.calendar_today_outlined,

            color: isSelected ? colors.primary : colors.onSurfaceVariant,
          ),

          title: Text(
            _dayNames[day - 1],

            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),

          subtitle: Text(
            isSelected ? 'Müsait' : 'Müsait değil',

            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),

          shape: RoundedRectangleBorder(borderRadius: borderRadius),
        ),
      ),
    );
  }

  // Haftanın yedi gününün listelenmesi.
  Widget _buildDaysCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _buildSelectionHeader(context),

            const SizedBox(height: 8),

            for (var day = 1; day <= 7; day++) _buildDayItem(context, day),
          ],
        ),
      ),
    );
  }

  // Görev dağıtım algoritması hakkında bilgi.
  Widget _buildInformationCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.info_outline, color: colors.onPrimaryContainer),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              'Seçtiğiniz günler, akıllı görev dağıtımında '
              'dikkate alınacaktır. Müsaitlik bilgilerinizi '
              'istediğiniz zaman değiştirebilirsiniz.',

              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Hiçbir gün seçilmediyse bilgilendirme.
  Widget _buildEmptySelectionWarning(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              'Hiçbir gün seçmediniz. Bu durumda '
              'akıllı görev dağıtımı için müsait bir '
              'gününüz bulunmayacaktır.',

              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Kaydetme butonu.
  Widget _buildSaveButton(BuildContext context) {
    return SizedBox(
      height: 54,

      child: FilledButton.icon(
        onPressed: _isSaving || !_hasChanges ? null : _saveAvailability,

        icon: _isSaving
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              )
            : const Icon(Icons.save_outlined),

        label: Text(
          _isSaving ? 'Kaydediliyor...' : 'Müsaitlik Bilgilerini Kaydet',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_isSaving && !_hasChanges,

      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _isSaving) return;

        await _confirmExit();
      },

      child: Scaffold(
        appBar: AppBar(
          title: const Text('Müsaitlik Günlerim'),
          centerTitle: true,
        ),

        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),

            children: [
              const SizedBox(height: 12),

              _buildHeader(context),

              const SizedBox(height: 24),

              _buildDaysCard(context),

              const SizedBox(height: 20),

              _buildInformationCard(context),

              if (_selectedDays.isEmpty) ...[
                const SizedBox(height: 12),

                _buildEmptySelectionWarning(context),
              ],

              const SizedBox(height: 24),

              _buildSaveButton(context),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../models/house_member_model.dart';
import '../../models/task_model.dart';

// Formdan servis katmanina aktarilacak gorev bilgileri.
class TaskFormData {
  final String title;
  final String description;
  final int weight;
  final DateTime dueDate;
  final String? assignedTo;

  const TaskFormData({
    required this.title,
    required this.description,
    required this.weight,
    required this.dueDate,
    this.assignedTo,
  });
}

class TaskFormScreen extends StatefulWidget {
  // Duzenleme modunda mevcut gorev gonderilir.
  final TaskModel? initialTask;

  // Gorev atanabilecek ev uyeleri.
  final List<HouseMemberModel> members;

  final String currentUserId;

  // Kaydetme islemi ust ekran tarafindan gerceklestirilir.
  final Future<void> Function(TaskFormData data) onSave;

  const TaskFormScreen({
    super.key,
    this.initialTask,
    required this.members,
    required this.currentUserId,
    required this.onSave,
  });

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  late int _weight;

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  String? _assignedTo;

  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialTask != null;

  static const _weightLabels = {
    1: 'Çok kolay',
    2: 'Kolay',
    3: 'Orta',
    4: 'Zor',
    5: 'Çok zor',
  };

  static const _months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  // ==================================================
  // 1. FORMUN BASLATILMASI
  // ==================================================

  @override
  void initState() {
    super.initState();

    final task = widget.initialTask;

    _titleController = TextEditingController(text: task?.title ?? '');

    _descriptionController = TextEditingController(
      text: task?.description ?? '',
    );

    // Yeni gorevlerde varsayilan agirlik 3.
    _weight = task?.weight ?? 3;

    _assignedTo = task?.assignedTo;

    if (task != null) {
      final localDate = task.dueDate.toLocal();

      _selectedDate = DateTime(localDate.year, localDate.month, localDate.day);

      _selectedTime = TimeOfDay.fromDateTime(localDate);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  // ==================================================
  // 2. FORM DOGRULAMA
  // ==================================================

  String? _validateTitle(String? value) {
    final title = value?.trim() ?? '';

    if (title.isEmpty) {
      return 'Görev başlığı boş bırakılamaz.';
    }

    if (title.length > TaskModel.maxTitleLength) {
      return 'Görev başlığı en fazla '
          '${TaskModel.maxTitleLength} karakter olabilir.';
    }

    return null;
  }

  String? _validateDescription(String? value) {
    final description = value?.trim() ?? '';

    if (description.length > TaskModel.maxDescriptionLength) {
      return 'Açıklama en fazla '
          '${TaskModel.maxDescriptionLength} karakter olabilir.';
    }

    return null;
  }

  // ==================================================
  // 3. TARIH VE SAAT YARDIMCILARI
  // ==================================================

  String _formatDate(DateTime date) {
    return '${date.day} '
        '${_months[date.month - 1]} '
        '${date.year}';
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');

    final minute = time.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  DateTime? _buildDueDate() {
    final date = _selectedDate;
    final time = _selectedTime;

    if (date == null || time == null) {
      return null;
    }

    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );

    // Mevcut tarih degismediyse saniye ve milisaniye
    // bilgileri de korunur.
    final original = widget.initialTask?.dueDate;

    if (original != null) {
      final localOriginal = original.toLocal();

      if (selected.year == localOriginal.year &&
          selected.month == localOriginal.month &&
          selected.day == localOriginal.day &&
          selected.hour == localOriginal.hour &&
          selected.minute == localOriginal.minute) {
        return original;
      }
    }

    return selected;
  }

  // ==================================================
  // 4. TARIH SECIMI
  // ==================================================

  Future<void> _pickDate() async {
    if (_isSaving) {
      return;
    }

    FocusScope.of(context).unfocus();

    final now = DateTime.now();

    final today = DateTime(now.year, now.month, now.day);

    final initialDate = _selectedDate ?? today;

    // Gecikmis gorevlerin mevcut tarihi de
    // duzenleme ekraninda gosterilebilir.
    final firstDate = initialDate.isBefore(today) ? initialDate : today;

    final defaultLastDate = DateTime(2100, 12, 31);

    final lastDate = initialDate.isAfter(defaultLastDate)
        ? initialDate
        : defaultLastDate;

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Son teslim tarihini seçin',
      cancelText: 'İptal',
      confirmText: 'Seç',
    );

    if (!mounted || pickedDate == null) {
      return;
    }

    setState(() {
      _selectedDate = pickedDate;
      _errorMessage = null;
    });
  }

  // ==================================================
  // 5. SAAT SECIMI
  // ==================================================

  Future<void> _pickTime() async {
    if (_isSaving) {
      return;
    }

    FocusScope.of(context).unfocus();

    final pickedTime = await showTimePicker(
      context: context,
      initialTime:
          _selectedTime ??
          TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1))),
      helpText: 'Son teslim saatini seçin',
      cancelText: 'İptal',
      confirmText: 'Seç',
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );

    if (!mounted || pickedTime == null) {
      return;
    }

    setState(() {
      _selectedTime = pickedTime;
      _errorMessage = null;
    });
  }

  // ==================================================
  // 6. GOREV SORUMLUSU
  // ==================================================

  String _memberLabel(HouseMemberModel member) {
    if (member.userId == widget.currentUserId) {
      return '${member.displayName} (Siz)';
    }

    return member.displayName;
  }

  Widget _buildMemberSelector() {
    final membersById = {
      for (final member in widget.members) member.userId: member,
    };

    final members = membersById.values.toList();

    final selectedValue = membersById.containsKey(_assignedTo)
        ? _assignedTo!
        : '';

    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Görev sorumlusu',
        prefixIcon: Icon(Icons.person_outline),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedValue,
          isExpanded: true,
          items: [
            const DropdownMenuItem<String>(value: '', child: Text('Atanmamış')),

            ...members.map(
              (member) => DropdownMenuItem<String>(
                value: member.userId,
                child: Text(
                  _memberLabel(member),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          onChanged: _isSaving
              ? null
              : (value) {
                  setState(() {
                    _assignedTo = value == null || value.isEmpty ? null : value;

                    _errorMessage = null;
                  });
                },
        ),
      ),
    );
  }

  // ==================================================
  // 7. GOREVI KAYDETME
  // ==================================================

  Future<void> _saveTask() async {
    if (_isSaving) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _errorMessage = null;
    });

    if (widget.initialTask?.isCompleted == true) {
      setState(() {
        _errorMessage = 'Tamamlanmış görevler düzenlenemez.';
      });

      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final dueDate = _buildDueDate();

    if (dueDate == null) {
      setState(() {
        _errorMessage = 'Lütfen son teslim tarihini ve saatini seçin.';
      });

      return;
    }

    final originalDueDate = widget.initialTask?.dueDate;

    final deadlineUnchanged =
        originalDueDate != null && dueDate.isAtSameMomentAs(originalDueDate);

    // Yeni veya degistirilen son teslim tarihi
    // gelecekte olmalidir.
    if (!deadlineUnchanged && !dueDate.isAfter(DateTime.now())) {
      setState(() {
        _errorMessage = 'Son teslim tarihi gelecekte olmalıdır.';
      });

      return;
    }

    // Yeni gorevlerde secilen uyenin listede
    // bulunup bulunmadigi kontrol edilir.
    if (!_isEditing &&
        _assignedTo != null &&
        !widget.members.any((member) => member.userId == _assignedTo)) {
      setState(() {
        _errorMessage = 'Seçilen ev üyesi artık mevcut değil.';
      });

      return;
    }

    final data = TaskFormData(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      weight: _weight,
      dueDate: dueDate,
      assignedTo: _isEditing ? widget.initialTask!.assignedTo : _assignedTo,
    );

    setState(() {
      _isSaving = true;
    });

    try {
      await widget.onSave(data);
    } on FormatException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage = error.message;
      });

      return;
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _errorMessage =
            'Görev kaydedilemedi. '
            'Lütfen tekrar deneyin.';
      });

      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isSaving = false;
    });

    // Basarili kayit sonrasinda ust ekrana donulur.
    Navigator.of(context).pop(true);
  }

  // ==================================================
  // 8. BILGILENDIRME KARTI
  // ==================================================

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _isEditing ? Icons.edit_outlined : Icons.assignment_outlined,
            color: colors.primary,
            size: 32,
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditing
                      ? 'Görev bilgilerini düzenle'
                      : 'Evimiz için yeni bir görev',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  _isEditing
                      ? 'Görevin başlığını, açıklamasını, '
                            'ağırlığını ve son tarihini '
                            'güncelleyebilirsiniz.'
                      : 'Görev bilgilerini belirleyerek '
                            'ev işlerini birlikte planlayın.',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================================================
  // 9. GOREV AGIRLIGI SECIMI
  // ==================================================

  Widget _buildWeightSelector(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Görev ağırlığı', style: theme.textTheme.titleMedium),

            const SizedBox(height: 6),

            Text(
              'Görevin zorluk derecesini seçin.',
              style: theme.textTheme.bodySmall,
            ),

            const SizedBox(height: 14),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(5, (index) {
                final weight = index + 1;

                return ChoiceChip(
                  label: Text('$weight'),
                  selected: _weight == weight,
                  tooltip: _weightLabels[weight],
                  onSelected: _isSaving
                      ? null
                      : (selected) {
                          if (selected) {
                            setState(() {
                              _weight = weight;
                              _errorMessage = null;
                            });
                          }
                        },
                );
              }),
            ),

            const SizedBox(height: 14),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.bar_chart_rounded, color: colors.primary),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      '$_weight / 5 · '
                      '${_weightLabels[_weight]}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            Text(
              'Bu ağırlık, ileride görev dağılımı '
              've iş yükü hesaplamalarında kullanılacaktır.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 10. HATA MESAJI
  // ==================================================

  Widget _buildErrorMessage(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.error.withValues(alpha: 0.30)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: colors.error),

            const SizedBox(width: 10),

            Expanded(
              child: Text(
                _errorMessage!,
                style: TextStyle(color: colors.error),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================================================
  // 11. FORM EKRANI
  // ==================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope<bool>(
      canPop: !_isSaving,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !_isSaving,
          title: Text(_isEditing ? 'Görevi Düzenle' : 'Yeni Görev'),
        ),

        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                _buildHeader(context),

                const SizedBox(height: 24),

                // Gorev basligi.
                TextFormField(
                  controller: _titleController,
                  enabled: !_isSaving,
                  validator: _validateTitle,
                  maxLength: TaskModel.maxTitleLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Görev başlığı *',
                    hintText: 'Örn. Evi süpür',
                    prefixIcon: Icon(Icons.assignment_outlined),
                  ),
                ),

                const SizedBox(height: 12),

                // Gorev aciklamasi.
                TextFormField(
                  controller: _descriptionController,
                  enabled: !_isSaving,
                  validator: _validateDescription,
                  maxLength: TaskModel.maxDescriptionLength,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Açıklama',
                    hintText: 'Görevle ilgili ayrıntılar...',
                    alignLabelWithHint: true,
                  ),
                ),

                const SizedBox(height: 12),

                // Zorluk agirligi.
                _buildWeightSelector(context),

                const SizedBox(height: 24),

                Text('Son teslim tarihi *', style: theme.textTheme.titleMedium),

                const SizedBox(height: 10),

                // Tarih secim butonu.
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(
                    _selectedDate == null
                        ? 'Tarih seçiniz'
                        : _formatDate(_selectedDate!),
                  ),
                ),

                const SizedBox(height: 12),

                // Saat secim butonu.
                OutlinedButton.icon(
                  onPressed: _isSaving ? null : _pickTime,
                  icon: const Icon(Icons.access_time),
                  label: Text(
                    _selectedTime == null
                        ? 'Saat seçiniz'
                        : _formatTime(_selectedTime!),
                  ),
                ),

                const SizedBox(height: 24),

                // Gorev olustururken uye secilebilir.
                if (!_isEditing) ...[
                  Text('Görev atama', style: theme.textTheme.titleMedium),

                  const SizedBox(height: 10),

                  _buildMemberSelector(),

                  const SizedBox(height: 8),

                  Text(
                    'Görevi bir ev üyesine atayabilir '
                    'veya daha sonra atanmak üzere '
                    'boş bırakabilirsiniz.',
                    style: theme.textTheme.bodySmall,
                  ),
                ] else ...[
                  // Atama degisiklikleri ayri pencerede
                  // gerceklestirilecektir.
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: theme.colorScheme.primary,
                          ),

                          const SizedBox(width: 12),

                          const Expanded(
                            child: Text(
                              'Görev atamasını değiştirmek '
                              'için görev kartındaki '
                              'atama menüsünü kullanın.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // Hata mesaji.
                if (_errorMessage != null) ...[
                  const SizedBox(height: 16),

                  _buildErrorMessage(context),
                ],

                const SizedBox(height: 24),

                // Kaydetme butonu.
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveTask,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _isSaving
                          ? 'Kaydediliyor...'
                          : _isEditing
                          ? 'Değişiklikleri Kaydet'
                          : 'Görevi Oluştur',
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                TextButton(
                  onPressed: _isSaving
                      ? null
                      : () {
                          Navigator.of(context).pop(false);
                        },
                  child: const Text('İptal'),
                ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

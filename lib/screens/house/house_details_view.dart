import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:firebase_core/firebase_core.dart';

import '../../services/profile_photo_service.dart';
import '../../widgets/profile_avatar.dart';

import '../../models/house_model.dart';
import '../../models/house_member_model.dart';
import '../../services/house_service.dart';

class HouseDetailsView extends StatefulWidget {
  final HouseModel house;
  final List<HouseMemberModel> members;
  final String currentUserId;

  final Future<void> Function(String name) onRenameHouse;
  final VoidCallback onEditAvailability;
  final Widget? fairnessScoreSection;

  const HouseDetailsView({
    super.key,
    required this.house,
    required this.members,
    required this.currentUserId,
    required this.onRenameHouse,
    required this.onEditAvailability,
    this.fairnessScoreSection,
  });

  @override
  State<HouseDetailsView> createState() => _HouseDetailsViewState();
}

class _HouseDetailsViewState extends State<HouseDetailsView> {
  bool _isRenaming = false;

  ProfilePhotoService? _photoService;

  final Map<String, Stream<Uint8List?>> _photoStreams = {};

  @override
  void initState() {
    super.initState();

    if (Firebase.apps.isNotEmpty) {
      _photoService = ProfilePhotoService();
      _syncPhotoStreams();
    }
  }

  @override
  void didUpdateWidget(covariant HouseDetailsView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentUserId != widget.currentUserId) {
      _photoStreams.clear();
    }

    _syncPhotoStreams();
  }

  // Güncel ev üyelerinin fotoğraf akışlarını hazırlar.
  void _syncPhotoStreams() {
    final service = _photoService;

    if (service == null) return;

    final memberIds = widget.members
        .map((member) => member.userId)
        .where((id) => id.trim().isNotEmpty)
        .toSet();

    _photoStreams.removeWhere((userId, stream) => !memberIds.contains(userId));

    for (final userId in memberIds) {
      _photoStreams.putIfAbsent(
        userId,
        () =>
            service.watchProfilePhoto(userId, requireServerConfirmation: true),
      );
    }
  }

  @override
  void dispose() {
    _photoStreams.clear();
    super.dispose();
  }

  static const List<String> _dayLabels = [
    'Pt',
    'Sa',
    'Ça',
    'Pe',
    'Cu',
    'Ct',
    'Pa',
  ];

  bool get _isOwner => widget.house.isOwner(widget.currentUserId);

  // Kullanıcıya bilgi veya hata mesajı gösterir.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Davet kodunu cihazın panosuna kopyalar.
  Future<void> _copyInviteCode() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.house.inviteCode));

      _showMessage('Davet kodu kopyalandı.');
    } catch (_) {
      _showMessage('Davet kodu kopyalanamadı.');
    }
  }

  // Ev adını düzenleme işlemi.
  Future<void> _renameHouse() async {
    if (!_isOwner || _isRenaming) return;

    setState(() {
      _isRenaming = true;
    });

    try {
      final formKey = GlobalKey<FormState>();

      String newName = widget.house.name;

      final result = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Ev Adını Düzenle'),

            content: Form(
              key: formKey,
              child: TextFormField(
                initialValue: widget.house.name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                maxLength: 80,

                decoration: const InputDecoration(
                  labelText: 'Ev adı',
                  prefixIcon: Icon(Icons.home_outlined),
                  border: OutlineInputBorder(),
                ),

                onChanged: (value) {
                  newName = value;
                },

                validator: (value) {
                  final name = value?.trim() ?? '';

                  if (name.isEmpty) {
                    return 'Ev adını girin.';
                  }

                  if (name.length > 80) {
                    return 'Ev adı en fazla 80 karakter olabilir.';
                  }

                  return null;
                },
              ),
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('İptal'),
              ),

              FilledButton(
                onPressed: () {
                  if (!formKey.currentState!.validate()) {
                    return;
                  }

                  Navigator.of(dialogContext).pop(newName.trim());
                },
                child: const Text('Kaydet'),
              ),
            ],
          );
        },
      );

      if (!mounted || result == null) return;

      if (!_isOwner || result == widget.house.name) {
        return;
      }

      await widget.onRenameHouse(result);

      _showMessage('Ev adı güncellendi.');
    } on HouseServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Ev adı güncellenemedi. Lütfen tekrar deneyin.');
    } finally {
      if (mounted) {
        setState(() {
          _isRenaming = false;
        });
      }
    }
  }

  // Ev adı, üye sayısı ve yönetici bilgisi.
  Widget _buildHouseHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(20),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,

                decoration: BoxDecoration(
                  color: colors.onPrimary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),

                child: Icon(
                  Icons.home_work_outlined,
                  size: 32,
                  color: colors.onPrimary,
                ),
              ),

              const SizedBox(width: 16),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      widget.house.name,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: colors.onPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      '${widget.members.length} ev üyesi',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),

              if (_isOwner)
                IconButton(
                  tooltip: 'Ev adını düzenle',
                  onPressed: _isRenaming ? null : _renameHouse,

                  icon: _isRenaming
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onPrimary,
                          ),
                        )
                      : Icon(Icons.edit_outlined, color: colors.onPrimary),
                ),
            ],
          ),

          const SizedBox(height: 20),

          Divider(color: colors.onPrimary.withValues(alpha: 0.30)),

          const SizedBox(height: 10),

          Row(
            children: [
              Icon(
                _isOwner
                    ? Icons.admin_panel_settings_outlined
                    : Icons.person_outline,
                color: colors.onPrimary,
                size: 20,
              ),

              const SizedBox(width: 8),

              Text(
                _isOwner ? 'Ev yöneticisi' : 'Ev üyesi',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Davet kodunun görüntülenmesi ve kopyalanması.
  Widget _buildInviteCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Icon(Icons.vpn_key_outlined, color: colors.primary),

                const SizedBox(width: 10),

                Text('Davet Kodu', style: theme.textTheme.titleLarge),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              'Arkadaşlarınızın evinize katılması için '
              'bu kodu onlarla paylaşabilirsiniz.',
              style: theme.textTheme.bodyMedium,
            ),

            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),

              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),

              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      widget.house.inviteCode,

                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colors.onPrimaryContainer,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Davet kodunu kopyala',
                    onPressed: _copyInviteCode,

                    icon: Icon(Icons.copy, color: colors.onPrimaryContainer),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Üyenin müsaitlik günlerini gösterir.
  Widget _buildAvailableDays(BuildContext context, HouseMemberModel member) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (!member.hasAvailability) {
      return Text(
        'Müsaitlik bilgisi belirtilmedi.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      );
    }

    return Wrap(
      spacing: 5,
      runSpacing: 5,

      children: List.generate(7, (index) {
        final dayNumber = index + 1;

        final isAvailable = member.availableDays.contains(dayNumber);

        return Semantics(
          label:
              '${_dayLabels[index]}: '
              '${isAvailable ? "Müsait" : "Müsait değil"}',

          child: Container(
            width: 32,
            height: 30,
            alignment: Alignment.center,

            decoration: BoxDecoration(
              color: isAvailable
                  ? colors.primaryContainer
                  : colors.surfaceContainerHighest,

              borderRadius: BorderRadius.circular(7),
            ),

            child: Text(
              _dayLabels[index],

              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: isAvailable ? FontWeight.bold : FontWeight.normal,

                color: isAvailable
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
              ),
            ),
          ),
        );
      }),
    );
  }

  // Tek bir ev üyesinin görüntülenmesi.
  Widget _buildMemberItem(BuildContext context, HouseMemberModel member) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isCurrentUser = member.userId == widget.currentUserId;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          ProfileAvatar(
            key: ValueKey('${widget.currentUserId}_${member.userId}'),
            photoStream: _photoStreams[member.userId],
            radius: 23,
            backgroundColor: colors.primaryContainer,
            iconColor: colors.primary,
            fallbackIcon: member.isOwner
                ? Icons.admin_panel_settings_outlined
                : Icons.person_outline,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  isCurrentUser
                      ? '${member.displayName} (Siz)'
                      : member.displayName,

                  style: theme.textTheme.titleMedium,
                ),

                const SizedBox(height: 4),

                Text(
                  member.isOwner ? 'Yönetici' : 'Üye',

                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 10),

                _buildAvailableDays(context, member),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Bütün ev üyelerinin listelenmesi.
  Widget _buildMembersCard(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Row(
              children: [
                Icon(Icons.people_outline, color: theme.colorScheme.primary),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    'Ev Üyeleri (${widget.members.length})',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            if (widget.members.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Henüz üye bilgisi bulunmuyor.'),
              )
            else
              for (var index = 0; index < widget.members.length; index++) ...[
                if (index > 0) const Divider(),

                _buildMemberItem(context, widget.members[index]),
              ],
          ],
        ),
      ),
    );
  }

  // Müsaitlik düzenleme ekranına geçiş butonu.
  Widget _buildAvailabilityButton() {
    return SizedBox(
      height: 52,

      child: FilledButton.icon(
        onPressed: _isRenaming ? null : widget.onEditAvailability,

        icon: const Icon(Icons.calendar_today_outlined),

        label: const Text('Müsaitlik Günlerimi Düzenle'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _buildHouseHeader(context),

        const SizedBox(height: 20),

        _buildInviteCard(context),

        const SizedBox(height: 20),

        _buildMembersCard(context),

        if (widget.fairnessScoreSection != null) ...[
          const SizedBox(height: 20),
          widget.fairnessScoreSection!,
        ],

        const SizedBox(height: 20),

        _buildAvailabilityButton(),

        const SizedBox(height: 24),
      ],
    );
  }
}

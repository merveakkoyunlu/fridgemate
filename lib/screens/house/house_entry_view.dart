import 'package:material_ui/material_ui.dart';

import '../../core/utils/invite_code_generator.dart';
import '../../services/house_service.dart';

class HouseEntryView extends StatefulWidget {
  final Future<void> Function(String name) onCreateHouse;

  final Future<void> Function(String inviteCode) onJoinHouse;

  const HouseEntryView({
    super.key,
    required this.onCreateHouse,
    required this.onJoinHouse,
  });

  @override
  State<HouseEntryView> createState() => _HouseEntryViewState();
}

class _HouseEntryViewState extends State<HouseEntryView> {
  final _createFormKey = GlobalKey<FormState>();
  final _joinFormKey = GlobalKey<FormState>();

  final _houseNameController = TextEditingController();
  final _inviteCodeController = TextEditingController();

  bool _isCreating = false;
  bool _isJoining = false;

  bool get _isBusy => _isCreating || _isJoining;

  // Yeni ev oluşturma işlemi.
  Future<void> _createHouse() async {
    if (_isBusy) return;

    if (!_createFormKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isCreating = true;
    });

    try {
      await widget.onCreateHouse(_houseNameController.text.trim());
    } on HouseServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Ev oluşturulamadı. Lütfen tekrar deneyin.');
    } finally {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
      }
    }
  }

  // Davet koduyla mevcut eve katılma işlemi.
  Future<void> _joinHouse() async {
    if (_isBusy) return;

    if (!_joinFormKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    final inviteCode = InviteCodeGenerator.normalize(
      _inviteCodeController.text,
    );

    setState(() {
      _isJoining = true;
    });

    try {
      await widget.onJoinHouse(inviteCode);
    } on HouseServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Eve katılınamadı. Lütfen tekrar deneyin.');
    } finally {
      if (mounted) {
        setState(() {
          _isJoining = false;
        });
      }
    }
  }

  // Kullanıcıya hata mesajı gösterir.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Ev adı doğrulaması.
  String? _validateHouseName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Ev adını girin.';
    }

    if (name.length > 80) {
      return 'Ev adı en fazla 80 karakter olabilir.';
    }

    return null;
  }

  // Davet kodu doğrulaması.
  String? _validateInviteCode(String? value) {
    final code = value?.trim() ?? '';

    if (code.isEmpty) {
      return 'Davet kodunu girin.';
    }

    if (!InviteCodeGenerator.isValid(code)) {
      return 'Geçerli bir 10 karakterli davet kodu girin.';
    }

    return null;
  }

  // İşlem sırasındaki yüklenme göstergesi.
  Widget _buildLoadingIndicator() {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
    );
  }

  // Ekranın üst kısmı.
  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.home_work_outlined,
            size: 46,
            color: theme.colorScheme.primary,
          ),
        ),

        const SizedBox(height: 16),

        Text(
          'Ortak Evim',
          style: theme.textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 8),

        Text(
          'Ortak yaşamınızı düzenlemek için bir ev '
          'oluşturun veya mevcut bir eve katılın.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  // Yeni ev oluşturma kartı.
  Widget _buildCreateHouseCard(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _createFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.add_home_outlined,
                    color: theme.colorScheme.primary,
                    size: 28,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      'Yeni Ev Oluştur',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Text(
                'Kendi evinizi oluşturun ve arkadaşlarınızı '
                'davet edin.',
                style: theme.textTheme.bodyMedium,
              ),

              const SizedBox(height: 20),

              TextFormField(
                controller: _houseNameController,
                enabled: !_isBusy,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Ev adı',
                  hintText: 'Örn. Bizim Ev',
                  prefixIcon: Icon(Icons.home_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: _validateHouseName,
                onFieldSubmitted: (_) => _createHouse(),
              ),

              const SizedBox(height: 16),

              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _isBusy ? null : _createHouse,
                  child: _isCreating
                      ? _buildLoadingIndicator()
                      : const Text('Ev Oluştur'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // İki işlem arasındaki ayırıcı.
  Widget _buildDivider(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text('VEYA', style: Theme.of(context).textTheme.labelMedium),
        ),

        const Expanded(child: Divider()),
      ],
    );
  }

  // Davet koduyla eve katılma kartı.
  Widget _buildJoinHouseCard(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _joinFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.vpn_key_outlined,
                    color: theme.colorScheme.primary,
                    size: 28,
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: Text(
                      'Mevcut Eve Katıl',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Text(
                'Ev arkadaşınızdan aldığınız davet '
                'kodunu girin.',
                style: theme.textTheme.bodyMedium,
              ),

              const SizedBox(height: 20),

              TextFormField(
                controller: _inviteCodeController,
                enabled: !_isBusy,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Davet kodu',
                  hintText: '10 karakterli davet kodu',
                  prefixIcon: Icon(Icons.key_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: _validateInviteCode,
                onFieldSubmitted: (_) => _joinHouse(),
              ),

              const SizedBox(height: 16),

              SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: _isBusy ? null : _joinHouse,
                  child: _isJoining
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Eve Katıl'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _houseNameController.dispose();
    _inviteCodeController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 12),

        _buildHeader(context),

        const SizedBox(height: 28),

        _buildCreateHouseCard(context),

        const SizedBox(height: 20),

        _buildDivider(context),

        const SizedBox(height: 20),

        _buildJoinHouseCard(context),

        const SizedBox(height: 24),
      ],
    );
  }
}

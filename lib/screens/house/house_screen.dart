import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/house_model.dart';
import '../../models/house_member_model.dart';
import '../../services/house_service.dart';

import 'house_entry_view.dart';
import 'house_details_view.dart';
import 'house_availability_screen.dart';

import '../../algorithms/fairness_score.dart';
import '../../services/fairness_score_service.dart';
import '../../services/task_service.dart';
import '../../widgets/fairness_score_section.dart';

// ==================================================
// 1. ANA EV YONETIMI EKRANI
// ==================================================

class HouseScreen extends StatefulWidget {
  final HouseService? houseService;
  final String? currentUserId;

  final Stream<FairnessScoreResult> Function(String houseId)?
  watchFairnessScore;

  const HouseScreen({
    super.key,
    this.houseService,
    this.currentUserId,
    this.watchFairnessScore,
  });

  @override
  State<HouseScreen> createState() => _HouseScreenState();
}

class _HouseScreenState extends State<HouseScreen> {
  HouseService? _houseService;
  String? _currentUserId;

  Stream<String?>? _houseIdStream;
  Stream<FairnessScoreResult> Function(String houseId)? _watchFairnessScore;

  @override
  void initState() {
    super.initState();

    _currentUserId =
        widget.currentUserId ?? FirebaseAuth.instance.currentUser?.uid;

    if (_currentUserId != null) {
      _houseService = widget.houseService ?? HouseService();

      _houseIdStream = _houseService!.watchCurrentHouseId();

      _watchFairnessScore = widget.watchFairnessScore;

      if (_watchFairnessScore == null && widget.houseService == null) {
        final fairnessService = FairnessScoreService(
          houseService: _houseService!,
          taskService: TaskService(),
        );

        _watchFairnessScore = fairnessService.watchFairnessScore;
      }
    }
  }

  // Ev uyeligi bilgilerini yeniden dinler.
  void _retry() {
    final service = _houseService;

    if (service == null) return;

    setState(() {
      _houseIdStream = service.watchCurrentHouseId();
    });
  }

  // Yeni ev olusturur.
  Future<void> _createHouse(String name) async {
    await _houseService!.createHouse(name: name);
  }

  // Davet koduyla mevcut eve katilir.
  Future<void> _joinHouse(String inviteCode) async {
    await _houseService!.joinHouse(inviteCode: inviteCode);
  }

  // Kullanicinin ev uyeligine gore ekran secer.
  Widget _buildBody() {
    final service = _houseService;
    final userId = _currentUserId;

    if (service == null || userId == null) {
      return const _HouseErrorView(
        message:
            'Ev yönetimini kullanmak için '
            'oturum açmanız gerekiyor.',
      );
    }

    return StreamBuilder<String?>(
      stream: _houseIdStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _HouseErrorView(
            message: 'Ev üyeliği bilgisi alınamadı.',
            onRetry: _retry,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return const _HouseLoadingView(
            message: 'Ev üyeliği kontrol ediliyor...',
          );
        }

        final houseId = snapshot.data;

        // Kullanicinin henuz bir evi yoksa
        // ev olusturma ve katilma ekrani gosterilir.
        if (houseId == null || houseId.isEmpty) {
          return HouseEntryView(
            onCreateHouse: _createHouse,
            onJoinHouse: _joinHouse,
          );
        }

        // Kullanici bir eve uyeyse
        // ev bilgileri ekrani gosterilir.
        return _HouseMembershipView(
          key: ValueKey('$userId/$houseId'),
          houseId: houseId,
          currentUserId: userId,
          houseService: service,
          watchFairnessScore: _watchFairnessScore,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ev Yönetimi'), centerTitle: true),

      body: SafeArea(child: _buildBody()),
    );
  }
}

// ==================================================
// 2. EV BILGILERI VE UYELIK YONETIMI
// ==================================================

class _HouseMembershipView extends StatefulWidget {
  final String houseId;
  final String currentUserId;
  final HouseService houseService;

  final Stream<FairnessScoreResult> Function(String houseId)?
  watchFairnessScore;

  const _HouseMembershipView({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.houseService,
    this.watchFairnessScore,
  });

  @override
  State<_HouseMembershipView> createState() => _HouseMembershipViewState();
}

class _HouseMembershipViewState extends State<_HouseMembershipView> {
  late Stream<HouseModel?> _houseStream;

  late Stream<List<HouseMemberModel>> _membersStream;

  bool _isEditingAvailability = false;

  @override
  void initState() {
    super.initState();

    _initializeStreams();
  }

  // Ev ve uyelik bilgilerini anlik olarak dinler.
  void _initializeStreams() {
    _houseStream = widget.houseService.watchHouse(widget.houseId);

    _membersStream = widget.houseService.watchMembers(widget.houseId);
  }

  // Baglanti veya veri hatasinda yeniden dener.
  void _retry() {
    setState(() {
      _initializeStreams();
    });
  }

  // Ev adini gunceller.
  Future<void> _renameHouse(String name) async {
    await widget.houseService.updateHouseName(
      houseId: widget.houseId,
      name: name,
    );
  }

  // Kullaniciya bilgi mesaji gosterir.
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Oturum acmis kullanicinin uyelik kaydini bulur.
  HouseMemberModel? _findCurrentMember(List<HouseMemberModel> members) {
    for (final member in members) {
      if (member.userId == widget.currentUserId) {
        return member;
      }
    }

    return null;
  }

  // Musaitlik duzenleme ekranini acar.
  Future<void> _openAvailabilityScreen(HouseMemberModel member) async {
    if (_isEditingAvailability) return;

    _isEditingAvailability = true;

    try {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => HouseAvailabilityScreen(
            initialAvailableDays: member.availableDays,

            onSave: (days) async {
              await widget.houseService.updateAvailability(
                houseId: widget.houseId,
                availableDays: days,
              );
            },
          ),
        ),
      );

      if (!mounted) return;

      if (saved == true) {
        _showMessage('Müsaitlik bilgileriniz güncellendi.');
      }
    } catch (_) {
      _showMessage('Müsaitlik ekranı açılamadı.');
    } finally {
      _isEditingAvailability = false;
    }
  }

  // Ev uyelerinin yuklenmesini ve gosterilmesini saglar.
  Widget _buildMembersView(HouseModel house) {
    return StreamBuilder<List<HouseMemberModel>>(
      stream: _membersStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _HouseErrorView(
            message: 'Ev üyeleri yüklenemedi.',
            onRetry: _retry,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return const _HouseLoadingView(message: 'Ev üyeleri yükleniyor...');
        }

        final members = snapshot.data ?? <HouseMemberModel>[];

        final currentMember = _findCurrentMember(members);

        if (currentMember == null) {
          return _HouseErrorView(
            message: 'Ev üyeliğiniz doğrulanamadı.',
            onRetry: _retry,
          );
        }

        final watchFairnessScore = widget.watchFairnessScore;

        return HouseDetailsView(
          house: house,
          members: members,
          currentUserId: widget.currentUserId,
          onRenameHouse: _renameHouse,
          onEditAvailability: () {
            _openAvailabilityScreen(currentMember);
          },
          fairnessScoreSection: watchFairnessScore == null
              ? null
              : FairnessScoreSection(
                  key: ValueKey(
                    'fairness-${widget.houseId}-${widget.currentUserId}',
                  ),
                  houseId: widget.houseId,
                  currentUserId: widget.currentUserId,
                  watchFairnessScore: watchFairnessScore,
                ),
        );
      },
    );
  }

  // Ev bilgilerini yukler.
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<HouseModel?>(
      stream: _houseStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _HouseErrorView(
            message: 'Ev bilgileri yüklenemedi.',
            onRetry: _retry,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return const _HouseLoadingView(message: 'Ev bilgileri yükleniyor...');
        }

        final house = snapshot.data;

        if (house == null) {
          return _HouseErrorView(
            message: 'Ev bilgileri bulunamadı.',
            onRetry: _retry,
          );
        }

        return _buildMembersView(house);
      },
    );
  }
}

// ==================================================
// 3. YUKLENME GOSTERGESI
// ==================================================

class _HouseLoadingView extends StatelessWidget {
  final String message;

  const _HouseLoadingView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const CircularProgressIndicator(),

            const SizedBox(height: 20),

            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================
// 4. HATA GOSTERGESI
// ==================================================

class _HouseErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const _HouseErrorView({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(Icons.error_outline, size: 60, color: theme.colorScheme.error),

            const SizedBox(height: 20),

            Text(
              'Bir Sorun Oluştu',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 12),

            Text(
              message,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),

            if (onRetry != null) ...[
              const SizedBox(height: 24),

              FilledButton.icon(
                onPressed: onRetry,

                icon: const Icon(Icons.refresh),

                label: const Text('Tekrar Dene'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

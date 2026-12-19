import 'package:material_ui/material_ui.dart';

import '../../data/turkey_locations.dart';
import '../../models/lifestyle_preferences.dart';
import '../../models/roommate_search_preferences.dart';
import '../../services/roommate_service.dart';

import 'roommate_questionnaire_screen.dart';
import 'roommate_results_screen.dart';
import 'roommate_requests_screen.dart';
import 'roommate_search_screen.dart';
import 'roommate_inbox_screen.dart';


class AppColors {
  static const Color primary = Color(0xFF7057C5);
  static const Color softLavender = Color(0xFFF0ECFC);
  static const Color lightBlue = Color(0xFFEAF1FC);

  static const Color textPrimary = Color(0xFF292638);
  static const Color textSecondary = Color(0xFF777485);

  static const Color border = Color(0xFFE8E5EF);

  static const Color success = Color(0xFF269B78);
  static const Color error = Color(0xFFE05252);
}
class RoommateScreen extends StatefulWidget {
  const RoommateScreen({super.key});

  @override
  State<RoommateScreen> createState() => _RoommateScreenState();
}

class _RoommateScreenState extends State<RoommateScreen> {
  final RoommateService _roommateService = RoommateService();

  LifestylePreferences _preferences = const LifestylePreferences();

  LifestylePreferences? _draft;

  // Konum ve bütçe tercihleri
  RoommateSearchPreferences? _searchPreferences;
  RoommateSearchPreferences? _searchDraft;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasError = false;
  bool _isPublished = false;
  bool _isChangingVisibility = false;

  // Eşleşmeye katılma koşulları
  bool get _canPublish =>
      _preferences.isComplete &&
      _draft == null &&
      _searchPreferences != null &&
      _searchDraft == null;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  // Kullanıcının kayıtlı tercihlerini getirir.
  Future<void> _loadPreferences() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final preferences = await _roommateService.getPreferences();

      final searchPreferences = await _roommateService.getSearchPreferences();

      final published = await _roommateService.isPublished();

      if (!mounted) return;

      setState(() {
        _preferences = preferences;
        _searchPreferences = searchPreferences;
        _isPublished = published;
      });
    } catch (e) {
      if (!mounted) return;

      debugPrint('Tercih yükleme hatası: $e');

      setState(() {
        _hasError = true;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Yaşam alışkanlığı anketini açar.
  Future<void> _openQuestionnaire() async {
    final result = await Navigator.push<LifestylePreferences>(
      context,
      MaterialPageRoute<LifestylePreferences>(
        builder: (context) => RoommateQuestionnaireScreen(
          initialPreferences: _draft ?? _preferences,
        ),
      ),
    );

    if (!mounted || result == null) return;

    await _savePreferences(result);
  }

  // Yaşam tercihlerini kaydeder.
  Future<void> _savePreferences(LifestylePreferences preferences) async {
    if (_isSaving || _isChangingVisibility) return;

    setState(() {
      _isSaving = true;
      _draft = preferences;
    });

    try {
      await _roommateService.savePreferences(preferences);

      if (!mounted) return;

      setState(() {
        _preferences = preferences;
        _draft = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Yaşam tercihlerin başarıyla kaydedildi.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('Tercih kaydetme hatası: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tercihler kaydedilemedi. Tekrar deneyin.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // YENİ: Arama tercihleri ekranını açar.
  Future<void> _openSearchPreferences() async {
    if (_isSaving || _isChangingVisibility) return;

    final result = await Navigator.push<RoommateSearchPreferences>(
      context,
      MaterialPageRoute<RoommateSearchPreferences>(
        builder: (context) => RoommateSearchScreen(
          initialPreferences: _searchDraft ?? _searchPreferences,
        ),
      ),
    );

    if (!mounted || result == null) return;

    await _saveSearchPreferences(result);
  }

  // YENİ: Arama tercihlerini Firebase'e kaydeder.
  Future<void> _saveSearchPreferences(
    RoommateSearchPreferences preferences,
  ) async {
    if (_isSaving || _isChangingVisibility) return;

    setState(() {
      _isSaving = true;
      _searchDraft = preferences;
    });

    try {
      await _roommateService.saveSearchPreferences(preferences);

      if (!mounted) return;

      setState(() {
        _searchPreferences = preferences;
        _searchDraft = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Arama tercihlerin kaydedildi.')),
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('Arama tercihleri kaydetme hatası: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Arama tercihleri kaydedilemedi. Tekrar deneyin.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Eşleşmeye katılma veya ayrılma işlemi.
  Future<void> _togglePublication() async {
    if (_isChangingVisibility || _isSaving) return;

    final wasPublished = _isPublished;

    if (!wasPublished && !_canPublish) {
      return;
    }

    setState(() {
      _isChangingVisibility = true;
    });

    try {
      if (wasPublished) {
        await _roommateService.unpublishProfile();
      } else {
        await _roommateService.publishProfile();
      }

      if (!mounted) return;

      setState(() {
        _isPublished = !wasPublished;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isPublished
                ? 'Artık eşleşmeye açıksın.'
                : 'Eşleşme sisteminden ayrıldın.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('Eşleşme profili hatası: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('İşlem gerçekleştirilemedi. Tekrar deneyin.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isChangingVisibility = false;
        });
      }
    }
  }

  // Eşleşme sonuçlarını açar.
  void _openResults() {
    if (!_isPublished || !_canPublish || _isSaving || _isChangingVisibility) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RoommateResultsScreen(preferences: _preferences),
      ),
    );
  }

  // Tanışma istekleri ekranını açar.
  void _openRequests() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RoommateRequestsScreen()),
    );
  }
  void _openInbox() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RoommateInboxScreen(),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required Color iconBackground,
    required VoidCallback? onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 16,
              horizontal: 6,
            ),
            child: Column(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: iconBackground,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Arama tercihleri kartı
  Widget _buildSearchPreferencesCard() {
    final preferences = _searchPreferences;
    final isBusy = _isSaving || _isChangingVisibility;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          ListTile(
            enabled: !isBusy,
            onTap: isBusy ? null : _openSearchPreferences,
            contentPadding: const EdgeInsets.all(16),
            leading: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.softLavender,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.location_on_outlined,
                color: AppColors.primary,
              ),
            ),
            title: const Text(
              'Arama tercihlerim',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                preferences == null
                    ? 'Konum, bütçe ve ev durumunu belirle'
                    : '${TurkeyLocations.cities[preferences.cityCode] ?? preferences.cityCode.toString()}, '
                    '${preferences.district ?? 'Tüm ilçeler'}\n'
                    '${preferences.minBudget} - ${preferences.maxBudget} TL / ay (kişi başı)\n'
                    '${preferences.housingStatus == HousingStatus.hasHome
                    ? 'Evim var, ev arkadaşı arıyorum.'
                    : 'Ev ve ev arkadaşı arıyorum.'}',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.6,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right,
              color: AppColors.primary,
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 17,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _isPublished
                        ? 'Profilin eşleşmeye açık. Arama tercihlerin diğer kullanıcılarla paylaşılır.'
                        : 'Arama tercihlerin eşleşmeye katıldığında paylaşılır.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_searchDraft != null && !_isSaving)
            TextButton(
              onPressed: isBusy
                  ? null
                  : () => _saveSearchPreferences(_searchDraft!),
              child: const Text('Tercihleri Tekrar Kaydet'),
            ),
        ],
      ),
    );
  }

  // Eşleşmeye katılma kartı
  Widget _buildPublicationCard() {
    final isBusy = _isChangingVisibility || _isSaving;

    const sharingInfo =
        'Eşleşmeye katıldığında adın, yaşam alışkanlıkların, '
        'şehir, ilçe, kira bütçen ve ev arama durumun '
        'diğer kayıtlı kullanıcılarla paylaşılır.';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.visibility_outlined,
                color: AppColors.primary,
                size: 23,
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Eşleşme durumum',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isPublished
                      ? AppColors.success
                      : Colors.grey,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _isPublished ? 'Aktif' : 'Pasif',
                style: TextStyle(
                  color: _isPublished
                      ? AppColors.success
                      : Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (!_canPublish && !_isPublished) ...[
            const SizedBox(height: 12),
            const Text(
              'Eşleşmeye katılmak için yaşam ve arama tercihlerini tamamla.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_isPublished)
            OutlinedButton(
              onPressed: isBusy ? null : _togglePublication,
              child: Text(
                _isChangingVisibility
                    ? 'İşlem yapılıyor...'
                    : 'Eşleşmeden Ayrıl',
              ),
            )
          else
            ElevatedButton(
              onPressed: isBusy || !_canPublish
                  ? null
                  : () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Eşleşmeye Katıl'),
                    content: const Text(sharingInfo),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(
                          dialogContext,
                          false,
                        ),
                        child: const Text('Vazgeç'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(
                          dialogContext,
                          true,
                        ),
                        child: const Text('Katıl'),
                      ),
                    ],
                  ),
                );

                if (!mounted || confirmed != true) return;

                await _togglePublication();
              },
              child: Text(
                _isChangingVisibility
                    ? 'İşlem yapılıyor...'
                    : 'Eşleşmeye Katıl',
              ),
            ),
          TextButton.icon(
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Paylaşılan profil bilgileri'),
                  content: const Text(sharingInfo),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Kapat'),
                    ),
                  ],
                ),
              );
            },
            icon: const Icon(Icons.info_outline, size: 16),
            label: const Text('Paylaşılan profil bilgileri'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _isSaving || _isChangingVisibility;

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: AppColors.error,
            ),
            const SizedBox(height: 12),
            const Text('Tercihler yüklenemedi.'),
            TextButton(
              onPressed: _loadPreferences,
              child: const Text('Tekrar Dene'),
            ),
            TextButton(
              onPressed: _openRequests,
              child: const Text('Tanışma İsteklerim'),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Başlık
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Ev Arkadaşı Bul',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Karşılama alanı
            Container(
              height: 125,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFDCD2FA),
                    Color(0xFFE1EAFE),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -12,
                    top: -30,
                    child: Icon(
                      Icons.home_work_outlined,
                      size: 120,
                      color: AppColors.primary.withValues(alpha: 0.13),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Birlikte yaşamak güzel.',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF40346F),
                        ),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Sana uyum sağlayan ev arkadaşını keşfet.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.circle,
                            size: 9,
                            color: _isPublished
                                ? AppColors.success
                                : Colors.grey,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isPublished
                                ? 'Profilin aktif'
                                : 'Profilin henüz aktif değil',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Üç ana erişim kartı
            Row(
              children: [
                _buildActionCard(
                  icon: Icons.people_outline,
                  title: 'Eşleşmeler',
                  subtitle: 'Uyumlu kişileri keşfet',
                  iconColor: AppColors.primary,
                  iconBackground: AppColors.softLavender,
                  onTap: isBusy || !_isPublished || !_canPublish
                      ? null
                      : _openResults,
                ),
                const SizedBox(width: 10),
                _buildActionCard(
                  icon: Icons.mail_outline,
                  title: 'İstekler',
                  subtitle: 'Tanışma isteklerin',
                  iconColor: const Color(0xFF557BC0),
                  iconBackground: AppColors.lightBlue,
                  onTap: isBusy ? null : _openRequests,
                ),
                const SizedBox(width: 10),
                _buildActionCard(
                  icon: Icons.forum_outlined,
                  title: 'Mesajlar',
                  subtitle: 'Sohbetlerini görüntüle',
                  iconColor: AppColors.primary,
                  iconBackground: AppColors.softLavender,
                  onTap: isBusy ? null : _openInbox,
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Tercihler başlığı
            const Text(
              'Tercihlerim',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),

            const SizedBox(height: 12),

            // Yaşam tercihleri
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: ListTile(
                enabled: !isBusy,
                onTap: isBusy ? null : _openQuestionnaire,
                contentPadding: const EdgeInsets.all(14),
                leading: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.softLavender,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.assignment_outlined,
                    color: AppColors.primary,
                  ),
                ),
                title: const Text(
                  'Yaşam tercihlerim',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  _preferences.isComplete && _draft == null
                      ? 'Tercihlerimi düzenle'
                      : 'Uyum profilimi oluştur',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: _isSaving
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(
                  Icons.chevron_right,
                  color: AppColors.primary,
                ),
              ),
            ),

            // Kaydedilmemiş yaşam tercihleri
            if (_draft != null && !_isSaving) ...[
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.error_outline,
                    color: AppColors.error,
                  ),
                  title: const Text(
                    'Kaydedilmemiş tercihler var.',
                  ),
                  trailing: TextButton(
                    onPressed: isBusy
                        ? null
                        : () => _savePreferences(_draft!),
                    child: const Text('Tekrar Dene'),
                  ),
                ),
              ),
            ],

            // Uyum profilinin hazır olduğunu göster
            if (_preferences.isComplete && _draft == null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Uyum profilin hazır',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Yaşam tercihlerin kaydedildi.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Arama tercihleri
            _buildSearchPreferencesCard(),

            const SizedBox(height: 16),

            // Eşleşme durumu
            _buildPublicationCard(),
          ],
        ),
      ),
    );
  }
}

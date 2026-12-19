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

  // Arama tercihleri kartı
  Widget _buildSearchPreferencesCard() {
    final preferences = _searchPreferences;
    final isBusy = _isSaving || _isChangingVisibility;

    return Material(
      color: Colors.teal.shade50,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            enabled: !isBusy,
            onTap: isBusy ? null : _openSearchPreferences,

            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),

            leading: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.teal.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.location_on_outlined,
                color: Colors.teal,
                size: 26,
              ),
            ),

            title: const Text(
              'Arama tercihlerim',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),

            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                preferences == null
                    ? (_searchDraft == null
                    ? 'Konum, bütçe ve ev durumunu belirle'
                    : 'Tercihlerimi düzenle')
                    : '${TurkeyLocations.cities[preferences.cityCode] ?? preferences.cityCode.toString()}, '
                    '${preferences.district ?? 'Tüm ilçeler'}\n'
                    '${preferences.minBudget} - '
                    '${preferences.maxBudget} TL / ay (kişi başı)\n'
                    '${preferences.housingStatus == HousingStatus.hasHome
                    ? 'Evim var, ev arkadaşı arıyorum.'
                    : 'Ev ve ev arkadaşı arıyorum.'}',
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),

            trailing: const Icon(
              Icons.chevron_right,
              color: Colors.teal,
            ),
          ),

          // Veri paylaşımı bilgilendirmesi
          const Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Text(
              _isPublished
                  ? 'Profilin eşleşmeye açık. Arama tercihlerin '
                  'diğer kayıtlı kullanıcılarla paylaşılır.'
                  : 'Arama tercihlerin, eşleşmeye katıldığında '
                  'diğer kayıtlı kullanıcılarla paylaşılır.',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
          ),

          // Kaydetme başarısız olduğunda
          if (_searchDraft != null && !_isSaving)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Kaydedilmemiş arama tercihlerin var.',
                    style: TextStyle(
                      color: Colors.black87,
                      fontSize: 13,
                    ),
                  ),

                  TextButton(
                    onPressed: isBusy
                        ? null
                        : () => _saveSearchPreferences(_searchDraft!),
                    child: const Text('Tekrar Dene'),
                  ),
                ],
              ),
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

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  _isPublished
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: Colors.teal,
                  size: 26,
                ),

                const SizedBox(width: 10),

                const Expanded(
                  child: Text(
                    'Eşleşme durumum',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isPublished
                        ? Colors.teal
                        : Colors.grey,
                  ),
                ),

                const SizedBox(width: 6),

                Text(
                  _isPublished ? 'Aktif' : 'Pasif',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: _isPublished
                        ? Colors.teal
                        : Colors.grey,
                  ),
                ),
              ],
            ),

            // Eksik tercihler varsa göster.
            if (!_canPublish) ...[
              const SizedBox(height: 12),

              const Text(
                'Yaşam ve arama tercihlerini tamamlayıp kaydet.',
                style: TextStyle(fontSize: 12),
              ),
            ],

            const SizedBox(height: 12),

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

                  if (_isSaving ||
                      _isChangingVisibility ||
                      _isPublished ||
                      !_canPublish) {
                    return;
                  }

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
              icon: const Icon(
                Icons.info_outline,
                size: 16,
              ),
              label: const Text(
                'Paylaşılan profil bilgileri',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final isBusy = _isSaving || _isChangingVisibility;

    // Yükleme ekranı
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Hata ekranı
    if (_hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.error_outline, size: 48),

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

    // Ana ev arkadaşı ekranı
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Ev Arkadaşı Bul',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _openInbox,
                  icon: const Icon(Icons.chat_bubble_outline),
                  tooltip: 'Mesajlar',
                ),
              ],
            ),
            const SizedBox(height: 16),
          // Eşleşmeler ve tanışma istekleri
            Row(
              children: [
                Expanded(
                  child: Material(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: isBusy || !_isPublished || !_canPublish
                          ? null
                          : _openResults,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 8,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 26,
                              color: isBusy || !_isPublished || !_canPublish
                                  ? Colors.grey
                                  : Colors.teal,
                            ),

                            const SizedBox(height: 8),

                            Text(
                              'Eşleşmeler',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isBusy || !_isPublished || !_canPublish
                                    ? Colors.grey
                                    : Colors.teal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Material(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: isBusy ? null : _openRequests,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 8,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.mail_outline,
                              size: 26,
                              color: isBusy ? Colors.grey : Colors.teal,
                            ),

                            const SizedBox(height: 8),

                            Text(
                              'İstekler',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isBusy ? Colors.grey : Colors.teal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          // Yaşam alışkanlığı anketi kartı
            Material(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(16),
              child: ListTile(
                enabled: !isBusy,
                onTap: isBusy ? null : _openQuestionnaire,

                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),

                leading: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.assignment_outlined,
                    color: Colors.teal,
                    size: 26,
                  ),
                ),

                title: const Text(
                  'Yaşam tercihlerim',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),

                subtitle: Text(
                  _preferences.isComplete || _draft != null
                      ? 'Tercihlerimi düzenle'
                      : 'Uyum profilimi oluştur',
                  style: const TextStyle(
                    color: Colors.black54,
                  ),
                ),

                trailing: _isSaving
                    ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(
                  Icons.chevron_right,
                  color: Colors.teal,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Yaşam alışkanlıkları tamamlandıysa
            if (_preferences.isComplete && _draft == null)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.check_circle_outline, color: Colors.teal),

                  title: Text('Uyum profilin hazır'),

                  subtitle: Text('Yaşam tercihlerin kaydedildi.'),
                ),
              ),

            // Yaşam tercihleri kaydedilemediyse
            if (_draft != null && !_isSaving)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.error_outline),

                  title: const Text('Kaydedilmemiş tercihler var.'),

                  trailing: TextButton(
                    onPressed: isBusy ? null : () => _savePreferences(_draft!),

                    child: const Text('Tekrar Dene'),
                  ),
                ),
              ),

            const SizedBox(height: 16),

            // YENİ: Arama tercihleri kartı
            _buildSearchPreferencesCard(),

            const SizedBox(height: 16),

            // Eşleşmeye katılma kartı
            _buildPublicationCard(),

            // Bilgilendirme bölümü

          ],
        ),
      ),
    );
  }
}

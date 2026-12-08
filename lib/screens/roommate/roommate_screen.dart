import 'package:material_ui/material_ui.dart';

import '../../data/turkey_locations.dart';
import '../../models/lifestyle_preferences.dart';
import '../../models/roommate_search_preferences.dart';
import '../../services/roommate_service.dart';

import 'roommate_questionnaire_screen.dart';
import 'roommate_results_screen.dart';
import 'roommate_requests_screen.dart';
import 'roommate_search_screen.dart';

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

  // YENİ: Arama tercihleri kartı
  Widget _buildSearchPreferencesCard() {
    final preferences = _searchPreferences;

    final isBusy = _isSaving || _isChangingVisibility;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.location_on_outlined, color: Colors.teal),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'Arama Tercihlerim',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Henüz tercih oluşturulmadıysa
            if (preferences == null)
              const Text(
                'Şehir, ilçe, kira bütçesi ve '
                'ev arama durumunu belirle.',
              )
            else ...[
              // Konum bilgisi
              Text(
                'Konum: '
                '${TurkeyLocations.cities[preferences.cityCode] ?? preferences.cityCode.toString()}, '
                '${preferences.district ?? 'Tüm ilçeler'}',
              ),

              const SizedBox(height: 6),

              // Bütçe bilgisi
              Text(
                'Aylık kişi başı kira: '
                '${preferences.minBudget} - '
                '${preferences.maxBudget} TL',
              ),

              const SizedBox(height: 6),

              // Ev arama durumu
              Text(
                preferences.housingStatus == HousingStatus.hasHome
                    ? 'Evim var, ev arkadaşı arıyorum.'
                    : 'Ev ve ev arkadaşı arıyorum.',
              ),
            ],

            const SizedBox(height: 12),

            // Veri paylaşımı bilgilendirmesi
            Text(
              _isPublished
                  ? 'Profilin eşleşmeye açık. Kaydettiğin '
                        'arama tercihleri diğer kayıtlı '
                        'kullanıcılarla paylaşılır.'
                  : 'Arama tercihlerin, eşleşmeye '
                        'katıldığında diğer kayıtlı '
                        'kullanıcılarla paylaşılır.',
              style: const TextStyle(fontSize: 12),
            ),

            const SizedBox(height: 12),

            ElevatedButton.icon(
              onPressed: isBusy ? null : _openSearchPreferences,

              icon: const Icon(Icons.edit_outlined),

              label: Text(
                preferences == null && _searchDraft == null
                    ? 'Arama Tercihlerimi Oluştur'
                    : 'Arama Tercihlerimi Düzenle',
              ),
            ),

            // Kaydetme başarısız olduğunda
            if (_searchDraft != null && !_isSaving) ...[
              const SizedBox(height: 8),

              const Text('Kaydedilmemiş arama tercihlerin var.'),

              TextButton(
                onPressed: isBusy
                    ? null
                    : () => _saveSearchPreferences(_searchDraft!),

                child: const Text('Tekrar Dene'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Eşleşmeye katılma kartı
  Widget _buildPublicationCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Icon(
              _isPublished ? Icons.visibility : Icons.visibility_off,

              size: 40,
              color: Colors.teal,
            ),

            const SizedBox(height: 12),

            Text(
              _isPublished ? 'Eşleşmeye Açıksın' : 'Eşleşmeye Kapalı',

              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            Text(
              _isPublished
                  ? (_canPublish
                        ? 'Diğer kullanıcılar seni eşleşme '
                              'sonuçlarında görebilir.'
                        : 'Profilin yayınlanmış. '
                              'Eşleşmeleri görmek için eksik '
                              'tercihlerini tamamla veya '
                              'eşleşmeden ayrıl.')
                  : 'Eşleşmeye katılarak uyumlu '
                        'kişilerle tanışabilirsin.',
            ),

            const SizedBox(height: 8),

            const Text(
              'Eşleşmeye katıldığında adın, yaşam '
              'alışkanlıkların, şehir, ilçe, kira '
              'bütçen ve ev arama durumun diğer '
              'kayıtlı kullanıcılarla paylaşılır.',

              style: TextStyle(fontSize: 12),
            ),

            const SizedBox(height: 16),

            // Eksik tercihler varsa bilgilendir
            if (!_isPublished && !_canPublish) ...[
              const Text(
                'Eşleşmeye katılmak için yaşam ve '
                'arama tercihlerini tamamlayıp kaydet.',
              ),

              const SizedBox(height: 12),
            ],

            ElevatedButton(
              onPressed:
                  _isChangingVisibility ||
                      _isSaving ||
                      (!_isPublished && !_canPublish)
                  ? null
                  : _togglePublication,

              child: Text(
                _isChangingVisibility
                    ? 'İşlem yapılıyor...'
                    : _isPublished
                    ? 'Eşleşmeden Ayrıl'
                    : 'Eşleşmeye Katıl',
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
            const Text(
              'Ev Arkadaşı Bul',

              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 20),

            // Yaşam alışkanlığı anketi kartı
            Container(
              padding: const EdgeInsets.all(24),

              decoration: BoxDecoration(
                color: Colors.teal.shade50,
                borderRadius: BorderRadius.circular(20),
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  const Icon(
                    Icons.people_outline,
                    size: 60,
                    color: Colors.teal,
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Sana uygun ev arkadaşını bul!',

                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Yaşam alışkanlıklarını belirle ve '
                    'sana uyumlu kişilerle eşleş.',

                    style: TextStyle(color: Colors.black87),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,

                    child: ElevatedButton(
                      onPressed: isBusy ? null : _openQuestionnaire,

                      child: _isSaving
                          ? const CircularProgressIndicator()
                          : Text(
                              _preferences.isComplete || _draft != null
                                  ? 'Tercihlerimi Düzenle'
                                  : 'Uyum Profilimi Oluştur',
                            ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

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

            const SizedBox(height: 20),

            // YENİ: Arama tercihleri kartı
            _buildSearchPreferencesCard(),

            const SizedBox(height: 20),

            // Eşleşmeye katılma kartı
            _buildPublicationCard(),

            const SizedBox(height: 20),

            // Eşleşme sonuçlarını görüntüle
            if (_isPublished && _canPublish)
              ElevatedButton.icon(
                onPressed: isBusy ? null : _openResults,

                icon: const Icon(Icons.people_outline),

                label: const Text('Uyumlu Kişileri Gör'),

                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),

            const SizedBox(height: 12),

            // Tanışma istekleri
            OutlinedButton.icon(
              onPressed: isBusy ? null : _openRequests,

              icon: const Icon(Icons.mail_outline),

              label: const Text('Tanışma İsteklerim'),

              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),

            const SizedBox(height: 24),

            // Bilgilendirme bölümü
            const Text(
              'Nasıl Çalışır?',

              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 16),

            const Card(
              child: ListTile(
                leading: Icon(Icons.assignment_outlined),

                title: Text('Anketi Doldur'),

                subtitle: Text('Yaşam alışkanlıklarını belirle.'),
              ),
            ),

            const Card(
              child: ListTile(
                leading: Icon(Icons.location_on_outlined),

                title: Text('Arama Tercihlerini Belirle'),

                subtitle: Text(
                  'Konumunu, bütçeni ve ev arama '
                  'durumunu seç.',
                ),
              ),
            ),

            const Card(
              child: ListTile(
                leading: Icon(Icons.calculate_outlined),

                title: Text('Uyumunu Hesapla'),

                subtitle: Text('Sana uygun kişilerle eşleş.'),
              ),
            ),

            const Card(
              child: ListTile(
                leading: Icon(Icons.people_outline),

                title: Text('Ev Arkadaşını Bul'),

                subtitle: Text(
                  'Uyumlu kişileri incele ve '
                  'tanışma isteği gönder.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

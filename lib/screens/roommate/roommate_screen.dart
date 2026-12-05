import 'package:material_ui/material_ui.dart';

import '../../models/lifestyle_preferences.dart';
import '../../services/roommate_service.dart';
import 'roommate_questionnaire_screen.dart';
import 'roommate_results_screen.dart';
import 'roommate_requests_screen.dart';

class RoommateScreen extends StatefulWidget {
  const RoommateScreen({super.key});

  @override
  State<RoommateScreen> createState() => _RoommateScreenState();
}

class _RoommateScreenState extends State<RoommateScreen> {
  final RoommateService _roommateService = RoommateService();

  LifestylePreferences _preferences = const LifestylePreferences();

  LifestylePreferences? _draft;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasError = false;
  bool _isPublished = false;
  bool _isChangingVisibility = false;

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

      final published = await _roommateService.isPublished();

      if (!mounted) return;

      setState(() {
        _preferences = preferences;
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

  // Anket ekranını açar.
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

  // Eşleşmeye katılma veya ayrılma işlemi.
  Future<void> _togglePublication() async {
    if (_isChangingVisibility || _isSaving) return;

    final wasPublished = _isPublished;

    if (!wasPublished && (!_preferences.isComplete || _draft != null)) {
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
                  ? 'Diğer kullanıcılar seni eşleşme '
                        'sonuçlarında görebilir.'
                  : 'Eşleşmeye katılarak uyumlu '
                        'kişilerle tanışabilirsin.',
            ),

            const SizedBox(height: 8),

            const Text(
              'Eşleşmeye katıldığında adın ve yaşam '
              'tercihlerin diğer kayıtlı kullanıcılarla '
              'paylaşılır.',

              style: TextStyle(fontSize: 12),
            ),

            const SizedBox(height: 16),

            ElevatedButton(
              onPressed:
                  _isChangingVisibility ||
                      _isSaving ||
                      (!_isPublished && _draft != null)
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

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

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

            // Tamamlanan profil bilgisi
            if (_preferences.isComplete && _draft == null)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.check_circle_outline, color: Colors.teal),

                  title: Text('Uyum profilin hazır'),

                  subtitle: Text('Yaşam tercihlerin kaydedildi.'),
                ),
              ),

            // Kaydedilemeyen tercihler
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

            if (_preferences.isComplete || _isPublished)
              _buildPublicationCard(),

            const SizedBox(height: 20),

            // Eşleşme sonuçları butonu
            if (_isPublished && _preferences.isComplete && _draft == null)
              ElevatedButton.icon(
                onPressed: isBusy ? null : _openResults,

                icon: const Icon(Icons.people_outline),

                label: const Text('Uyumlu Kişileri Gör'),

                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.all(16),
                ),
              ),

            const SizedBox(height: 12),

            // Tanışma istekleri butonu
            OutlinedButton.icon(
              onPressed: isBusy ? null : _openRequests,

              icon: const Icon(Icons.mail_outline),

              label: const Text('Tanışma İsteklerim'),

              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),

            const SizedBox(height: 24),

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

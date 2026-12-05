import 'package:material_ui/material_ui.dart';

import '../../models/lifestyle_preferences.dart';

class RoommateQuestionnaireScreen extends StatefulWidget {
  final LifestylePreferences initialPreferences;

  const RoommateQuestionnaireScreen({
    super.key,
    this.initialPreferences = const LifestylePreferences(),
  });

  @override
  State<RoommateQuestionnaireScreen> createState() =>
      _RoommateQuestionnaireScreenState();
}

class _RoommateQuestionnaireScreenState
    extends State<RoommateQuestionnaireScreen> {
  CleanlinessPreference? _cleanliness;
  SleepNoisePreference? _sleepNoise;
  GuestPreference? _guests;
  SmokingPreference? _smoking;
  SharedShoppingPreference? _sharedShopping;

  @override
  void initState() {
    super.initState();

    _cleanliness = widget.initialPreferences.cleanliness;
    _sleepNoise = widget.initialPreferences.sleepNoise;
    _guests = widget.initialPreferences.guests;
    _smoking = widget.initialPreferences.smoking;
    _sharedShopping = widget.initialPreferences.sharedShopping;
  }

  // Anket cevaplarından yaşam tercihleri nesnesi oluşturur.
  LifestylePreferences get _preferences {
    return LifestylePreferences(
      cleanliness: _cleanliness,
      sleepNoise: _sleepNoise,
      guests: _guests,
      smoking: _smoking,
      sharedShopping: _sharedShopping,
    );
  }

  // Cevaplanan soru sayısı
  int get _answeredCount {
    return [
      _cleanliness,
      _sleepNoise,
      _guests,
      _smoking,
      _sharedShopping,
    ].where((value) => value != null).length;
  }

  // Anket sonucunu önceki ekrana gönderir.
  void _savePreferences() {
    if (!_preferences.isComplete) return;

    Navigator.pop(context, _preferences);
  }

  // Her anket sorusu için ortak arayüz bileşeni
  Widget _buildQuestion<T extends Enum>({
    required String title,
    required Map<T, String> options,
    required T? selectedValue,
    required ValueChanged<T> onChanged,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,

              children: options.entries.map((entry) {
                return ChoiceChip(
                  label: Text(entry.value),

                  selected: selectedValue == entry.key,

                  onSelected: (_) {
                    setState(() {
                      onChanged(entry.key);
                    });
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yaşam Alışkanlıklarım')),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              const Text(
                'Uyum Profilini Oluştur',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              const Text(
                'Sana uygun ev arkadaşlarını bulabilmemiz '
                'için yaşam alışkanlıklarını belirt.',
              ),

              const SizedBox(height: 20),

              Text('Cevaplanan soru: $_answeredCount / 5'),

              const SizedBox(height: 8),

              LinearProgressIndicator(value: _answeredCount / 5),

              const SizedBox(height: 24),

              // 1. Temizlik
              _buildQuestion<CleanlinessPreference>(
                title: '1. Temizlik konusunda nasılsın?',
                selectedValue: _cleanliness,

                options: const {
                  CleanlinessPreference.relaxed: 'Rahat',
                  CleanlinessPreference.balanced: 'Dengeli',
                  CleanlinessPreference.strict: 'Titiz',
                },

                onChanged: (value) {
                  _cleanliness = value;
                },
              ),

              // 2. Uyku ve gürültü
              _buildQuestion<SleepNoisePreference>(
                title: '2. Uyku ve gürültü düzenin nasıl?',
                selectedValue: _sleepNoise,

                options: const {
                  SleepNoisePreference.earlyQuiet: 'Erken uyurum',
                  SleepNoisePreference.lateActive: 'Gece aktifim',
                  SleepNoisePreference.flexible: 'Esnek',
                },

                onChanged: (value) {
                  _sleepNoise = value;
                },
              ),

              // 3. Misafir
              _buildQuestion<GuestPreference>(
                title: '3. Ne sıklıkla misafir ağırlarsın?',
                selectedValue: _guests,

                options: const {
                  GuestPreference.rarely: 'Nadiren',
                  GuestPreference.sometimes: 'Bazen',
                  GuestPreference.often: 'Sık',
                },

                onChanged: (value) {
                  _guests = value;
                },
              ),

              // 4. Sigara
              _buildQuestion<SmokingPreference>(
                title: '4. Evde sigara kullanılabilir mi?',
                selectedValue: _smoking,

                options: const {
                  SmokingPreference.noSmoking: 'Hayır',
                  SmokingPreference.smokingAllowed: 'Evet',
                },

                onChanged: (value) {
                  _smoking = value;
                },
              ),

              // 5. Ortak alışveriş
              _buildQuestion<SharedShoppingPreference>(
                title: '5. Ortak alışveriş tercihin nedir?',
                selectedValue: _sharedShopping,

                options: const {
                  SharedShoppingPreference.individual: 'Bireysel',
                  SharedShoppingPreference.shared: 'Ortak',
                  SharedShoppingPreference.flexible: 'Esnek',
                },

                onChanged: (value) {
                  _sharedShopping = value;
                },
              ),

              const SizedBox(height: 16),

              ElevatedButton(
                onPressed: _preferences.isComplete ? _savePreferences : null,

                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),

                child: const Text('Tercihleri Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

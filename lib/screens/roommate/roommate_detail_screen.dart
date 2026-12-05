import 'package:material_ui/material_ui.dart';

import '../../algorithms/roommate_matching.dart';
import '../../models/lifestyle_preferences.dart';
import '../../models/roommate_profile.dart';

class RoommateDetailScreen extends StatelessWidget {
  final LifestylePreferences myPreferences;
  final RoommateProfile profile;
  final RoommateMatchResult result;

  const RoommateDetailScreen({
    super.key,
    required this.myPreferences,
    required this.profile,
    required this.result,
  });

  // Enum değerlerinin Türkçe karşılıkları
  static const Map<Enum, String> _labels = {
    CleanlinessPreference.relaxed: 'Rahat',
    CleanlinessPreference.balanced: 'Dengeli',
    CleanlinessPreference.strict: 'Titiz',

    SleepNoisePreference.earlyQuiet: 'Erken ve sessiz',
    SleepNoisePreference.lateActive: 'Gece aktif',
    SleepNoisePreference.flexible: 'Esnek',

    GuestPreference.rarely: 'Nadiren',
    GuestPreference.sometimes: 'Bazen',
    GuestPreference.often: 'Sık',

    SmokingPreference.noSmoking: 'Sigara yasak',
    SmokingPreference.smokingAllowed: 'Sigara içilebilir',

    SharedShoppingPreference.individual: 'Bireysel',
    SharedShoppingPreference.shared: 'Ortak',
    SharedShoppingPreference.flexible: 'Esnek',
  };

  // Enum değerini kullanıcıya gösterilecek metne çevirir.
  String _getLabel(Enum? value) {
    return _labels[value] ?? 'Belirtilmemiş';
  }

  // Uyum puanına göre renk seçer.
  Color _getScoreColor(double score) {
    if (score >= 80) {
      return Colors.teal;
    }

    if (score >= 60) {
      return Colors.orange;
    }

    return Colors.red;
  }

  // Kriter bazında değerlendirme oluşturur.
  String _getEvaluation(double score) {
    if (score == 100) {
      return 'Tercihleriniz tamamen aynı.';
    }

    if (score >= 75) {
      return 'Tercihleriniz büyük ölçüde uyumlu.';
    }

    if (score >= 50) {
      return 'Ortak bir düzen belirleyebilirsiniz.';
    }

    return 'Bu konuda tercihleriniz farklı.';
  }

  // Her kriter için karşılaştırma kartı oluşturur.
  Widget _buildCriterion({
    required String key,
    required String title,
    required IconData icon,
    required Enum? myValue,
    required Enum? otherValue,
  }) {
    final score = result.criteriaScores[key]!;
    final weight = RoommateMatching.weights[key]!;

    final contribution = score * weight / 100;
    final color = _getScoreColor(score);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Row(
              children: [
                Icon(icon, color: Colors.teal),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                Text(
                  '%${score.toStringAsFixed(0)}',
                  style: TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildPreference('Senin tercihin', _getLabel(myValue)),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: _buildPreference(
                    profile.displayName,
                    _getLabel(otherValue),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            LinearProgressIndicator(value: score / 100, color: color),

            const SizedBox(height: 12),

            Text(_getEvaluation(score), style: TextStyle(color: color)),

            const SizedBox(height: 8),

            Text(
              'Toplam uyuma katkısı: '
              '${contribution.toStringAsFixed(2)}'
              ' / ${weight.toStringAsFixed(0)} puan',

              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // İki kullanıcının tercih kutularını oluşturur.
  Widget _buildPreference(String title, String value) {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: Colors.teal.shade50,
        borderRadius: BorderRadius.circular(12),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),

          const SizedBox(height: 6),

          Text(
            value,
            style: const TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = result.score;
    final color = _getScoreColor(score);

    final otherPreferences = profile.preferences;

    return Scaffold(
      appBar: AppBar(title: const Text('Uyum Analizi')),

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),

          children: [
            // Genel uyum kartı
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),

                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: Colors.teal.shade50,

                      child: Text(
                        profile.displayName.substring(0, 1).toUpperCase(),

                        style: const TextStyle(
                          color: Colors.teal,
                          fontSize: 28,
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      profile.displayName,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Dairesel uyum göstergesi
                    SizedBox(
                      width: 140,
                      height: 140,

                      child: Stack(
                        alignment: Alignment.center,

                        children: [
                          SizedBox(
                            width: 140,
                            height: 140,

                            child: CircularProgressIndicator(
                              value: score / 100,
                              strokeWidth: 10,
                              color: color,
                              backgroundColor: Colors.grey.shade200,
                            ),
                          ),

                          Column(
                            mainAxisSize: MainAxisSize.min,

                            children: [
                              Text(
                                '%${score.toStringAsFixed(2)}',

                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: color,
                                ),
                              ),

                              const Text('Genel uyum'),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    Text(
                      result.compatibilityLevel,
                      style: TextStyle(
                        fontSize: 20,
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Yaşam Alışkanlıklarınız',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 16),

            // 1. Temizlik
            _buildCriterion(
              key: 'cleanliness',
              title: 'Temizlik',
              icon: Icons.cleaning_services_outlined,
              myValue: myPreferences.cleanliness,
              otherValue: otherPreferences.cleanliness,
            ),

            // 2. Uyku ve gürültü
            _buildCriterion(
              key: 'sleepNoise',
              title: 'Uyku ve Gürültü',
              icon: Icons.nightlight_outlined,
              myValue: myPreferences.sleepNoise,
              otherValue: otherPreferences.sleepNoise,
            ),

            // 3. Misafir
            _buildCriterion(
              key: 'guests',
              title: 'Misafir Alışkanlığı',
              icon: Icons.groups_outlined,
              myValue: myPreferences.guests,
              otherValue: otherPreferences.guests,
            ),

            // 4. Sigara
            _buildCriterion(
              key: 'smoking',
              title: 'Sigara Tercihi',
              icon: Icons.smoke_free,
              myValue: myPreferences.smoking,
              otherValue: otherPreferences.smoking,
            ),

            // 5. Ortak alışveriş
            _buildCriterion(
              key: 'sharedShopping',
              title: 'Ortak Alışveriş',
              icon: Icons.shopping_cart_outlined,
              myValue: myPreferences.sharedShopping,
              otherValue: otherPreferences.sharedShopping,
            ),

            // Sigara tercihi farklıysa özel uyarı
            if (myPreferences.smoking != otherPreferences.smoking)
              const Card(
                child: ListTile(
                  leading: Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.orange,
                  ),

                  title: Text('Sigara tercihiniz farklı'),

                  subtitle: Text(
                    'Birlikte yaşamadan önce ev içerisinde '
                    'sigara kullanımı konusunda anlaşmanız '
                    'önerilir.',
                  ),
                ),
              ),

            const SizedBox(height: 12),

            const Text(
              'Uyum puanı, yaşam tercihlerinize göre '
              'hesaplanan bir öneridir. Birlikte yaşam '
              'uyumunu garanti etmez.',

              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

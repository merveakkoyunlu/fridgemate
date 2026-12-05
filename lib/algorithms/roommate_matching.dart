
import '../models/lifestyle_preferences.dart';

// Eşleştirme sonucunu tutan sınıf
class RoommateMatchResult {
  final double score;

  // Her kriterin ayrı uyum puanı
  final Map<String, double> criteriaScores;

  RoommateMatchResult({
    required this.score,
    required Map<String, double> criteriaScores,
  }) : criteriaScores = Map.unmodifiable(criteriaScores);

  // Genel uyum seviyesi
  String get compatibilityLevel {
    if (score >= 80) {
      return 'Yüksek Uyum';
    } else if (score >= 60) {
      return 'Orta Uyum';
    }

    return 'Düşük Uyum';
  }
}

// Ev arkadaşı eşleştirme algoritması
class RoommateMatching {

  // Kriterlerin ağırlıkları
  static const Map<String, double> weights = {
    'cleanliness': 25,
    'sleepNoise': 20,
    'guests': 15,
    'smoking': 25,
    'sharedShopping': 15,
  };

  // İki kullanıcının uyum puanını hesaplar.
  static RoommateMatchResult calculate(
      LifestylePreferences first,
      LifestylePreferences second,
      ) {
    // Eksik anketlerle hesaplama yapılmaz.
    if (!first.isComplete || !second.isComplete) {
      throw ArgumentError(
        'Her iki kullanıcının tercihleri tamamlanmalıdır.',
      );
    }

    // 1. Temizlik uyumu
    final cleanlinessScore = _orderedScore(
      first.cleanliness!,
      second.cleanliness!,
    );

    // 2. Uyku ve gürültü uyumu
    final sleepNoiseScore = _sleepNoiseScore(
      first.sleepNoise!,
      second.sleepNoise!,
    );

    // 3. Misafir alışkanlığı uyumu
    final guestScore = _orderedScore(
      first.guests!,
      second.guests!,
    );

    // 4. Sigara tercihi uyumu
    final double smokingScore =
    first.smoking == second.smoking ? 100 : 0;

    // 5. Ortak alışveriş uyumu
    final shoppingScore = _shoppingScore(
      first.sharedShopping!,
      second.sharedShopping!,
    );

    // Kriter bazındaki sonuçlar
    final criteriaScores = <String, double>{
      'cleanliness': cleanlinessScore,
      'sleepNoise': sleepNoiseScore,
      'guests': guestScore,
      'smoking': smokingScore,
      'sharedShopping': shoppingScore,
    };

    // Ağırlıklı toplam puanı hesapla.
    double totalScore = 0;

    for (final entry in criteriaScores.entries) {
      totalScore +=
          entry.value * weights[entry.key]! / 100;
    }

    return RoommateMatchResult(
      score: totalScore,
      criteriaScores: criteriaScores,
    );
  }

  // Sıralı enum değerlerini karşılaştırır.
  // Temizlik ve misafir kriterlerinde kullanılır.
  static double _orderedScore(
      Enum first,
      Enum second,
      ) {
    final difference =
    (first.index - second.index).abs();

    if (difference == 0) {
      return 100;
    }

    if (difference == 1) {
      return 50;
    }

    return 0;
  }

  // Uyku ve gürültü uyumunu hesaplar.
  static double _sleepNoiseScore(
      SleepNoisePreference first,
      SleepNoisePreference second,
      ) {
    if (first == second) {
      return 100;
    }

    if (first == SleepNoisePreference.flexible ||
        second == SleepNoisePreference.flexible) {
      return 75;
    }

    return 0;
  }

  // Ortak alışveriş uyumunu hesaplar.
  static double _shoppingScore(
      SharedShoppingPreference first,
      SharedShoppingPreference second,
      ) {
    if (first == second) {
      return 100;
    }

    if (first == SharedShoppingPreference.flexible ||
        second == SharedShoppingPreference.flexible) {
      return 75;
    }

    return 0;
  }
}

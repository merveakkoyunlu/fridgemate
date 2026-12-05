
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/roommate_matching.dart';
import 'package:fridgemate/models/lifestyle_preferences.dart';

void main() {
  // Testlerde kullanacağımız örnek kullanıcı
  const firstUser = LifestylePreferences(
    cleanliness: CleanlinessPreference.strict,
    sleepNoise: SleepNoisePreference.earlyQuiet,
    guests: GuestPreference.rarely,
    smoking: SmokingPreference.noSmoking,
    sharedShopping: SharedShoppingPreference.shared,
  );

  group('Roommate Matching Algorithm Tests', () {

    // TEST 1: Aynı tercihler
    test('Ayni tercihler yuzde 100 uyum vermeli', () {
      final result = RoommateMatching.calculate(
        firstUser,
        firstUser,
      );

      expect(result.score, 100.0);
      expect(result.compatibilityLevel, 'Yüksek Uyum');
    });

    // TEST 2: Tamamen zıt tercihler
    test('Zit tercihler yuzde 0 uyum vermeli', () {
      const secondUser = LifestylePreferences(
        cleanliness: CleanlinessPreference.relaxed,
        sleepNoise: SleepNoisePreference.lateActive,
        guests: GuestPreference.often,
        smoking: SmokingPreference.smokingAllowed,
        sharedShopping: SharedShoppingPreference.individual,
      );

      final result = RoommateMatching.calculate(
        firstUser,
        secondUser,
      );

      expect(result.score, 0.0);
      expect(result.compatibilityLevel, 'Düşük Uyum');
    });

    // TEST 3: Temizlik tercihi farklı
    test('Temizlik farki dogru hesaplanmali', () {
      const secondUser = LifestylePreferences(
        cleanliness: CleanlinessPreference.balanced,
        sleepNoise: SleepNoisePreference.earlyQuiet,
        guests: GuestPreference.rarely,
        smoking: SmokingPreference.noSmoking,
        sharedShopping: SharedShoppingPreference.shared,
      );

      final result = RoommateMatching.calculate(
        firstUser,
        secondUser,
      );

      expect(result.criteriaScores['cleanliness'], 50.0);
      expect(result.score, 87.5);
    });

    // TEST 4: Esnek uyku tercihi
    test('Esnek uyku tercihi yuzde 75 kriter uyumu vermeli', () {
      const secondUser = LifestylePreferences(
        cleanliness: CleanlinessPreference.strict,
        sleepNoise: SleepNoisePreference.flexible,
        guests: GuestPreference.rarely,
        smoking: SmokingPreference.noSmoking,
        sharedShopping: SharedShoppingPreference.shared,
      );

      final result = RoommateMatching.calculate(
        firstUser,
        secondUser,
      );

      expect(result.criteriaScores['sleepNoise'], 75.0);
      expect(result.score, 95.0);
    });

    // TEST 5: Sigara tercihi farklı
    test('Sigara tercihi farki toplam puani dusurmeli', () {
      const secondUser = LifestylePreferences(
        cleanliness: CleanlinessPreference.strict,
        sleepNoise: SleepNoisePreference.earlyQuiet,
        guests: GuestPreference.rarely,
        smoking: SmokingPreference.smokingAllowed,
        sharedShopping: SharedShoppingPreference.shared,
      );

      final result = RoommateMatching.calculate(
        firstUser,
        secondUser,
      );

      expect(result.criteriaScores['smoking'], 0.0);
      expect(result.score, 75.0);
    });

    // TEST 6: Birden fazla farklı tercih
    test('Agirlikli toplam dogru hesaplanmali', () {
      const secondUser = LifestylePreferences(
        cleanliness: CleanlinessPreference.balanced,
        sleepNoise: SleepNoisePreference.flexible,
        guests: GuestPreference.rarely,
        smoking: SmokingPreference.noSmoking,
        sharedShopping: SharedShoppingPreference.flexible,
      );

      final result = RoommateMatching.calculate(
        firstUser,
        secondUser,
      );

      expect(result.score, closeTo(78.75, 0.001));
      expect(result.compatibilityLevel, 'Orta Uyum');
    });

    // TEST 7: Simetrik karşılaştırma
    test('Kullanicilarin sirasi sonucu degistirmemeli', () {
      const secondUser = LifestylePreferences(
        cleanliness: CleanlinessPreference.balanced,
        sleepNoise: SleepNoisePreference.flexible,
        guests: GuestPreference.sometimes,
        smoking: SmokingPreference.noSmoking,
        sharedShopping: SharedShoppingPreference.flexible,
      );

      final result1 = RoommateMatching.calculate(
        firstUser,
        secondUser,
      );

      final result2 = RoommateMatching.calculate(
        secondUser,
        firstUser,
      );

      expect(result1.score, result2.score);
      expect(
        result1.criteriaScores,
        result2.criteriaScores,
      );
    });

    // TEST 8: Eksik anket
    test('Eksik tercihler hata firlatmali', () {
      const incompleteUser = LifestylePreferences();

      expect(
            () => RoommateMatching.calculate(
          firstUser,
          incompleteUser,
        ),
        throwsArgumentError,
      );
    });
  });
}

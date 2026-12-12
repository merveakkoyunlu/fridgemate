
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/roommate_search_preferences.dart';

void main() {
  RoommateSearchPreferences createPreferences({
    int cityCode = 42,
    String? district = 'Selçuklu',
    int minBudget = 4000,
    int maxBudget = 8000,
    HousingStatus housingStatus = HousingStatus.lookingForHome,
  }) {
    return RoommateSearchPreferences(
      cityCode: cityCode,
      district: district,
      minBudget: minBudget,
      maxBudget: maxBudget,
      housingStatus: housingStatus,
    );
  }

  // =========================================
  // 1. GEÇERLİ VERİ TESTLERİ
  // =========================================

  group('Valid Search Preferences Tests', () {
    // TEST 1
    test('Gecerli tercihler olusturulabilmeli', () {
      final preferences = createPreferences();

      expect(preferences.cityCode, 42);
      expect(preferences.district, 'Selçuklu');
      expect(preferences.minBudget, 4000);
      expect(preferences.maxBudget, 8000);

      expect(
        preferences.housingStatus,
        HousingStatus.lookingForHome,
      );
    });

    // TEST 2
    test('Ilce belirtilmeden profil olusturulabilmeli', () {
      final preferences = createPreferences(
        district: null,
      );

      expect(preferences.district, isNull);
    });

    // TEST 3
    test('Minimum butce sifir olabilir', () {
      final preferences = createPreferences(
        minBudget: 0,
      );

      expect(preferences.minBudget, 0);
    });

    // TEST 4
    test('Minimum ve maksimum butce esit olabilir', () {
      final preferences = createPreferences(
        minBudget: 5000,
        maxBudget: 5000,
      );

      expect(
        preferences.minBudget,
        preferences.maxBudget,
      );
    });

    // TEST 5
    test('En kucuk sehir kodu kabul edilmeli', () {
      final preferences = createPreferences(
        cityCode: 1,
        district: null,
      );

      expect(preferences.cityCode, 1);
    });

    // TEST 6
    test('En buyuk sehir kodu kabul edilmeli', () {
      final preferences = createPreferences(
        cityCode: 81,
        district: null,
      );

      expect(preferences.cityCode, 81);
    });
  });

  // =========================================
  // 2. GEÇERSİZ VERİ TESTLERİ
  // =========================================

  group('Invalid Search Preferences Tests', () {
    // TEST 7
    test('Sifir sehir kodu reddedilmeli', () {
      expect(
            () => createPreferences(cityCode: 0),
        throwsArgumentError,
      );
    });

    // TEST 8
    test('81 ustundeki sehir kodu reddedilmeli', () {
      expect(
            () => createPreferences(cityCode: 82),
        throwsArgumentError,
      );
    });

    // TEST 9
    test('Negatif minimum butce reddedilmeli', () {
      expect(
            () => createPreferences(minBudget: -1000),
        throwsArgumentError,
      );
    });

    // TEST 10
    test('Sifir maksimum butce reddedilmeli', () {
      expect(
            () => createPreferences(
          minBudget: 0,
          maxBudget: 0,
        ),
        throwsArgumentError,
      );
    });

    // TEST 11
    test('Negatif maksimum butce reddedilmeli', () {
      expect(
            () => createPreferences(maxBudget: -5000),
        throwsArgumentError,
      );
    });

    // TEST 12
    test('Minimum butce maksimumdan buyuk olamaz', () {
      expect(
            () => createPreferences(
          minBudget: 10000,
          maxBudget: 5000,
        ),
        throwsArgumentError,
      );
    });

    // TEST 13
    test('Bos ilce adi reddedilmeli', () {
      expect(
            () => createPreferences(district: ''),
        throwsArgumentError,
      );
    });

    // TEST 14
    test('Sadece bosluk iceren ilce reddedilmeli', () {
      expect(
            () => createPreferences(district: '   '),
        throwsArgumentError,
      );
    });
  });

  // =========================================
  // 3. FIRESTORE VERİ DÖNÜŞÜMÜ TESTLERİ
  // =========================================

  group('Serialization Tests', () {
    // TEST 15
    test('toMap dogru veri olusturmali', () {
      final preferences = createPreferences();

      expect(preferences.toMap(), {
        'cityCode': 42,
        'district': 'Selçuklu',
        'minBudget': 4000,
        'maxBudget': 8000,
        'housingStatus': 'lookingForHome',
      });
    });

    // TEST 16
    test('fromMap dogru nesne olusturmali', () {
      final preferences = RoommateSearchPreferences.fromMap({
        'cityCode': 35,
        'district': 'Bornova',
        'minBudget': 5000,
        'maxBudget': 10000,
        'housingStatus': 'hasHome',
      });

      expect(preferences.cityCode, 35);
      expect(preferences.district, 'Bornova');
      expect(preferences.minBudget, 5000);
      expect(preferences.maxBudget, 10000);

      expect(
        preferences.housingStatus,
        HousingStatus.hasHome,
      );
    });

    // TEST 17
    test('Null ilce veri donusumunde korunmali', () {
      final original = createPreferences(
        district: null,
      );

      final restored = RoommateSearchPreferences.fromMap(
        original.toMap(),
      );

      expect(restored.district, isNull);
    });

    // TEST 18
    test('Gidis donus veri donusumunde bilgi kaybolmamali', () {
      final original = createPreferences();

      final restored = RoommateSearchPreferences.fromMap(
        original.toMap(),
      );

      expect(
        restored.toMap(),
        original.toMap(),
      );
    });

    // TEST 19
    test('Gecersiz ev durumu reddedilmeli', () {
      final data = createPreferences().toMap();

      data['housingStatus'] = 'invalidStatus';

      expect(
            () => RoommateSearchPreferences.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 20
    test('Map icindeki gecersiz butce reddedilmeli', () {
      final data = createPreferences().toMap();

      data['minBudget'] = -500;

      expect(
            () => RoommateSearchPreferences.fromMap(data),
        throwsArgumentError,
      );
    });
  });
}

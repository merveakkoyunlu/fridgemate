
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/roommate_search_filter.dart';
import 'package:fridgemate/models/roommate_search_preferences.dart';

void main() {
  // Testlerde tekrar kullanacağımız örnek profil.
  final firstUser = RoommateSearchPreferences(
    cityCode: 42,
    district: 'Selçuklu',
    minBudget: 4000,
    maxBudget: 8000,
    housingStatus: HousingStatus.lookingForHome,
  );

  // Farklı test profilleri oluşturmak için yardımcı fonksiyon.
  RoommateSearchPreferences createUser({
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
  // 1. ŞEHİR FİLTRESİ TESTLERİ
  // =========================================

  group('City Filter Tests', () {
    // TEST 1
    test('Ayni sehir uyumlu olmali', () {
      final secondUser = createUser(cityCode: 42);

      expect(
        RoommateSearchFilter.isCityCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 2
    test('Farkli sehirler uyumsuz olmali', () {
      final secondUser = createUser(cityCode: 35);

      expect(
        RoommateSearchFilter.isCityCompatible(
          firstUser,
          secondUser,
        ),
        isFalse,
      );
    });
  });

  // =========================================
  // 2. İLÇE FİLTRESİ TESTLERİ
  // =========================================

  group('District Filter Tests', () {
    // TEST 3
    test('Ayni ilce uyumlu olmali', () {
      final secondUser = createUser(
        district: 'Selçuklu',
      );

      expect(
        RoommateSearchFilter.isDistrictCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 4
    test('Farkli ilceler uyumsuz olmali', () {
      final secondUser = createUser(
        district: 'Meram',
      );

      expect(
        RoommateSearchFilter.isDistrictCompatible(
          firstUser,
          secondUser,
        ),
        isFalse,
      );
    });

    // TEST 5
    test('Ikinci kullanici ilce belirtmediyse uyumlu olmali', () {
      final secondUser = createUser(
        district: null,
      );

      expect(
        RoommateSearchFilter.isDistrictCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 6
    test('Ilk kullanici ilce belirtmediyse uyumlu olmali', () {
      final userWithoutDistrict = createUser(
        district: null,
      );

      expect(
        RoommateSearchFilter.isDistrictCompatible(
          userWithoutDistrict,
          firstUser,
        ),
        isTrue,
      );
    });

    // TEST 7
    test('Iki kullanici da ilce belirtmediyse uyumlu olmali', () {
      final user1 = createUser(district: null);
      final user2 = createUser(district: null);

      expect(
        RoommateSearchFilter.isDistrictCompatible(
          user1,
          user2,
        ),
        isTrue,
      );
    });

    // TEST 8
    test('Ilce adindaki bosluklar sonucu etkilememeli', () {
      final secondUser = createUser(
        district: ' Selçuklu ',
      );

      expect(
        RoommateSearchFilter.isDistrictCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });
  });

  // =========================================
  // 3. BÜTÇE FİLTRESİ TESTLERİ
  // =========================================

  group('Budget Filter Tests', () {
    // TEST 9
    test('Kesisen butceler uyumlu olmali', () {
      final secondUser = createUser(
        minBudget: 6000,
        maxBudget: 10000,
      );

      expect(
        RoommateSearchFilter.isBudgetCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 10
    test('Kesisim olmayan yuksek butce uyumsuz olmali', () {
      final secondUser = createUser(
        minBudget: 9000,
        maxBudget: 12000,
      );

      expect(
        RoommateSearchFilter.isBudgetCompatible(
          firstUser,
          secondUser,
        ),
        isFalse,
      );
    });

    // TEST 11
    test('Kesisim olmayan dusuk butce uyumsuz olmali', () {
      final secondUser = createUser(
        minBudget: 1000,
        maxBudget: 3000,
      );

      expect(
        RoommateSearchFilter.isBudgetCompatible(
          firstUser,
          secondUser,
        ),
        isFalse,
      );
    });

    // TEST 12
    test('Butce sinirlari esit oldugunda uyumlu olmali', () {
      final secondUser = createUser(
        minBudget: 8000,
        maxBudget: 10000,
      );

      expect(
        RoommateSearchFilter.isBudgetCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 13
    test('Bir butce digerini kapsiyorsa uyumlu olmali', () {
      final secondUser = createUser(
        minBudget: 5000,
        maxBudget: 7000,
      );

      expect(
        RoommateSearchFilter.isBudgetCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 14
    test('Tamamen ayni butceler uyumlu olmali', () {
      expect(
        RoommateSearchFilter.isBudgetCompatible(
          firstUser,
          firstUser,
        ),
        isTrue,
      );
    });
  });

  // =========================================
  // 4. EV DURUMU FİLTRESİ TESTLERİ
  // =========================================

  group('Housing Filter Tests', () {
    // TEST 15
    test('Iki kullanicinin da evi varsa uyumsuz olmali', () {
      final user1 = createUser(
        housingStatus: HousingStatus.hasHome,
      );

      final user2 = createUser(
        housingStatus: HousingStatus.hasHome,
      );

      expect(
        RoommateSearchFilter.isHousingCompatible(
          user1,
          user2,
        ),
        isFalse,
      );
    });

    // TEST 16
    test('Evi olan ve ev arayan kullanici uyumlu olmali', () {
      final secondUser = createUser(
        housingStatus: HousingStatus.hasHome,
      );

      expect(
        RoommateSearchFilter.isHousingCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 17
    test('Ev durumunda kullanici sirasi sonucu etkilememeli', () {
      final secondUser = createUser(
        housingStatus: HousingStatus.hasHome,
      );

      expect(
        RoommateSearchFilter.isHousingCompatible(
          secondUser,
          firstUser,
        ),
        isTrue,
      );
    });

    // TEST 18
    test('Iki kullanici da ev ariyorsa uyumlu olmali', () {
      final secondUser = createUser();

      expect(
        RoommateSearchFilter.isHousingCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });
  });

  // =========================================
  // 5. BÜTÜN FİLTRELERİN BİRLİKTE TESTİ
  // =========================================

  group('Combined Filter Tests', () {
    // TEST 19
    test('Tum kosullar saglandiginda uyumlu olmali', () {
      final secondUser = createUser();

      expect(
        RoommateSearchFilter.isCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 20
    test('Sadece sehir farkliysa uyumsuz olmali', () {
      final secondUser = createUser(
        cityCode: 35,
      );

      expect(
        RoommateSearchFilter.isCompatible(
          firstUser,
          secondUser,
        ),
        isFalse,
      );
    });

    // TEST 21
    test('Sadece ilce farkliysa uyumsuz olmali', () {
      final secondUser = createUser(
        district: 'Meram',
      );

      expect(
        RoommateSearchFilter.isCompatible(
          firstUser,
          secondUser,
        ),
        isFalse,
      );
    });

    // TEST 22
    test('Sadece butce uyumsuzsa sonuc false olmali', () {
      final secondUser = createUser(
        minBudget: 9000,
        maxBudget: 12000,
      );

      expect(
        RoommateSearchFilter.isCompatible(
          firstUser,
          secondUser,
        ),
        isFalse,
      );
    });

    // TEST 23
    test('Sadece ev durumu uyumsuzsa sonuc false olmali', () {
      final user1 = createUser(
        housingStatus: HousingStatus.hasHome,
      );

      final user2 = createUser(
        housingStatus: HousingStatus.hasHome,
      );

      expect(
        RoommateSearchFilter.isCompatible(
          user1,
          user2,
        ),
        isFalse,
      );
    });

    // TEST 24
    test('Ilce belirtilmemis ve diger kosullar uyumlu olmali', () {
      final secondUser = createUser(
        district: null,
        minBudget: 6000,
        maxBudget: 10000,
        housingStatus: HousingStatus.hasHome,
      );

      expect(
        RoommateSearchFilter.isCompatible(
          firstUser,
          secondUser,
        ),
        isTrue,
      );
    });

    // TEST 25
    test('Genel filtrelemede kullanici sirasi sonucu etkilememeli', () {
      final secondUser = createUser(
        district: null,
        minBudget: 6000,
        maxBudget: 10000,
        housingStatus: HousingStatus.hasHome,
      );

      expect(
        RoommateSearchFilter.isCompatible(
          firstUser,
          secondUser,
        ),
        RoommateSearchFilter.isCompatible(
          secondUser,
          firstUser,
        ),
      );
    });
  });
}

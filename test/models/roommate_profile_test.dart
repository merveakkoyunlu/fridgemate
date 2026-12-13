
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/roommate_profile.dart';
import 'package:fridgemate/models/lifestyle_preferences.dart';
import 'package:fridgemate/models/roommate_search_preferences.dart';

void main() {
  // Örnek yaşam tercihleri.
  const preferences = LifestylePreferences(
    cleanliness: CleanlinessPreference.strict,
    sleepNoise: SleepNoisePreference.flexible,
    guests: GuestPreference.sometimes,
    smoking: SmokingPreference.noSmoking,
    sharedShopping: SharedShoppingPreference.shared,
  );

  // Örnek ev arama tercihleri.
  final searchPreferences = RoommateSearchPreferences(
    cityCode: 42,
    district: 'Selçuklu',
    minBudget: 4000,
    maxBudget: 8000,
    housingStatus: HousingStatus.lookingForHome,
  );

  // Örnek Firestore verisi.
  Map<String, dynamic> createProfileData() {
    return {
      'uid': 'user001',
      'displayName': 'Test Kullanıcı',
      'preferences': preferences.toMap(),
      'searchPreferences': searchPreferences.toMap(),
    };
  }

  // =========================================
  // 1. PROFIL OLUSTURMA TESTLERI
  // =========================================

  group('Roommate Profile Tests', () {
    // TEST 1
    test('Gecerli profil olusturulabilmeli', () {
      final profile = RoommateProfile(
        uid: 'user001',
        displayName: 'Test Kullanıcı',
        preferences: preferences,
        searchPreferences: searchPreferences,
      );

      expect(profile.uid, 'user001');
      expect(profile.displayName, 'Test Kullanıcı');
      expect(profile.preferences.isComplete, isTrue);
      expect(profile.hasSearchPreferences, isTrue);
    });

    // TEST 2
    test('Arama tercihi olmadan profil olusturulabilmeli', () {
      const profile = RoommateProfile(
        uid: 'user001',
        displayName: 'Test Kullanıcı',
        preferences: preferences,
      );

      expect(profile.searchPreferences, isNull);
      expect(profile.hasSearchPreferences, isFalse);
    });
  });

  // =========================================
  // 2. FIRESTORE VERI DONUSUM TESTLERI
  // =========================================

  group('Profile Deserialization Tests', () {
    // TEST 3
    test('fromMap kullanici bilgilerini dogru okumali', () {
      final profile = RoommateProfile.fromMap(
        createProfileData(),
      );

      expect(profile.uid, 'user001');
      expect(profile.displayName, 'Test Kullanıcı');
    });

    // TEST 4
    test('Yasam tercihleri dogru okunmali', () {
      final profile = RoommateProfile.fromMap(
        createProfileData(),
      );

      expect(
        profile.preferences.toMap(),
        preferences.toMap(),
      );

      expect(profile.preferences.isComplete, isTrue);
    });

    // TEST 5
    test('Arama tercihleri dogru okunmali', () {
      final profile = RoommateProfile.fromMap(
        createProfileData(),
      );

      expect(
        profile.searchPreferences!.toMap(),
        searchPreferences.toMap(),
      );

      expect(profile.hasSearchPreferences, isTrue);
    });

    // TEST 6
    test('Eski profiller arama tercihi olmadan okunabilmeli', () {
      final data = createProfileData();

      data.remove('searchPreferences');

      final profile = RoommateProfile.fromMap(data);

      expect(profile.searchPreferences, isNull);
      expect(profile.hasSearchPreferences, isFalse);
    });

    // TEST 7
    test('Null arama tercihleri dogru okunmali', () {
      final data = createProfileData();

      data['searchPreferences'] = null;

      final profile = RoommateProfile.fromMap(data);

      expect(profile.searchPreferences, isNull);
      expect(profile.hasSearchPreferences, isFalse);
    });
  });

  // =========================================
  // 3. GECERSIZ KULLANICI VERISI TESTLERI
  // =========================================

  group('Invalid Profile Data Tests', () {
    // TEST 8
    test('Bos kullanici ID reddedilmeli', () {
      final data = createProfileData();

      data['uid'] = '';

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 9
    test('Bosluk iceren kullanici ID reddedilmeli', () {
      final data = createProfileData();

      data['uid'] = '   ';

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 10
    test('Eksik kullanici ID reddedilmeli', () {
      final data = createProfileData();

      data.remove('uid');

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 11
    test('Yanlis tipte kullanici ID reddedilmeli', () {
      final data = createProfileData();

      data['uid'] = 123;

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 12
    test('Bos kullanici adi reddedilmeli', () {
      final data = createProfileData();

      data['displayName'] = '';

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 13
    test('Sadece bosluk iceren kullanici adi reddedilmeli', () {
      final data = createProfileData();

      data['displayName'] = '   ';

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 14
    test('Eksik kullanici adi reddedilmeli', () {
      final data = createProfileData();

      data.remove('displayName');

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 15
    test('Yanlis tipte kullanici adi reddedilmeli', () {
      final data = createProfileData();

      data['displayName'] = 123;

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 16
    test('Eksik yasam tercihleri reddedilmeli', () {
      final data = createProfileData();

      data.remove('preferences');

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 17
    test('Yanlis tipte yasam tercihleri reddedilmeli', () {
      final data = createProfileData();

      data['preferences'] = 'invalid';

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });
  });

  // =========================================
  // 4. GECERSIZ ARAMA TERCIHLERI TESTLERI
  // =========================================

  group('Invalid Search Preferences Tests', () {
    // TEST 18
    test('Gecersiz sehir kodu reddedilmeli', () {
      final data = createProfileData();

      data['searchPreferences'] = {
        ...searchPreferences.toMap(),
        'cityCode': 99,
      };

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 19
    test('Gecersiz butce araligi reddedilmeli', () {
      final data = createProfileData();

      data['searchPreferences'] = {
        ...searchPreferences.toMap(),
        'minBudget': 15000,
        'maxBudget': 5000,
      };

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });

    // TEST 20
    test('Gecersiz ev durumu reddedilmeli', () {
      final data = createProfileData();

      data['searchPreferences'] = {
        ...searchPreferences.toMap(),
        'housingStatus': 'invalidStatus',
      };

      expect(
            () => RoommateProfile.fromMap(data),
        throwsArgumentError,
      );
    });
  });
}

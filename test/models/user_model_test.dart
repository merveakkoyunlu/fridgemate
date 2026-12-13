import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fridgemate/models/lifestyle_preferences.dart';
import 'package:fridgemate/models/user_model.dart';

void main() {
  const completePreferences = LifestylePreferences(
    cleanliness: CleanlinessPreference.strict,
    sleepNoise: SleepNoisePreference.flexible,
    guests: GuestPreference.sometimes,
    smoking: SmokingPreference.noSmoking,
    sharedShopping: SharedShoppingPreference.shared,
  );

  Map<String, dynamic> baseUserData() {
    return {
      'uid': 'user001',
      'firstName': 'Test',
      'lastName': 'Kullanici',
      'email': 'test@example.com',
    };
  }

  UserModel createUser() {
    return UserModel(
      uid: 'user001',
      firstName: 'Test',
      lastName: 'Kullanici',
      email: 'test@example.com',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 3),
      houseId: 'house001',
      availableDays: [1, 3, 5],
      preferences: completePreferences,
    );
  }

  // ==================================================
  // 1. YASAM TERCIHLERI MODELI TESTLERI
  // ==================================================

  group('LifestylePreferences testleri', () {
    test('Bos tercihler tamamlanmis kabul edilmez', () {
      const preferences = LifestylePreferences();

      expect(preferences.isComplete, isFalse);
    });

    test('Tum tercihler girildiginde model tamamlanir', () {
      expect(completePreferences.isComplete, isTrue);
    });

    test('Eksik tercihler tamamlanmis kabul edilmez', () {
      const preferences = LifestylePreferences(
        cleanliness: CleanlinessPreference.strict,
        smoking: SmokingPreference.noSmoking,
      );

      expect(preferences.isComplete, isFalse);
    });

    test('fromMap gecerli tercihleri dogru donusturur', () {
      final preferences = LifestylePreferences.fromMap({
        'cleanliness': 'strict',
        'sleepNoise': 'flexible',
        'guests': 'sometimes',
        'smoking': 'noSmoking',
        'sharedShopping': 'shared',
      });

      expect(preferences.cleanliness, CleanlinessPreference.strict);

      expect(preferences.sleepNoise, SleepNoisePreference.flexible);

      expect(preferences.guests, GuestPreference.sometimes);

      expect(preferences.smoking, SmokingPreference.noSmoking);

      expect(preferences.sharedShopping, SharedShoppingPreference.shared);

      expect(preferences.isComplete, isTrue);
    });

    test('Gecersiz tercihler null olarak okunur', () {
      final preferences = LifestylePreferences.fromMap({
        'cleanliness': 'invalid',
        'sleepNoise': 123,
        'guests': null,
        'smoking': true,
        'sharedShopping': 'unknown',
      });

      expect(preferences.cleanliness, isNull);
      expect(preferences.sleepNoise, isNull);
      expect(preferences.guests, isNull);
      expect(preferences.smoking, isNull);
      expect(preferences.sharedShopping, isNull);
      expect(preferences.isComplete, isFalse);
    });

    test('toMap tercihleri String olarak donusturur', () {
      final map = completePreferences.toMap();

      expect(map, {
        'cleanliness': 'strict',
        'sleepNoise': 'flexible',
        'guests': 'sometimes',
        'smoking': 'noSmoking',
        'sharedShopping': 'shared',
      });
    });

    test('Bos tercihler null olarak donusturulur', () {
      final map = const LifestylePreferences().toMap();

      expect(map, {
        'cleanliness': null,
        'sleepNoise': null,
        'guests': null,
        'smoking': null,
        'sharedShopping': null,
      });
    });

    test('Tercihler iki yonlu veri donusumunu korur', () {
      final restored = LifestylePreferences.fromMap(
        completePreferences.toMap(),
      );

      expect(restored.toMap(), completePreferences.toMap());
    });
  });

  // ==================================================
  // 2. KULLANICI VERI MODELI TESTLERI
  // ==================================================

  group('UserModel testleri', () {
    test('Kullanici bilgileri dogru olusturulur', () {
      final user = createUser();

      expect(user.uid, 'user001');
      expect(user.firstName, 'Test');
      expect(user.lastName, 'Kullanici');
      expect(user.email, 'test@example.com');
      expect(user.houseId, 'house001');
      expect(user.availableDays, [1, 3, 5]);
    });

    test('Kullanicinin tam adi dogru hesaplanir', () {
      final user = createUser();

      expect(user.fullName, 'Test Kullanici');
    });

    test('Ev uyeligi dogru kontrol edilir', () {
      final user = createUser();

      expect(user.hasHouse, isTrue);
      expect(user.copyWith(houseId: null).hasHouse, isFalse);
      expect(user.copyWith(houseId: '').hasHouse, isFalse);
      expect(user.copyWith(houseId: '   ').hasHouse, isFalse);
    });

    test('Musaitlik bilgisi dogru kontrol edilir', () {
      final user = createUser();

      expect(user.hasAvailability, isTrue);

      expect(user.copyWith(availableDays: []).hasAvailability, isFalse);
    });

    test('Yasam tercihlerinin tamamlanmasi kontrol edilir', () {
      final user = createUser();

      expect(user.hasCompletePreferences, isTrue);

      final incompleteUser = user.copyWith(
        preferences: const LifestylePreferences(),
      );

      expect(incompleteUser.hasCompletePreferences, isFalse);
    });

    test('Eski Firestore kayitlari ile uyumludur', () {
      final user = UserModel.fromMap(baseUserData());

      expect(user.uid, 'user001');
      expect(user.firstName, 'Test');
      expect(user.lastName, 'Kullanici');
      expect(user.email, 'test@example.com');
      expect(user.createdAt, isNull);
      expect(user.updatedAt, isNull);
      expect(user.houseId, isNull);
      expect(user.availableDays, isEmpty);
      expect(user.hasCompletePreferences, isFalse);
    });

    test('Timestamp degerleri DateTime olarak okunur', () {
      final createdAt = DateTime.utc(2026, 12, 1);
      final updatedAt = DateTime.utc(2026, 12, 3);

      final user = UserModel.fromMap({
        ...baseUserData(),
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
      });

      expect(user.createdAt!.isAtSameMomentAs(createdAt), isTrue);

      expect(user.updatedAt!.isAtSameMomentAs(updatedAt), isTrue);
    });

    test('DateTime degerleri de okunabilir', () {
      final date = DateTime.utc(2026, 12, 1);

      final user = UserModel.fromMap({...baseUserData(), 'createdAt': date});

      expect(user.createdAt, date);
    });

    test('Gecersiz tarih degerleri null olur', () {
      final user = UserModel.fromMap({
        ...baseUserData(),
        'createdAt': 'invalid-date',
        'updatedAt': 123,
      });

      expect(user.createdAt, isNull);
      expect(user.updatedAt, isNull);
    });

    test('Musait gunler filtrelenir ve siralanir', () {
      final user = UserModel.fromMap({
        ...baseUserData(),
        'availableDays': [7, 3, 1, 3, 0, 8, -1, '5', null],
      });

      expect(user.availableDays, [1, 3, 7]);
    });

    test('Constructor musait gunleri dogrular', () {
      final user = UserModel(
        uid: 'user001',
        firstName: 'Test',
        lastName: 'Kullanici',
        email: 'test@example.com',
        availableDays: [5, 1, 5, 0, 8, 3],
      );

      expect(user.availableDays, [1, 3, 5]);
    });

    test('Musait gunler listesi degistirilemez', () {
      final user = createUser();

      expect(() => user.availableDays.add(7), throwsUnsupportedError);
    });

    test('Kaynak liste modelin verisini degistiremez', () {
      final days = <int>[1, 3, 5];

      final user = UserModel(
        uid: 'user001',
        firstName: 'Test',
        lastName: 'Kullanici',
        email: 'test@example.com',
        availableDays: days,
      );

      days.add(7);

      expect(user.availableDays, [1, 3, 5]);
    });

    test('Eksik zorunlu alan FormatException olusturur', () {
      final data = baseUserData();
      data.remove('uid');

      expect(() => UserModel.fromMap(data), throwsFormatException);
    });

    test('Bos zorunlu alan FormatException olusturur', () {
      expect(
        () => UserModel.fromMap({...baseUserData(), 'firstName': '   '}),
        throwsFormatException,
      );
    });

    test('Yanlis veri tipi FormatException olusturur', () {
      expect(
        () => UserModel.fromMap({...baseUserData(), 'email': 123}),
        throwsFormatException,
      );
    });

    test('Gecersiz istege bagli alanlar guvenli okunur', () {
      final user = UserModel.fromMap({
        ...baseUserData(),
        'houseId': 123,
        'availableDays': 'invalid',
        'preferences': false,
      });

      expect(user.houseId, isNull);
      expect(user.availableDays, isEmpty);
      expect(user.hasCompletePreferences, isFalse);
    });

    test('toMap tum kullanici alanlarini donusturur', () {
      final user = createUser();
      final map = user.toMap();

      expect(map['uid'], 'user001');
      expect(map['firstName'], 'Test');
      expect(map['lastName'], 'Kullanici');
      expect(map['email'], 'test@example.com');
      expect(map['houseId'], 'house001');
      expect(map['availableDays'], [1, 3, 5]);
      expect(map['createdAt'], isA<Timestamp>());
      expect(map['updatedAt'], isA<Timestamp>());

      expect(map['preferences'], completePreferences.toMap());
    });

    test('toMap tarih bilgisi yoksa null donusturur', () {
      final user = UserModel.fromMap(baseUserData());
      final map = user.toMap();

      expect(map['createdAt'], isNull);
      expect(map['updatedAt'], isNull);
      expect(map['houseId'], isNull);
    });

    test('toMap listesi orijinal modeli degistirmez', () {
      final user = createUser();
      final map = user.toMap();

      (map['availableDays'] as List<int>).add(7);

      expect(user.availableDays, [1, 3, 5]);
    });

    test('Iki yonlu veri donusumu bilgileri korur', () {
      final user = createUser();
      final restored = UserModel.fromMap(user.toMap());

      expect(restored.toMap(), user.toMap());
    });

    test('copyWith orijinal nesneyi degistirmez', () {
      final user = createUser();

      final updated = user.copyWith(
        firstName: 'Yeni',
        availableDays: [2, 4, 6],
      );

      expect(updated.firstName, 'Yeni');
      expect(updated.availableDays, [2, 4, 6]);

      expect(user.firstName, 'Test');
      expect(user.availableDays, [1, 3, 5]);
      expect(updated.uid, user.uid);
    });

    test('copyWith belirtilmeyen alanlari korur', () {
      final user = createUser();
      final updated = user.copyWith();

      expect(updated.toMap(), user.toMap());
    });

    test('copyWith ev uyeligini null yapabilir', () {
      final user = createUser();
      final updated = user.copyWith(houseId: null);

      expect(updated.houseId, isNull);
      expect(updated.hasHouse, isFalse);
      expect(user.houseId, 'house001');
    });

    test('copyWith tarihleri null yapabilir', () {
      final user = createUser();

      final updated = user.copyWith(createdAt: null, updatedAt: null);

      expect(updated.createdAt, isNull);
      expect(updated.updatedAt, isNull);
      expect(user.createdAt, isNotNull);
      expect(user.updatedAt, isNotNull);
    });
  });

  // ==================================================
  // 3. FIRESTORE BELGE VERISI DONUSUM TESTLERI
  // ==================================================

  group('Firestore belge verisi donusum testleri', () {
    test('Gecerli belge verisi kullanici modeline donusturulur', () {
      final user = UserModel.fromDocumentData(
        documentId: 'user001',
        data: baseUserData(),
      );

      expect(user.uid, 'user001');
      expect(user.fullName, 'Test Kullanici');
    });

    test('Bulunmayan belge FormatException olusturur', () {
      expect(
        () => UserModel.fromDocumentData(documentId: 'user001', data: null),
        throwsFormatException,
      );
    });

    test('Belge kimligi ve UID uyusmazligi engellenir', () {
      expect(
        () => UserModel.fromDocumentData(
          documentId: 'different-user',
          data: baseUserData(),
        ),
        throwsFormatException,
      );
    });

    // ==================================================
    // 4. KISISEL PROFIL BILGILERI TESTLERI
    // ==================================================

    group('Personal Profile Tests', () {
      // TEST 1: Kişisel bilgilerin oluşturulması
      test('Kisisel profil bilgileri olusturulabilmeli', () {
        final user = createUser().copyWith(
          age: 22,
          occupation: 'Öğrenci',
          bio: 'Bilgisayar mühendisliği öğrencisiyim.',
        );

        expect(user.age, 22);
        expect(user.occupation, 'Öğrenci');
        expect(user.bio, 'Bilgisayar mühendisliği öğrencisiyim.');
      });

      // TEST 2: Eski kullanıcı kayıtları
      test('Eski profiller yeni alanlar olmadan okunabilmeli', () {
        final user = UserModel.fromMap(baseUserData());

        expect(user.age, isNull);
        expect(user.occupation, isNull);
        expect(user.bio, isNull);
      });

      // TEST 3: Firestore verisini okuma
      test('fromMap kisisel bilgileri dogru okumali', () {
        final user = UserModel.fromMap({
          ...baseUserData(),
          'age': 22,
          'occupation': 'Öğrenci',
          'bio': 'Yazılımla ilgileniyorum.',
        });

        expect(user.age, 22);
        expect(user.occupation, 'Öğrenci');
        expect(user.bio, 'Yazılımla ilgileniyorum.');
      });

      // TEST 4: Firestore veri formatına dönüştürme
      test('toMap kisisel bilgileri dogru donusturmeli', () {
        final user = createUser().copyWith(
          age: 22,
          occupation: 'Öğrenci',
          bio: 'Teknolojiyle ilgileniyorum.',
        );

        final map = user.toMap();

        expect(map['age'], 22);
        expect(map['occupation'], 'Öğrenci');
        expect(map['bio'], 'Teknolojiyle ilgileniyorum.');
      });

      // TEST 5: Geçersiz yaş
      test('Negatif yas null olarak okunmali', () {
        final user = UserModel.fromMap({...baseUserData(), 'age': -5});

        expect(user.age, isNull);
      });

      // TEST 6: Minimum yaş sınırı
      test('Sifir yas reddedilmeli', () {
        final user = UserModel.fromMap({...baseUserData(), 'age': 0});

        expect(user.age, isNull);
      });

      // TEST 7: Maksimum yaş sınırı
      test('120 ustundeki yas reddedilmeli', () {
        final user = UserModel.fromMap({...baseUserData(), 'age': 121});

        expect(user.age, isNull);
      });

      // TEST 8: Geçerli sınır değerleri
      test('Gecerli yas sinirlari kabul edilmeli', () {
        final first = UserModel.fromMap({...baseUserData(), 'age': 1});

        final second = UserModel.fromMap({...baseUserData(), 'age': 120});

        expect(first.age, 1);
        expect(second.age, 120);
      });

      // TEST 9: Yanlış veri tipleri
      test('Yanlis veri tipleri guvenli okunmali', () {
        final user = UserModel.fromMap({
          ...baseUserData(),
          'age': '22',
          'occupation': 123,
          'bio': true,
        });

        expect(user.age, isNull);
        expect(user.occupation, isNull);
        expect(user.bio, isNull);
      });

      // TEST 10: Boş metin bilgileri
      test('Bos kisisel bilgiler null olarak okunmali', () {
        final user = UserModel.fromMap({
          ...baseUserData(),
          'occupation': '   ',
          'bio': '',
        });

        expect(user.occupation, isNull);
        expect(user.bio, isNull);
      });

      // TEST 11: Kişisel bilgileri güncelleme
      test('copyWith kisisel bilgileri guncelleyebilmeli', () {
        final user = createUser().copyWith(
          age: 22,
          occupation: 'Öğrenci',
          bio: 'Eski açıklama',
        );

        final updated = user.copyWith(
          age: 23,
          occupation: 'Mühendis',
          bio: 'Yeni açıklama',
        );

        expect(updated.age, 23);
        expect(updated.occupation, 'Mühendis');
        expect(updated.bio, 'Yeni açıklama');
      });

      // TEST 12: Orijinal nesnenin korunması
      test('Profil guncellemesi orijinal nesneyi degistirmemeli', () {
        final user = createUser().copyWith(age: 22, occupation: 'Öğrenci');

        final updated = user.copyWith(age: 23, occupation: 'Mühendis');

        expect(user.age, 22);
        expect(user.occupation, 'Öğrenci');

        expect(updated.age, 23);
        expect(updated.occupation, 'Mühendis');
      });

      // TEST 13: Kişisel bilgileri silme
      test('copyWith kisisel bilgileri null yapabilmeli', () {
        final user = createUser().copyWith(
          age: 22,
          occupation: 'Öğrenci',
          bio: 'Örnek açıklama',
        );

        final updated = user.copyWith(age: null, occupation: null, bio: null);

        expect(updated.age, isNull);
        expect(updated.occupation, isNull);
        expect(updated.bio, isNull);
      });

      // TEST 14: Belirtilmeyen kişisel bilgilerin korunması
      test('copyWith belirtilmeyen kisisel bilgileri korumali', () {
        final user = createUser().copyWith(
          age: 22,
          occupation: 'Öğrenci',
          bio: 'Örnek açıklama',
        );

        final updated = user.copyWith(firstName: 'Yeni');

        expect(updated.firstName, 'Yeni');
        expect(updated.age, 22);
        expect(updated.occupation, 'Öğrenci');
        expect(updated.bio, 'Örnek açıklama');
      });

      // TEST 15: Ev üyeliğinin korunması
      test('Profil guncellemesi ev uyeligini etkilememeli', () {
        final user = createUser();

        final updated = user.copyWith(
          firstName: 'Yeni',
          age: 22,
          occupation: 'Öğrenci',
        );

        expect(updated.houseId, user.houseId);
        expect(updated.hasHouse, isTrue);
        expect(updated.uid, user.uid);
        expect(updated.email, user.email);
      });

      // TEST 16: Yaşam tercihleri ve müsaitlik günleri
      test('Profil guncellemesi tercihleri ve musaitligi korumali', () {
        final user = createUser();

        final updated = user.copyWith(age: 22, bio: 'Yeni açıklama');

        expect(updated.preferences.toMap(), user.preferences.toMap());

        expect(updated.availableDays, user.availableDays);
        expect(updated.hasCompletePreferences, isTrue);
      });

      // TEST 17: İki yönlü veri dönüşümü
      test('Kisisel bilgiler veri donusumunde kaybolmamali', () {
        final original = createUser().copyWith(
          age: 22,
          occupation: 'Öğrenci',
          bio: 'Bilgisayar mühendisliği öğrencisiyim.',
        );

        final restored = UserModel.fromMap(original.toMap());

        expect(restored.toMap(), original.toMap());
      });

      // TEST 18: Boş alanların Firestore verisine eklenmemesi
      test('Null kisisel bilgiler Map icine eklenmemeli', () {
        final user = createUser();

        final map = user.toMap();

        expect(map.containsKey('age'), isFalse);
        expect(map.containsKey('occupation'), isFalse);
        expect(map.containsKey('bio'), isFalse);
      });
    });
  });
}

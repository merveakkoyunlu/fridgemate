import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/house_model.dart';

void main() {
  final createdAt = DateTime.utc(2026, 12, 6, 10);
  final updatedAt = DateTime.utc(2026, 12, 7, 12);

  // Testlerde kullanilacak ornek ev nesnesi.
  HouseModel createHouse() {
    return HouseModel(
      id: 'house001',
      name: 'Bizim Ev',
      ownerId: 'user001',
      inviteCode: 'ABC123',
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  // Testlerde kullanilacak ornek Firestore verisi.
  Map<String, dynamic> createHouseMap() {
    return {
      'name': 'Bizim Ev',
      'ownerId': 'user001',
      'inviteCode': 'ABC123',
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  group('HouseModel nesne olusturma testleri', () {
    // TEST 1
    test('Gecerli ev nesnesi olusturulur', () {
      final house = createHouse();

      expect(house.id, 'house001');
      expect(house.name, 'Bizim Ev');
      expect(house.ownerId, 'user001');
      expect(house.inviteCode, 'ABC123');
      expect(house.createdAt, createdAt);
      expect(house.updatedAt, updatedAt);
    });

    // TEST 2
    test('Bos ev kimligi reddedilir', () {
      expect(
        () => HouseModel(
          id: '',
          name: 'Bizim Ev',
          ownerId: 'user001',
          inviteCode: 'ABC123',
        ),
        throwsFormatException,
      );
    });

    // TEST 3
    test('Bos ev adi reddedilir', () {
      expect(
        () => HouseModel(
          id: 'house001',
          name: '   ',
          ownerId: 'user001',
          inviteCode: 'ABC123',
        ),
        throwsFormatException,
      );
    });

    // TEST 4
    test('Bos yonetici kimligi reddedilir', () {
      expect(
        () => HouseModel(
          id: 'house001',
          name: 'Bizim Ev',
          ownerId: '',
          inviteCode: 'ABC123',
        ),
        throwsFormatException,
      );
    });

    // TEST 5
    test('Bos davet kodu reddedilir', () {
      expect(
        () => HouseModel(
          id: 'house001',
          name: 'Bizim Ev',
          ownerId: 'user001',
          inviteCode: '   ',
        ),
        throwsFormatException,
      );
    });

    // TEST 6
    test('Metin alanlarindaki gereksiz bosluklar temizlenir', () {
      final house = HouseModel(
        id: ' house001 ',
        name: ' Bizim Ev ',
        ownerId: ' user001 ',
        inviteCode: ' ABC123 ',
      );

      expect(house.id, 'house001');
      expect(house.name, 'Bizim Ev');
      expect(house.ownerId, 'user001');
      expect(house.inviteCode, 'ABC123');
    });
  });

  group('HouseModel sahiplik testleri', () {
    // TEST 7
    test('Ev yoneticisi dogru belirlenir', () {
      final house = createHouse();

      expect(house.isOwner('user001'), isTrue);
    });

    // TEST 8
    test('Diger kullanicilar yonetici kabul edilmez', () {
      final house = createHouse();

      expect(house.isOwner('user002'), isFalse);
      expect(house.isOwner('user003'), isFalse);
      expect(house.isOwner(''), isFalse);
    });
  });

  group('HouseModel Firestore donusum testleri', () {
    // TEST 9
    test('Firestore verisi ev modeline donusturulur', () {
      final house = HouseModel.fromMap(createHouseMap(), id: 'house001');

      expect(house.id, 'house001');
      expect(house.name, 'Bizim Ev');
      expect(house.ownerId, 'user001');
      expect(house.inviteCode, 'ABC123');

      // Saat diliminden bagimsiz tarih karsilastirmasi.
      expect(house.createdAt?.isAtSameMomentAs(createdAt), isTrue);

      expect(house.updatedAt?.isAtSameMomentAs(updatedAt), isTrue);
    });

    // TEST 10
    test('Ev modeli Firestore formatina donusturulur', () {
      final house = createHouse();
      final map = house.toMap();

      expect(map['name'], 'Bizim Ev');
      expect(map['ownerId'], 'user001');
      expect(map['inviteCode'], 'ABC123');
      expect(map['createdAt'], Timestamp.fromDate(createdAt));
      expect(map['updatedAt'], Timestamp.fromDate(updatedAt));

      // Ev kimligi belge kimliginden alinacagi icin
      // Firestore verisinde tekrar tutulmaz.
      expect(map.containsKey('id'), isFalse);

      expect(map.length, 5);
    });

    // TEST 11
    test('Tarih bilgileri ve veri donusumleri korunur', () {
      final original = createHouse();

      final restored = HouseModel.fromMap(original.toMap(), id: original.id);

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.ownerId, original.ownerId);
      expect(restored.inviteCode, original.inviteCode);

      // Saat diliminden bagimsiz tarih karsilastirmasi.
      expect(restored.createdAt?.isAtSameMomentAs(original.createdAt!), isTrue);

      expect(restored.updatedAt?.isAtSameMomentAs(original.updatedAt!), isTrue);

      // DateTime tipindeki veriler de desteklenir.
      final map = createHouseMap();

      map['createdAt'] = createdAt;
      map['updatedAt'] = updatedAt;

      final house = HouseModel.fromMap(map, id: 'house001');

      expect(house.createdAt, createdAt);
      expect(house.updatedAt, updatedAt);
    });

    // TEST 12
    test('Belge verisi donusturulur ve eksik belge reddedilir', () {
      final house = HouseModel.fromDocumentData(
        documentId: 'house001',
        data: createHouseMap(),
      );

      expect(house.id, 'house001');
      expect(house.name, 'Bizim Ev');

      expect(
        () => HouseModel.fromDocumentData(documentId: 'house001', data: null),
        throwsFormatException,
      );
    });

    // TEST 13
    test('Eksik veya gecersiz zorunlu alanlar reddedilir', () {
      for (final field in ['name', 'ownerId', 'inviteCode']) {
        final missingMap = createHouseMap();

        missingMap.remove(field);

        expect(
          () => HouseModel.fromMap(missingMap, id: 'house001'),
          throwsFormatException,
          reason: '$field alani eksik.',
        );

        final invalidMap = createHouseMap();

        invalidMap[field] = 123;

        expect(
          () => HouseModel.fromMap(invalidMap, id: 'house001'),
          throwsFormatException,
          reason: '$field alani gecersiz.',
        );
      }
    });

    // TEST 14
    test('Gecersiz tarih bilgileri reddedilir', () {
      final invalidCreatedAtMap = createHouseMap();

      invalidCreatedAtMap['createdAt'] = 'invalid-date';

      expect(
        () => HouseModel.fromMap(invalidCreatedAtMap, id: 'house001'),
        throwsFormatException,
      );

      final invalidUpdatedAtMap = createHouseMap();

      invalidUpdatedAtMap['updatedAt'] = 12345;

      expect(
        () => HouseModel.fromMap(invalidUpdatedAtMap, id: 'house001'),
        throwsFormatException,
      );
    });
  });

  group('HouseModel copyWith testleri', () {
    // TEST 15
    test('copyWith ile ev bilgileri guncellenir', () {
      final house = createHouse();

      final newUpdatedAt = DateTime.utc(2026, 12, 8, 15);

      final updatedHouse = house.copyWith(
        name: 'Yeni Evimiz',
        inviteCode: 'XYZ789',
        updatedAt: newUpdatedAt,
      );

      expect(updatedHouse.name, 'Yeni Evimiz');
      expect(updatedHouse.inviteCode, 'XYZ789');
      expect(updatedHouse.updatedAt, newUpdatedAt);
      expect(updatedHouse.createdAt, house.createdAt);

      expect(() => house.copyWith(name: ''), throwsFormatException);

      expect(() => house.copyWith(inviteCode: '   '), throwsFormatException);
    });

    // TEST 16
    test('copyWith orijinal nesneyi degistirmez', () {
      final original = createHouse();

      final updated = original.copyWith(name: 'Yeni Ev', inviteCode: 'NEW123');

      expect(original.name, 'Bizim Ev');
      expect(original.inviteCode, 'ABC123');

      expect(updated.name, 'Yeni Ev');
      expect(updated.inviteCode, 'NEW123');

      expect(identical(original, updated), isFalse);
    });

    // TEST 17
    test('Ev kimligi ve yonetici bilgisi korunur', () {
      final house = createHouse();

      final updated = house.copyWith(
        name: 'Guncellenen Ev',
        inviteCode: 'NEW456',
      );

      expect(updated.id, house.id);
      expect(updated.ownerId, house.ownerId);

      expect(updated.isOwner('user001'), isTrue);
      expect(updated.isOwner('user002'), isFalse);
    });

    // TEST 18
    test('Istege bagli tarih alanlari dogru yonetilir', () {
      final house = HouseModel(
        id: 'house002',
        name: 'Yeni Ev',
        ownerId: 'user002',
        inviteCode: 'DEF456',
      );

      expect(house.createdAt, isNull);
      expect(house.updatedAt, isNull);

      expect(house.toMap()['createdAt'], isNull);
      expect(house.toMap()['updatedAt'], isNull);

      final datedHouse = house.copyWith(
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

      expect(datedHouse.createdAt, createdAt);
      expect(datedHouse.updatedAt, updatedAt);

      final preserved = datedHouse.copyWith(name: 'Yeni Ev Adi');

      expect(preserved.createdAt, createdAt);
      expect(preserved.updatedAt, updatedAt);

      final cleared = datedHouse.copyWith(createdAt: null, updatedAt: null);

      expect(cleared.createdAt, isNull);
      expect(cleared.updatedAt, isNull);

      final map = createHouseMap();

      map.remove('createdAt');
      map.remove('updatedAt');

      final restored = HouseModel.fromMap(map, id: 'house001');

      expect(restored.createdAt, isNull);
      expect(restored.updatedAt, isNull);
    });
  });
}

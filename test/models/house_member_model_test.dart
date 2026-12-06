import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/house_member_model.dart';

void main() {
  final joinedAt = DateTime.utc(2026, 12, 6, 10);
  final lastAssignedAt = DateTime.utc(2026, 12, 7, 14);

  // Testlerde kullanilacak ornek ev uyesi.
  HouseMemberModel createMember() {
    return HouseMemberModel(
      userId: 'user001',
      houseId: 'house001',
      displayName: 'Test Kullanici',
      role: HouseMemberRole.owner,
      availableDays: [1, 3, 5],
      joinedAt: joinedAt,
      lastAssignedAt: lastAssignedAt,
    );
  }

  // Testlerde kullanilacak ornek Firestore verisi.
  Map<String, dynamic> createMemberMap() {
    return {
      'displayName': 'Test Kullanici',
      'role': 'owner',
      'availableDays': [1, 3, 5],
      'joinedAt': Timestamp.fromDate(joinedAt),
      'lastAssignedAt': Timestamp.fromDate(lastAssignedAt),
    };
  }

  group('HouseMemberModel nesne olusturma testleri', () {
    // TEST 1
    test('Gecerli ev uyesi nesnesi olusturulur', () {
      final member = createMember();

      expect(member.userId, 'user001');
      expect(member.houseId, 'house001');
      expect(member.displayName, 'Test Kullanici');
      expect(member.role, HouseMemberRole.owner);
      expect(member.availableDays, [1, 3, 5]);
      expect(member.joinedAt, joinedAt);
      expect(member.lastAssignedAt, lastAssignedAt);
    });

    // TEST 2
    test('Bos kullanici kimligi reddedilir', () {
      expect(
        () => HouseMemberModel(
          userId: '',
          houseId: 'house001',
          displayName: 'Test Kullanici',
        ),
        throwsFormatException,
      );
    });

    // TEST 3
    test('Bos ev kimligi reddedilir', () {
      expect(
        () => HouseMemberModel(
          userId: 'user001',
          houseId: '   ',
          displayName: 'Test Kullanici',
        ),
        throwsFormatException,
      );
    });

    // TEST 4
    test('Bos gorunen ad reddedilir', () {
      expect(
        () => HouseMemberModel(
          userId: 'user001',
          houseId: 'house001',
          displayName: '   ',
        ),
        throwsFormatException,
      );
    });

    // TEST 5
    test('Metin alanlarindaki bosluklar temizlenir', () {
      final member = HouseMemberModel(
        userId: ' user001 ',
        houseId: ' house001 ',
        displayName: ' Test Kullanici ',
      );

      expect(member.userId, 'user001');
      expect(member.houseId, 'house001');
      expect(member.displayName, 'Test Kullanici');
    });
  });

  group('HouseMemberModel rol testleri', () {
    // TEST 6
    test('Ev yoneticisi dogru belirlenir', () {
      final member = createMember();

      expect(member.role, HouseMemberRole.owner);
      expect(member.isOwner, isTrue);
    });

    // TEST 7
    test('Normal uye yonetici kabul edilmez', () {
      final member = HouseMemberModel(
        userId: 'user002',
        houseId: 'house001',
        displayName: 'Normal Uye',
        role: HouseMemberRole.member,
      );

      expect(member.role, HouseMemberRole.member);
      expect(member.isOwner, isFalse);
    });

    // TEST 8
    test('Varsayilan uyelik rolu member olur', () {
      final member = HouseMemberModel(
        userId: 'user002',
        houseId: 'house001',
        displayName: 'Yeni Uye',
      );

      expect(member.role, HouseMemberRole.member);
      expect(member.isOwner, isFalse);
    });
  });

  group('HouseMemberModel musaitlik testleri', () {
    // TEST 9
    test('Musaitlik bilgisi dogru belirlenir', () {
      final member = createMember();

      expect(member.hasAvailability, isTrue);
      expect(member.availableDays, [1, 3, 5]);
    });

    // TEST 10
    test('Bos musaitlik listesi her gun musait sayilmaz', () {
      final member = HouseMemberModel(
        userId: 'user002',
        houseId: 'house001',
        displayName: 'Yeni Uye',
      );

      expect(member.availableDays, isEmpty);
      expect(member.hasAvailability, isFalse);

      final monday = DateTime(2026, 12, 7);

      expect(member.isAvailableOn(monday), isFalse);
    });

    // TEST 11
    test('Musait olunan gunler dogru belirlenir', () {
      final member = createMember();

      final monday = DateTime(2026, 12, 7);
      final wednesday = DateTime(2026, 12, 9);
      final friday = DateTime(2026, 12, 11);

      expect(member.isAvailableOn(monday), isTrue);
      expect(member.isAvailableOn(wednesday), isTrue);
      expect(member.isAvailableOn(friday), isTrue);
    });

    // TEST 12
    test('Musait olunmayan gunler dogru belirlenir', () {
      final member = createMember();

      final tuesday = DateTime(2026, 12, 8);
      final thursday = DateTime(2026, 12, 10);
      final saturday = DateTime(2026, 12, 12);
      final sunday = DateTime(2026, 12, 13);

      expect(member.isAvailableOn(tuesday), isFalse);
      expect(member.isAvailableOn(thursday), isFalse);
      expect(member.isAvailableOn(saturday), isFalse);
      expect(member.isAvailableOn(sunday), isFalse);
    });

    // TEST 13
    test('Gecersiz ve tekrar eden gunler temizlenir', () {
      final member = HouseMemberModel(
        userId: 'user001',
        houseId: 'house001',
        displayName: 'Test Kullanici',
        availableDays: [7, 3, 3, 1, 0, 8, -1, 5],
      );

      expect(member.availableDays, [1, 3, 5, 7]);
    });

    // TEST 14
    test('Musaitlik listesi disaridan degistirilemez', () {
      final originalDays = [1, 3, 5];

      final member = HouseMemberModel(
        userId: 'user001',
        houseId: 'house001',
        displayName: 'Test Kullanici',
        availableDays: originalDays,
      );

      originalDays.add(7);

      expect(member.availableDays, [1, 3, 5]);

      expect(() => member.availableDays.add(2), throwsUnsupportedError);

      expect(() => member.availableDays.remove(1), throwsUnsupportedError);
    });
  });

  group('HouseMemberModel Firestore donusum testleri', () {
    // TEST 15
    test('Firestore verisi ev uyesi modeline donusturulur', () {
      final member = HouseMemberModel.fromMap(
        createMemberMap(),
        userId: 'user001',
        houseId: 'house001',
      );

      expect(member.userId, 'user001');
      expect(member.houseId, 'house001');
      expect(member.displayName, 'Test Kullanici');
      expect(member.role, HouseMemberRole.owner);
      expect(member.availableDays, [1, 3, 5]);

      // Saat diliminden bagimsiz tarih karsilastirmasi.
      expect(member.joinedAt?.isAtSameMomentAs(joinedAt), isTrue);

      expect(member.lastAssignedAt?.isAtSameMomentAs(lastAssignedAt), isTrue);
    });

    // TEST 16
    test('Ev uyesi Firestore formatina donusturulur', () {
      final member = createMember();
      final map = member.toMap();

      expect(map['displayName'], 'Test Kullanici');
      expect(map['role'], 'owner');
      expect(map['availableDays'], [1, 3, 5]);
      expect(map['joinedAt'], Timestamp.fromDate(joinedAt));

      expect(map['lastAssignedAt'], Timestamp.fromDate(lastAssignedAt));

      // Kimlikler Firestore belge yolundan alinacak.
      expect(map.containsKey('userId'), isFalse);
      expect(map.containsKey('houseId'), isFalse);
      expect(map.length, 5);

      // Firestore icin olusturulan liste modeli degistirmemeli.
      final mappedDays = map['availableDays'] as List<int>;
      mappedDays.add(7);

      expect(member.availableDays, [1, 3, 5]);
    });

    // TEST 17
    test('Veri donusumlerinde uye bilgileri korunur', () {
      final original = createMember();

      final restored = HouseMemberModel.fromMap(
        original.toMap(),
        userId: original.userId,
        houseId: original.houseId,
      );

      expect(restored.userId, original.userId);
      expect(restored.houseId, original.houseId);
      expect(restored.displayName, original.displayName);
      expect(restored.role, original.role);
      expect(restored.availableDays, original.availableDays);

      expect(restored.joinedAt?.isAtSameMomentAs(original.joinedAt!), isTrue);

      expect(
        restored.lastAssignedAt?.isAtSameMomentAs(original.lastAssignedAt!),
        isTrue,
      );

      // DateTime tipindeki veriler de desteklenir.
      final map = createMemberMap();

      map['joinedAt'] = joinedAt;
      map['lastAssignedAt'] = lastAssignedAt;

      final member = HouseMemberModel.fromMap(
        map,
        userId: 'user001',
        houseId: 'house001',
      );

      expect(member.joinedAt, joinedAt);
      expect(member.lastAssignedAt, lastAssignedAt);
    });

    // TEST 18
    test('Belge verisi donusturulur ve eksik belge reddedilir', () {
      final member = HouseMemberModel.fromDocumentData(
        documentId: 'user001',
        houseId: 'house001',
        data: createMemberMap(),
      );

      expect(member.userId, 'user001');
      expect(member.houseId, 'house001');
      expect(member.displayName, 'Test Kullanici');

      expect(
        () => HouseMemberModel.fromDocumentData(
          documentId: 'user001',
          houseId: 'house001',
          data: null,
        ),
        throwsFormatException,
      );
    });

    // TEST 19
    test('Eksik ve gecersiz uye alanlari reddedilir', () {
      for (final field in ['displayName', 'role']) {
        final missingMap = createMemberMap();

        missingMap.remove(field);

        expect(
          () => HouseMemberModel.fromMap(
            missingMap,
            userId: 'user001',
            houseId: 'house001',
          ),
          throwsFormatException,
          reason: '$field alani eksik.',
        );

        final invalidMap = createMemberMap();

        invalidMap[field] = 123;

        expect(
          () => HouseMemberModel.fromMap(
            invalidMap,
            userId: 'user001',
            houseId: 'house001',
          ),
          throwsFormatException,
          reason: '$field alani gecersiz.',
        );
      }

      final invalidRoleMap = createMemberMap();
      invalidRoleMap['role'] = 'admin';

      expect(
        () => HouseMemberModel.fromMap(
          invalidRoleMap,
          userId: 'user001',
          houseId: 'house001',
        ),
        throwsFormatException,
      );

      final memberRoleMap = createMemberMap();
      memberRoleMap['role'] = 'member';

      final normalMember = HouseMemberModel.fromMap(
        memberRoleMap,
        userId: 'user002',
        houseId: 'house001',
      );

      expect(normalMember.role, HouseMemberRole.member);
      expect(normalMember.isOwner, isFalse);
      expect(normalMember.toMap()['role'], 'member');
    });

    // TEST 20
    test('Firestore musaitlik verileri guvenli donusturulur', () {
      final map = createMemberMap();

      map['availableDays'] = [7, 1, 1, 3, 0, 9, '5', null, true];

      final member = HouseMemberModel.fromMap(
        map,
        userId: 'user001',
        houseId: 'house001',
      );

      expect(member.availableDays, [1, 3, 7]);

      // Liste olmayan degerler bos listeye donusturulur.
      map['availableDays'] = 'invalid';

      final invalidDaysMember = HouseMemberModel.fromMap(
        map,
        userId: 'user001',
        houseId: 'house001',
      );

      expect(invalidDaysMember.availableDays, isEmpty);
      expect(invalidDaysMember.hasAvailability, isFalse);

      // Eksik musaitlik bilgisi de bos liste kabul edilir.
      map.remove('availableDays');

      final missingDaysMember = HouseMemberModel.fromMap(
        map,
        userId: 'user001',
        houseId: 'house001',
      );

      expect(missingDaysMember.availableDays, isEmpty);
    });

    // TEST 21
    test('Gecersiz tarih bilgileri reddedilir', () {
      for (final field in ['joinedAt', 'lastAssignedAt']) {
        final map = createMemberMap();

        map[field] = 'invalid-date';

        expect(
          () => HouseMemberModel.fromMap(
            map,
            userId: 'user001',
            houseId: 'house001',
          ),
          throwsFormatException,
          reason: '$field tarihi gecersiz.',
        );
      }
    });
  });

  group('HouseMemberModel copyWith testleri', () {
    // TEST 22
    test('copyWith ile uye bilgileri guncellenir', () {
      final original = createMember();

      final newAssignedAt = DateTime.utc(2026, 12, 10, 12);

      final updated = original.copyWith(
        displayName: 'Guncellenen Kullanici',
        availableDays: [2, 4, 6],
        lastAssignedAt: newAssignedAt,
      );

      expect(updated.displayName, 'Guncellenen Kullanici');
      expect(updated.availableDays, [2, 4, 6]);
      expect(updated.lastAssignedAt, newAssignedAt);
      expect(updated.joinedAt, original.joinedAt);

      // Orijinal nesne degismemeli.
      expect(original.displayName, 'Test Kullanici');
      expect(original.availableDays, [1, 3, 5]);
      expect(original.lastAssignedAt, lastAssignedAt);

      expect(identical(original, updated), isFalse);

      expect(() => original.copyWith(displayName: ''), throwsFormatException);

      final normalized = original.copyWith(availableDays: [7, 7, 2, 9, 0]);

      expect(normalized.availableDays, [2, 7]);

      final clearedDays = original.copyWith(availableDays: []);

      expect(clearedDays.availableDays, isEmpty);
      expect(clearedDays.hasAvailability, isFalse);
    });

    // TEST 23
    test('Kimlikler ve uyelik rolu korunur', () {
      final original = createMember();

      final updated = original.copyWith(
        displayName: 'Yeni Ad',
        availableDays: [2, 4],
      );

      expect(updated.userId, original.userId);
      expect(updated.houseId, original.houseId);
      expect(updated.role, original.role);
      expect(updated.isOwner, isTrue);

      expect(updated.joinedAt, original.joinedAt);
      expect(updated.lastAssignedAt, original.lastAssignedAt);
    });

    // TEST 24
    test('Istege bagli tarih alanlari dogru yonetilir', () {
      final member = HouseMemberModel(
        userId: 'user002',
        houseId: 'house001',
        displayName: 'Yeni Uye',
      );

      expect(member.joinedAt, isNull);
      expect(member.lastAssignedAt, isNull);

      expect(member.toMap()['joinedAt'], isNull);
      expect(member.toMap()['lastAssignedAt'], isNull);

      final datedMember = member.copyWith(
        joinedAt: joinedAt,
        lastAssignedAt: lastAssignedAt,
      );

      expect(datedMember.joinedAt, joinedAt);
      expect(datedMember.lastAssignedAt, lastAssignedAt);

      final preserved = datedMember.copyWith(displayName: 'Yeni Ad');

      expect(preserved.joinedAt, joinedAt);
      expect(preserved.lastAssignedAt, lastAssignedAt);

      final cleared = datedMember.copyWith(
        joinedAt: null,
        lastAssignedAt: null,
      );

      expect(cleared.joinedAt, isNull);
      expect(cleared.lastAssignedAt, isNull);

      final map = createMemberMap();

      map.remove('joinedAt');
      map.remove('lastAssignedAt');

      final restored = HouseMemberModel.fromMap(
        map,
        userId: 'user001',
        houseId: 'house001',
      );

      expect(restored.joinedAt, isNull);
      expect(restored.lastAssignedAt, isNull);
    });
  });
}

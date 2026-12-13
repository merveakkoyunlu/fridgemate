
import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/models/roommate_request.dart';

// Gerçek Firebase bağlantısı olmadan belgeyi taklit eder.
// ignore: subtype_of_sealed_class
class FakeRequestDocument
    implements DocumentSnapshot<Map<String, dynamic>> {
  final Map<String, dynamic>? _data;

  FakeRequestDocument(this._data);

  @override
  String get id => 'request001';

  @override
  Map<String, dynamic>? data() => _data;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

void main() {
  // Örnek tanışma isteği oluşturur.
  RoommateRequest createRequest(
      RoommateRequestStatus status,
      ) {
    return RoommateRequest(
      id: 'request001',
      senderId: 'user001',
      senderName: 'Test Kullanıcı 1',
      receiverId: 'user002',
      receiverName: 'Test Kullanıcı 2',
      status: status,
    );
  }

  // Örnek Firestore belge verisi.
  Map<String, dynamic> createRequestData() {
    return {
      'senderId': 'user001',
      'senderName': 'Test Kullanıcı 1',
      'receiverId': 'user002',
      'receiverName': 'Test Kullanıcı 2',
      'status': 'pending',
      'createdAt': Timestamp.fromDate(
        DateTime.utc(2026, 12, 10),
      ),
      'updatedAt': Timestamp.fromDate(
        DateTime.utc(2026, 12, 11),
      ),
    };
  }

  // =========================================
  // 1. ISTEK DURUMU TESTLERI
  // =========================================

  group('Request Status Tests', () {
    // TEST 1
    test('Bekleyen istek durumu dogru olmali', () {
      final request = createRequest(
        RoommateRequestStatus.pending,
      );

      expect(request.isPending, isTrue);
      expect(request.isAccepted, isFalse);
      expect(request.isRejected, isFalse);
      expect(request.statusLabel, 'Bekliyor');
    });

    // TEST 2
    test('Kabul edilen istek durumu dogru olmali', () {
      final request = createRequest(
        RoommateRequestStatus.accepted,
      );

      expect(request.isPending, isFalse);
      expect(request.isAccepted, isTrue);
      expect(request.isRejected, isFalse);
      expect(request.statusLabel, 'Kabul Edildi');
    });

    // TEST 3
    test('Reddedilen istek durumu dogru olmali', () {
      final request = createRequest(
        RoommateRequestStatus.rejected,
      );

      expect(request.isPending, isFalse);
      expect(request.isAccepted, isFalse);
      expect(request.isRejected, isTrue);
      expect(request.statusLabel, 'Reddedildi');
    });
  });

  // =========================================
  // 2. ISTEK BILGILERI TESTLERI
  // =========================================

  group('Request Information Tests', () {
    // TEST 4
    test('Gonderen ve alici bilgileri dogru olmali', () {
      final request = createRequest(
        RoommateRequestStatus.pending,
      );

      expect(request.id, 'request001');
      expect(request.senderId, 'user001');
      expect(request.senderName, 'Test Kullanıcı 1');
      expect(request.receiverId, 'user002');
      expect(request.receiverName, 'Test Kullanıcı 2');
    });

    // TEST 5
    test('Tarih bilgileri zorunlu olmamali', () {
      final request = createRequest(
        RoommateRequestStatus.pending,
      );

      expect(request.createdAt, isNull);
      expect(request.updatedAt, isNull);
    });
  });

  // =========================================
  // 3. FIRESTORE VERI OKUMA TESTLERI
  // =========================================

  group('Request Deserialization Tests', () {
    // TEST 6
    test('Firestore belge bilgileri dogru okunmali', () {
      final document = FakeRequestDocument(
        createRequestData(),
      );

      final request = RoommateRequest.fromDocument(
        document,
      );

      expect(request.id, 'request001');
      expect(request.senderId, 'user001');
      expect(request.senderName, 'Test Kullanıcı 1');
      expect(request.receiverId, 'user002');
      expect(request.receiverName, 'Test Kullanıcı 2');
      expect(request.isPending, isTrue);
    });

    // TEST 7
    test('Kabul edilen istek Firestore verisinden okunmali', () {
      final data = createRequestData();
      data['status'] = 'accepted';

      final request = RoommateRequest.fromDocument(
        FakeRequestDocument(data),
      );

      expect(request.isAccepted, isTrue);
    });

    // TEST 8
    test('Reddedilen istek Firestore verisinden okunmali', () {
      final data = createRequestData();
      data['status'] = 'rejected';

      final request = RoommateRequest.fromDocument(
        FakeRequestDocument(data),
      );

      expect(request.isRejected, isTrue);
    });

    // TEST 9
    test('Timestamp degerleri DateTime olarak okunmali', () {
      final request = RoommateRequest.fromDocument(
        FakeRequestDocument(createRequestData()),
      );

      expect(
        request.createdAt!.isAtSameMomentAs(
          DateTime.utc(2026, 12, 10),
        ),
        isTrue,
      );

      expect(
        request.updatedAt!.isAtSameMomentAs(
          DateTime.utc(2026, 12, 11),
        ),
        isTrue,
      );
    });

    // TEST 10
    test('Null tarih bilgileri dogru okunmali', () {
      final data = createRequestData();

      data['createdAt'] = null;
      data['updatedAt'] = null;

      final request = RoommateRequest.fromDocument(
        FakeRequestDocument(data),
      );

      expect(request.createdAt, isNull);
      expect(request.updatedAt, isNull);
    });

    // TEST 11
    test('Eksik tarih bilgileri hata olusturmamali', () {
      final data = createRequestData();

      data.remove('createdAt');
      data.remove('updatedAt');

      final request = RoommateRequest.fromDocument(
        FakeRequestDocument(data),
      );

      expect(request.createdAt, isNull);
      expect(request.updatedAt, isNull);
    });
  });

  // =========================================
  // 4. GECERSIZ VERI TESTLERI
  // =========================================

  group('Invalid Request Data Tests', () {
    // TEST 12
    test('Bulunmayan belge FormatException olusturmali', () {
      final document = FakeRequestDocument(null);

      expect(
            () => RoommateRequest.fromDocument(document),
        throwsFormatException,
      );
    });

    // TEST 13
    test('Gecersiz istek durumu reddedilmeli', () {
      final data = createRequestData();
      data['status'] = 'invalidStatus';

      expect(
            () => RoommateRequest.fromDocument(
          FakeRequestDocument(data),
        ),
        throwsArgumentError,
      );
    });

    // TEST 14
    test('Eksik istek durumu hata olusturmali', () {
      final data = createRequestData();
      data.remove('status');

      expect(
            () => RoommateRequest.fromDocument(
          FakeRequestDocument(data),
        ),
        throwsA(isA<TypeError>()),
      );
    });

    // TEST 15
    test('Eksik gonderen ID hata olusturmali', () {
      final data = createRequestData();
      data.remove('senderId');

      expect(
            () => RoommateRequest.fromDocument(
          FakeRequestDocument(data),
        ),
        throwsA(isA<TypeError>()),
      );
    });

    // TEST 16
    test('Yanlis tipte alici ID reddedilmeli', () {
      final data = createRequestData();
      data['receiverId'] = 123;

      expect(
            () => RoommateRequest.fromDocument(
          FakeRequestDocument(data),
        ),
        throwsA(isA<TypeError>()),
      );
    });

    // TEST 17
    test('Yanlis tipte tarih bilgisi reddedilmeli', () {
      final data = createRequestData();
      data['createdAt'] = 'invalid-date';

      expect(
            () => RoommateRequest.fromDocument(
          FakeRequestDocument(data),
        ),
        throwsA(isA<TypeError>()),
      );
    });
  });
}


import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/models/roommate_message.dart';
// ignore: subtype_of_sealed_class
// Gerçek Firebase bağlantısı olmadan belgeyi taklit eder.
// ignore: subtype_of_sealed_class
class FakeMessageDocument
    implements DocumentSnapshot<Map<String, dynamic>> {
  final Map<String, dynamic>? _data;

  FakeMessageDocument(this._data);

  @override
  String get id => 'message001';

  @override
  Map<String, dynamic>? data() => _data;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

void main() {
  // Örnek mesaj oluşturur.
  RoommateMessage createMessage() {
    return const RoommateMessage(
      id: 'message001',
      senderId: 'user001',
      text: 'Merhaba, tanışabilir miyiz?',
    );
  }

  // Örnek Firestore belge verisi.
  Map<String, dynamic> createMessageData() {
    return {
      'senderId': 'user001',
      'text': 'Merhaba, tanışabilir miyiz?',
      'createdAt': Timestamp.fromDate(
        DateTime.utc(2026, 12, 12, 12, 30),
      ),
    };
  }

  // =========================================
  // 1. MESAJ OLUSTURMA TESTLERI
  // =========================================

  group('Message Creation Tests', () {
    // TEST 1
    test('Mesaj bilgileri dogru olusturulmali', () {
      final message = createMessage();

      expect(message.id, 'message001');
      expect(message.senderId, 'user001');
      expect(message.text, 'Merhaba, tanışabilir miyiz?');
    });

    // TEST 2
    test('Tarih bilgisi zorunlu olmamali', () {
      final message = createMessage();

      expect(message.createdAt, isNull);
    });

    // TEST 3
    test('Tarih bilgisi ile mesaj olusturulabilmeli', () {
      final date = DateTime.utc(2026, 12, 12);

      final message = RoommateMessage(
        id: 'message001',
        senderId: 'user001',
        text: 'Merhaba',
        createdAt: date,
      );

      expect(message.createdAt, date);
    });
  });

  // =========================================
  // 2. MESAJ SAHIBI KONTROL TESTLERI
  // =========================================

  group('Message Ownership Tests', () {
    // TEST 4
    test('Mesaj kendi kullanicimiza aitse true donmeli', () {
      final message = createMessage();

      expect(
        message.isSentBy('user001'),
        isTrue,
      );
    });

    // TEST 5
    test('Mesaj baska kullaniciya aitse false donmeli', () {
      final message = createMessage();

      expect(
        message.isSentBy('user002'),
        isFalse,
      );
    });

    // TEST 6
    test('Bos kullanici ID eslesmemeli', () {
      final message = createMessage();

      expect(
        message.isSentBy(''),
        isFalse,
      );
    });
  });

  // =========================================
  // 3. FIRESTORE VERI OKUMA TESTLERI
  // =========================================

  group('Message Deserialization Tests', () {
    // TEST 7
    test('Firestore mesaj bilgileri dogru okunmali', () {
      final message = RoommateMessage.fromDocument(
        FakeMessageDocument(createMessageData()),
      );

      expect(message.id, 'message001');
      expect(message.senderId, 'user001');
      expect(message.text, 'Merhaba, tanışabilir miyiz?');
    });

    // TEST 8
    test('Timestamp DateTime olarak okunmali', () {
      final message = RoommateMessage.fromDocument(
        FakeMessageDocument(createMessageData()),
      );

      expect(
        message.createdAt!.isAtSameMomentAs(
          DateTime.utc(2026, 12, 12, 12, 30),
        ),
        isTrue,
      );
    });

    // TEST 9
    test('Null tarih bilgisi dogru okunmali', () {
      final data = createMessageData();

      data['createdAt'] = null;

      final message = RoommateMessage.fromDocument(
        FakeMessageDocument(data),
      );

      expect(message.createdAt, isNull);
    });

    // TEST 10
    test('Eksik tarih bilgisi hata olusturmamali', () {
      final data = createMessageData();

      data.remove('createdAt');

      final message = RoommateMessage.fromDocument(
        FakeMessageDocument(data),
      );

      expect(message.createdAt, isNull);
    });

    // TEST 11
    test('Gecersiz tarih bilgisi null olarak okunmali', () {
      final data = createMessageData();

      data['createdAt'] = 'invalid-date';

      final message = RoommateMessage.fromDocument(
        FakeMessageDocument(data),
      );

      expect(message.createdAt, isNull);
    });

    // TEST 12
    test('Turkce karakterler ve emojiler korunmali', () {
      final data = createMessageData();

      data['text'] = 'Merhaba 😊 Görüşebilir miyiz?';

      final message = RoommateMessage.fromDocument(
        FakeMessageDocument(data),
      );

      expect(
        message.text,
        'Merhaba 😊 Görüşebilir miyiz?',
      );
    });
  });

  // =========================================
  // 4. GECERSIZ MESAJ VERISI TESTLERI
  // =========================================

  group('Invalid Message Data Tests', () {
    // TEST 13
    test('Bulunmayan mesaj StateError olusturmali', () {
      expect(
            () => RoommateMessage.fromDocument(
          FakeMessageDocument(null),
        ),
        throwsStateError,
      );
    });

    // TEST 14
    test('Eksik gonderen ID hata olusturmali', () {
      final data = createMessageData();

      data.remove('senderId');

      expect(
            () => RoommateMessage.fromDocument(
          FakeMessageDocument(data),
        ),
        throwsA(isA<TypeError>()),
      );
    });

    // TEST 15
    test('Yanlis tipte mesaj icerigi reddedilmeli', () {
      final data = createMessageData();

      data['text'] = 123;

      expect(
            () => RoommateMessage.fromDocument(
          FakeMessageDocument(data),
        ),
        throwsA(isA<TypeError>()),
      );
    });
  });
}

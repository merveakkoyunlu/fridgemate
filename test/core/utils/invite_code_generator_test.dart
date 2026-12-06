import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/core/utils/invite_code_generator.dart';

void main() {
  const validCode = 'K7MP9X4R2W';

  group('InviteCodeGenerator kod uretme testleri', () {
    // TEST 1
    test('Davet kodu uzunlugu 10 karakterdir', () {
      expect(InviteCodeGenerator.codeLength, 10);

      final code = InviteCodeGenerator.generate();

      expect(code.length, 10);
    });

    // TEST 2
    test('Yalnizca izin verilen karakterler kullanilir', () {
      final code = InviteCodeGenerator.generate();

      for (final character in code.split('')) {
        expect(
          InviteCodeGenerator.allowedCharacters.contains(character),
          isTrue,
        );
      }
    });

    // TEST 3
    test('Karakter havuzu 32 benzersiz karakter icerir', () {
      final characters = InviteCodeGenerator.allowedCharacters;

      expect(characters.length, 32);
      expect(characters.split('').toSet().length, 32);
    });

    // TEST 4
    test('Karistirilabilecek karakterler kullanilmaz', () {
      final characters = InviteCodeGenerator.allowedCharacters;

      for (final forbidden in ['0', 'O', '1', 'I']) {
        expect(characters.contains(forbidden), isFalse);
      }
    });

    // TEST 5
    test('Uretilen 1000 kodun tamami bicimsel olarak gecerlidir', () {
      for (var i = 0; i < 1000; i++) {
        final code = InviteCodeGenerator.generate();

        expect(code.length, 10);

        expect(
          InviteCodeGenerator.isValid(code),
          isTrue,
          reason: 'Gecersiz uretilen kod: $code',
        );
      }
    });

    // TEST 6
    test('Rastgele uretilen kodlar cesitlilik gosterir', () {
      final codes = <String>{};

      for (var i = 0; i < 1000; i++) {
        codes.add(InviteCodeGenerator.generate());
      }

      // Rastgelelik icin temel cesitlilik kontrolu.
      // Kesin benzersizlik Firestore tarafinda saglanacaktir.
      expect(codes.length, greaterThan(990));
    });
  });

  group('InviteCodeGenerator normalizasyon testleri', () {
    // TEST 7
    test('Kucuk harfler buyuk harfe donusturulur', () {
      final normalized = InviteCodeGenerator.normalize('k7mp9x4r2w');

      expect(normalized, validCode);
    });

    // TEST 8
    test('Bastaki ve sondaki bosluklar temizlenir', () {
      final normalized = InviteCodeGenerator.normalize('   K7MP9X4R2W   ');

      expect(normalized, validCode);
    });

    // TEST 9
    test('Karisik harfler ve bosluklar normalize edilir', () {
      final normalized = InviteCodeGenerator.normalize('  k7Mp9x4R2w  ');

      expect(normalized, validCode);
    });

    // TEST 10
    test('Gecerli kod normalizasyon sonrasinda degismez', () {
      expect(InviteCodeGenerator.normalize(validCode), validCode);
    });
  });

  group('InviteCodeGenerator dogrulama testleri', () {
    // TEST 11
    test('Gecerli davet kodu kabul edilir', () {
      expect(InviteCodeGenerator.isValid(validCode), isTrue);
    });

    // TEST 12
    test('Kucuk harfli ve bosluklu gecerli kod kabul edilir', () {
      expect(InviteCodeGenerator.isValid('  k7mp9x4r2w  '), isTrue);
    });

    // TEST 13
    test('Eksik ve fazla karakterli kodlar reddedilir', () {
      for (final code in ['K7MP9X4R2', 'K7MP9X4R2WW', 'ABC']) {
        expect(
          InviteCodeGenerator.isValid(code),
          isFalse,
          reason: 'Gecersiz uzunluk: $code',
        );
      }
    });

    // TEST 14
    test('Bos kodlar reddedilir', () {
      for (final code in ['', '   ', '\t', '\n']) {
        expect(InviteCodeGenerator.isValid(code), isFalse);
      }
    });

    // TEST 15
    test('Ozel karakter ve ic bosluk iceren kodlar reddedilir', () {
      for (final code in [
        'K7MP9X4R2!',
        'K7MP9X4R2@',
        'K7MP9X4R2-',
        'K7MP9X4R W',
        'K7MP9X4R2Ç',
      ]) {
        expect(
          InviteCodeGenerator.isValid(code),
          isFalse,
          reason: 'Gecersiz karakter iceren kod: $code',
        );
      }
    });

    // TEST 16
    test('Yasakli karakter iceren kodlar reddedilir', () {
      for (final character in ['0', 'O', '1', 'I']) {
        final code = 'K7MP9X4R2$character';

        expect(
          InviteCodeGenerator.isValid(code),
          isFalse,
          reason: 'Yasakli karakter: $character',
        );
      }
    });
  });

  group('InviteCodeGenerator validateAndNormalize testleri', () {
    // TEST 17
    test('Gecerli kod dogrulanir ve normalize edilir', () {
      final result = InviteCodeGenerator.validateAndNormalize('  k7mp9x4r2w  ');

      expect(result, validCode);

      expect(InviteCodeGenerator.validateAndNormalize(validCode), validCode);
    });

    // TEST 18
    test('Gecersiz kodlar FormatException olusturur', () {
      for (final code in [
        '',
        '   ',
        'ABC',
        'K7MP9X4R2WW',
        'K7MP9X4R20',
        'K7MP9X4R2!',
        'K7MP9X4R W',
      ]) {
        expect(
          () => InviteCodeGenerator.validateAndNormalize(code),
          throwsFormatException,
          reason: 'Gecersiz kod: $code',
        );
      }
    });
  });
}

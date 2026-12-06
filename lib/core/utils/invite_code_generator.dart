import 'dart:math';

class InviteCodeGenerator {
  // Davet kodunun sabit uzunlugu.
  static const int codeLength = 10;

  // Birbiriyle karistirilabilecek karakterler kullanilmaz.
  // 0, O, 1 ve I karakterleri dahil edilmemistir.
  static const String allowedCharacters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  // Kriptografik olarak guvenli rastgele sayi ureticisi.
  static final Random _random = Random.secure();

  // Yardimci siniftan nesne olusturulmasini engeller.
  InviteCodeGenerator._();

  // Rastgele 10 karakterli davet kodu olusturur.
  static String generate() {
    return List<String>.generate(
      codeLength,
      (_) => allowedCharacters[_random.nextInt(allowedCharacters.length)],
      growable: false,
    ).join();
  }

  // Kullanici tarafindan girilen kodu standart hale getirir.
  static String normalize(String code) {
    return code.trim().toUpperCase();
  }

  // Davet kodunun bicimsel olarak gecerli olup olmadigini
  // kontrol eder.
  static bool isValid(String code) {
    final normalizedCode = normalize(code);

    if (normalizedCode.length != codeLength) {
      return false;
    }

    for (final character in normalizedCode.split('')) {
      if (!allowedCharacters.contains(character)) {
        return false;
      }
    }

    return true;
  }

  // Davet kodunu normalize eder ve dogrular.
  // Gecersiz kodlar icin hata olusturur.
  static String validateAndNormalize(String code) {
    final normalizedCode = normalize(code);

    if (!isValid(normalizedCode)) {
      throw const FormatException(
        'Geçersiz davet kodu. Davet kodu 10 karakterden oluşmalıdır.',
      );
    }

    return normalizedCode;
  }
}

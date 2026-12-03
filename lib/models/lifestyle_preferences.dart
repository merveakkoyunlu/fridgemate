// Temizlik alışkanlığı
enum CleanlinessPreference { relaxed, balanced, strict }

// Uyku ve gürültü düzeni
enum SleepNoisePreference { earlyQuiet, lateActive, flexible }

// Misafir ağırlama alışkanlığı
enum GuestPreference { rarely, sometimes, often }

// Ev içerisinde sigara kullanımı tercihi
enum SmokingPreference { noSmoking, smokingAllowed }

// Ortak alışveriş tercihi
enum SharedShoppingPreference { individual, shared, flexible }

class LifestylePreferences {
  final CleanlinessPreference? cleanliness;
  final SleepNoisePreference? sleepNoise;
  final GuestPreference? guests;
  final SmokingPreference? smoking;
  final SharedShoppingPreference? sharedShopping;

  // Constructor
  const LifestylePreferences({
    this.cleanliness,
    this.sleepNoise,
    this.guests,
    this.smoking,
    this.sharedShopping,
  });

  // Bütün yaşam tercihleri belirlenmiş mi?
  bool get isComplete =>
      cleanliness != null &&
      sleepNoise != null &&
      guests != null &&
      smoking != null &&
      sharedShopping != null;

  // Firestore verisini yaşam tercihleri modeline dönüştürür.
  factory LifestylePreferences.fromMap(Map<String, dynamic> map) {
    return LifestylePreferences(
      cleanliness: _parseEnum(CleanlinessPreference.values, map['cleanliness']),
      sleepNoise: _parseEnum(SleepNoisePreference.values, map['sleepNoise']),
      guests: _parseEnum(GuestPreference.values, map['guests']),
      smoking: _parseEnum(SmokingPreference.values, map['smoking']),
      sharedShopping: _parseEnum(
        SharedShoppingPreference.values,
        map['sharedShopping'],
      ),
    );
  }

  // Yaşam tercihlerini Firestore veri biçimine dönüştürür.
  Map<String, dynamic> toMap() {
    return {
      'cleanliness': cleanliness?.name,
      'sleepNoise': sleepNoise?.name,
      'guests': guests?.name,
      'smoking': smoking?.name,
      'sharedShopping': sharedShopping?.name,
    };
  }

  // Firestore'da metin olarak saklanan değeri
  // ilgili enum türüne dönüştürür.
  static T? _parseEnum<T extends Enum>(List<T> values, Object? value) {
    if (value is! String) {
      return null;
    }

    for (final item in values) {
      if (item.name == value) {
        return item;
      }
    }

    return null;
  }
}

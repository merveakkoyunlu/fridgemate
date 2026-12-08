// Kullanıcının ev arama durumu
enum HousingStatus { hasHome, lookingForHome }

class RoommateSearchPreferences {
  final int cityCode;
  final String? district;
  final int minBudget;
  final int maxBudget;
  final HousingStatus housingStatus;

  RoommateSearchPreferences({
    required this.cityCode,
    this.district,
    required this.minBudget,
    required this.maxBudget,
    required this.housingStatus,
  }) {
    if (cityCode < 1 || cityCode > 81) {
      throw ArgumentError('Geçersiz şehir kodu.');
    }

    if (minBudget < 0 || maxBudget <= 0) {
      throw ArgumentError('Geçersiz kira bütçesi.');
    }

    if (minBudget > maxBudget) {
      throw ArgumentError('Minimum bütçe maksimum bütçeden büyük olamaz.');
    }

    if (district != null && district!.trim().isEmpty) {
      throw ArgumentError('İlçe boş olamaz.');
    }
  }

  // Firestore verisini Dart nesnesine dönüştürür.
  factory RoommateSearchPreferences.fromMap(Map<String, dynamic> map) {
    return RoommateSearchPreferences(
      cityCode: map['cityCode'] as int,
      district: map['district'] as String?,
      minBudget: map['minBudget'] as int,
      maxBudget: map['maxBudget'] as int,
      housingStatus: HousingStatus.values.byName(
        map['housingStatus'] as String,
      ),
    );
  }

  // Dart nesnesini Firestore formatına dönüştürür.
  Map<String, dynamic> toMap() {
    return {
      'cityCode': cityCode,
      'district': district,
      'minBudget': minBudget,
      'maxBudget': maxBudget,
      'housingStatus': housingStatus.name,
    };
  }
}

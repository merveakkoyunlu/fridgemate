
import '../models/roommate_search_preferences.dart';

class RoommateSearchFilter {
  // Şehir uyumluluğunu kontrol eder.
  static bool isCityCompatible(
      RoommateSearchPreferences first,
      RoommateSearchPreferences second,
      ) {
    return first.cityCode == second.cityCode;
  }

  // İlçe uyumluluğunu kontrol eder.
  static bool isDistrictCompatible(
      RoommateSearchPreferences first,
      RoommateSearchPreferences second,
      ) {
    // İlçe belirtilmemişse şehir genelinde arama yapılır.
    if (first.district == null || second.district == null) {
      return true;
    }

    return first.district!.trim() == second.district!.trim();
  }

  // Kira bütçelerinin kesişimini kontrol eder.
  static bool isBudgetCompatible(
      RoommateSearchPreferences first,
      RoommateSearchPreferences second,
      ) {
    return first.minBudget <= second.maxBudget &&
        second.minBudget <= first.maxBudget;
  }

  // Ev arama durumlarının uyumluluğunu kontrol eder.
  static bool isHousingCompatible(
      RoommateSearchPreferences first,
      RoommateSearchPreferences second,
      ) {
    return !(first.housingStatus == HousingStatus.hasHome &&
        second.housingStatus == HousingStatus.hasHome);
  }

  // Bütün koşulları birlikte değerlendirir.
  static bool isCompatible(
      RoommateSearchPreferences first,
      RoommateSearchPreferences second,
      ) {
    return isCityCompatible(first, second) &&
        isDistrictCompatible(first, second) &&
        isBudgetCompatible(first, second) &&
        isHousingCompatible(first, second);
  }
}

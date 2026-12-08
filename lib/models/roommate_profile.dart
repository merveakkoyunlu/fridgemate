
import 'lifestyle_preferences.dart';
import 'roommate_search_preferences.dart';

class RoommateProfile {
  final String uid;
  final String displayName;
  final LifestylePreferences preferences;

  // Yeni arama tercihleri
  final RoommateSearchPreferences? searchPreferences;

  const RoommateProfile({
    required this.uid,
    required this.displayName,
    required this.preferences,
    this.searchPreferences,
  });

  bool get hasSearchPreferences => searchPreferences != null;

  factory RoommateProfile.fromMap(
      Map<String, dynamic> map,
      ) {
    final uid = map['uid'];
    final displayName = map['displayName'];
    final rawPreferences = map['preferences'];
    final rawSearchPreferences = map['searchPreferences'];

    if (uid is! String || uid.trim().isEmpty) {
      throw ArgumentError('Geçersiz kullanıcı ID.');
    }

    if (displayName is! String ||
        displayName.trim().isEmpty) {
      throw ArgumentError('Geçersiz kullanıcı adı.');
    }

    if (rawPreferences is! Map<String, dynamic>) {
      throw ArgumentError('Geçersiz yaşam tercihleri.');
    }

    return RoommateProfile(
      uid: uid,
      displayName: displayName,

      preferences: LifestylePreferences.fromMap(
        rawPreferences,
      ),

      searchPreferences: rawSearchPreferences == null
          ? null
          : RoommateSearchPreferences.fromMap(
        Map<String, dynamic>.from(
          rawSearchPreferences as Map,
        ),
      ),
    );
  }
}

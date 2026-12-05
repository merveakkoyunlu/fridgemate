
import 'lifestyle_preferences.dart';

class RoommateProfile {
  final String uid;
  final String displayName;
  final LifestylePreferences preferences;

  const RoommateProfile({
    required this.uid,
    required this.displayName,
    required this.preferences,
  });

  factory RoommateProfile.fromMap(
      Map<String, dynamic> map,
      ) {
    final uid = map['uid'];
    final displayName = map['displayName'];
    final rawPreferences = map['preferences'];

    if (uid is! String ||
        uid.trim().isEmpty ||
        displayName is! String ||
        displayName.trim().isEmpty ||
        rawPreferences is! Map<String, dynamic>) {
      throw const FormatException(
        'Geçersiz ev arkadaşı profili.',
      );
    }

    return RoommateProfile(
      uid: uid,
      displayName: displayName,
      preferences: LifestylePreferences.fromMap(
        rawPreferences,
      ),
    );
  }
}

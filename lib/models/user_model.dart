import 'package:cloud_firestore/cloud_firestore.dart';

import 'lifestyle_preferences.dart';

class UserModel {
  final String uid;
  final String firstName;
  final String lastName;
  final String email;

  // Yeni kişisel bilgiler
  final int? age;
  final String? occupation;
  final String? bio;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  final String? houseId;
  final List<int> availableDays;
  final LifestylePreferences preferences;

  static const Object _unset = Object();

  UserModel({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.age,
    this.occupation,
    this.bio,
    this.createdAt,
    this.updatedAt,
    this.houseId,
    List<int> availableDays = const [],
    this.preferences = const LifestylePreferences(),
  }) : availableDays = List<int>.unmodifiable(
         _parseAvailableDays(availableDays),
       );

  String get fullName => '$firstName $lastName'.trim();

  bool get hasHouse => houseId != null && houseId!.trim().isNotEmpty;

  bool get hasAvailability => availableDays.isNotEmpty;

  bool get hasCompletePreferences => preferences.isComplete;

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final rawPreferences = map['preferences'];

    return UserModel(
      uid: _requiredString(map, 'uid'),

      firstName: _requiredString(map, 'firstName'),

      lastName: _requiredString(map, 'lastName'),

      email: _requiredString(map, 'email'),

      age: _parseAge(map['age']),

      occupation: _optionalString(map['occupation']),

      bio: _optionalString(map['bio']),

      createdAt: _parseDateTime(map['createdAt']),

      updatedAt: _parseDateTime(map['updatedAt']),

      houseId: _optionalString(map['houseId']),

      availableDays: _parseAvailableDays(map['availableDays']),

      preferences: rawPreferences is Map<String, dynamic>
          ? LifestylePreferences.fromMap(rawPreferences)
          : const LifestylePreferences(),
    );
  }

  factory UserModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    return UserModel.fromDocumentData(
      documentId: document.id,
      data: document.exists ? document.data() : null,
    );
  }

  factory UserModel.fromDocumentData({
    required String documentId,
    required Map<String, dynamic>? data,
  }) {
    if (data == null) {
      throw FormatException('Kullanıcı belgesi bulunamadı: $documentId');
    }

    final user = UserModel.fromMap(data);

    if (user.uid != documentId) {
      throw const FormatException(
        'Kullanıcı UID bilgisi belge kimliğiyle eşleşmiyor.',
      );
    }

    return user;
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,

      if (age != null) 'age': age,
      if (occupation != null) 'occupation': occupation,
      if (bio != null) 'bio': bio,

      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),

      'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),

      'houseId': houseId,

      'availableDays': List<int>.from(availableDays),

      'preferences': preferences.toMap(),
    };
  }

  UserModel copyWith({
    String? firstName,
    String? lastName,
    String? email,
    Object? age = _unset,
    Object? occupation = _unset,
    Object? bio = _unset,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
    Object? houseId = _unset,
    List<int>? availableDays,
    LifestylePreferences? preferences,
  }) {
    return UserModel(
      uid: uid,

      firstName: firstName ?? this.firstName,

      lastName: lastName ?? this.lastName,

      email: email ?? this.email,

      age: identical(age, _unset) ? this.age : age as int?,

      occupation: identical(occupation, _unset)
          ? this.occupation
          : occupation as String?,

      bio: identical(bio, _unset) ? this.bio : bio as String?,

      createdAt: identical(createdAt, _unset)
          ? this.createdAt
          : createdAt as DateTime?,

      updatedAt: identical(updatedAt, _unset)
          ? this.updatedAt
          : updatedAt as DateTime?,

      houseId: identical(houseId, _unset) ? this.houseId : houseId as String?,

      availableDays: availableDays ?? this.availableDays,

      preferences: preferences ?? this.preferences,
    );
  }

  static int? _parseAge(Object? value) {
    if (value is int && value >= 1 && value <= 120) {
      return value;
    }

    return null;
  }

  static String _requiredString(Map<String, dynamic> map, String key) {
    final value = map[key];

    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Geçersiz veya eksik kullanıcı alanı: $key');
    }

    return value;
  }

  static String? _optionalString(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value;
    }

    return null;
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  static List<int> _parseAvailableDays(Object? value) {
    if (value is! List) {
      return const [];
    }

    final days =
        value
            .whereType<int>()
            .where((day) => day >= 1 && day <= 7)
            .toSet()
            .toList()
          ..sort();

    return days;
  }
}

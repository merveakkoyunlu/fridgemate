import 'package:cloud_firestore/cloud_firestore.dart';

import 'lifestyle_preferences.dart';

class UserModel {
  final String uid;
  final String firstName;
  final String lastName;
  final String email;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  final String? houseId;
  final List<int> availableDays;
  final LifestylePreferences preferences;

  // Nullable alanların copyWith içerisinde yönetilmesi.
  static const Object _unset = Object();

  // Constructor
  UserModel({
    required this.uid,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.createdAt,
    this.updatedAt,
    this.houseId,
    List<int> availableDays = const [],
    this.preferences = const LifestylePreferences(),
  }) : availableDays = List<int>.unmodifiable(
         _parseAvailableDays(availableDays),
       );

  // Kullanıcının tam adı.
  String get fullName => '$firstName $lastName'.trim();

  // Kullanıcının bir eve bağlı olup olmadığı.
  bool get hasHouse => houseId != null && houseId!.trim().isNotEmpty;

  // Kullanıcının müsaitlik bilgisi var mı?
  bool get hasAvailability => availableDays.isNotEmpty;

  // Yaşam tercihleri tamamlanmış mı?
  bool get hasCompletePreferences => preferences.isComplete;

  // Firestore verisini kullanıcı modeline dönüştürür.
  factory UserModel.fromMap(Map<String, dynamic> map) {
    final rawPreferences = map['preferences'];

    return UserModel(
      uid: _requiredString(map, 'uid'),
      firstName: _requiredString(map, 'firstName'),
      lastName: _requiredString(map, 'lastName'),
      email: _requiredString(map, 'email'),
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
      houseId: _optionalString(map['houseId']),
      availableDays: _parseAvailableDays(map['availableDays']),
      preferences: rawPreferences is Map<String, dynamic>
          ? LifestylePreferences.fromMap(rawPreferences)
          : const LifestylePreferences(),
    );
  }

  // Gerçek Firestore belgesinden kullanıcı modeli oluşturur.
  factory UserModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    return UserModel.fromDocumentData(
      documentId: document.id,
      data: document.exists ? document.data() : null,
    );
  }

  // Belge verisini doğrular ve kullanıcı modeline dönüştürür.
  // Firebase bağlantısı olmadan da test edilebilir.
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

  // Kullanıcı modelini Firestore veri biçimine dönüştürür.
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
      'houseId': houseId,
      'availableDays': List<int>.from(availableDays),
      'preferences': preferences.toMap(),
    };
  }

  // Mevcut nesneyi değiştirmeden güncellenmiş
  // bir kullanıcı nesnesi oluşturur.
  UserModel copyWith({
    String? firstName,
    String? lastName,
    String? email,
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

  // Zorunlu metin alanlarını doğrular.
  static String _requiredString(Map<String, dynamic> map, String key) {
    final value = map[key];

    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Geçersiz veya eksik kullanıcı alanı: $key');
    }

    return value;
  }

  // İsteğe bağlı metin alanlarını okur.
  static String? _optionalString(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value;
    }

    return null;
  }

  // Firestore Timestamp değerini DateTime'a dönüştürür.
  static DateTime? _parseDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  // Müsait günleri doğrular, tekrarları kaldırır ve sıralar.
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

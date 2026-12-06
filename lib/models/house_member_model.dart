import 'package:cloud_firestore/cloud_firestore.dart';

// Ev uyelerinin sahip olabilecegi roller.
enum HouseMemberRole { owner, member }

class HouseMemberModel {
  final String userId;
  final String houseId;
  final String displayName;
  final HouseMemberRole role;
  final List<int> availableDays;
  final DateTime? joinedAt;
  final DateTime? lastAssignedAt;

  static const Object _unset = Object();

  HouseMemberModel({
    required String userId,
    required String houseId,
    required String displayName,
    this.role = HouseMemberRole.member,
    List<int> availableDays = const [],
    this.joinedAt,
    this.lastAssignedAt,
  }) : userId = _requiredString(userId, 'userId'),
       houseId = _requiredString(houseId, 'houseId'),
       displayName = _requiredString(displayName, 'displayName'),
       availableDays = List<int>.unmodifiable(
         _parseAvailableDays(availableDays),
       );

  // Uyenin ev yoneticisi olup olmadigini kontrol eder.
  bool get isOwner => role == HouseMemberRole.owner;

  // Uyenin musaitlik bilgisi olup olmadigini kontrol eder.
  bool get hasAvailability => availableDays.isNotEmpty;

  // Uyenin belirtilen tarihte musait olup olmadigini kontrol eder.
  bool isAvailableOn(DateTime date) {
    return availableDays.contains(date.weekday);
  }

  // Firestore verisini HouseMemberModel nesnesine donusturur.
  factory HouseMemberModel.fromMap(
    Map<String, dynamic> map, {
    required String userId,
    required String houseId,
  }) {
    return HouseMemberModel(
      userId: userId,
      houseId: houseId,
      displayName: _requiredString(map['displayName'], 'displayName'),
      role: _parseRole(map['role']),
      availableDays: _parseAvailableDays(map['availableDays']),
      joinedAt: _parseDateTime(map['joinedAt']),
      lastAssignedAt: _parseDateTime(map['lastAssignedAt']),
    );
  }

  // Firestore belgesinden uye modeli olusturur.
  factory HouseMemberModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    return HouseMemberModel.fromDocumentData(
      documentId: document.id,
      houseId: houseId,
      data: document.exists ? document.data() : null,
    );
  }

  // Firebase baglantisi gerektirmeden belge verisini donusturur.
  // Birim testlerinde de kullanilabilir.
  factory HouseMemberModel.fromDocumentData({
    required String documentId,
    required String houseId,
    required Map<String, dynamic>? data,
  }) {
    if (data == null) {
      throw FormatException('Ev üyesi belgesi bulunamadı: $documentId');
    }

    return HouseMemberModel.fromMap(data, userId: documentId, houseId: houseId);
  }

  // Uye bilgilerini Firestore'a uygun formata donusturur.
  Map<String, dynamic> toMap() {
    return {
      'displayName': displayName,
      'role': role.name,
      'availableDays': List<int>.from(availableDays),
      'joinedAt': joinedAt == null ? null : Timestamp.fromDate(joinedAt!),
      'lastAssignedAt': lastAssignedAt == null
          ? null
          : Timestamp.fromDate(lastAssignedAt!),
    };
  }

  // Mevcut nesneyi degistirmeden yeni bir kopya olusturur.
  // Kullanici kimligi, ev kimligi ve uyelik rolu korunur.
  HouseMemberModel copyWith({
    String? displayName,
    List<int>? availableDays,
    Object? joinedAt = _unset,
    Object? lastAssignedAt = _unset,
  }) {
    return HouseMemberModel(
      userId: userId,
      houseId: houseId,
      displayName: displayName ?? this.displayName,
      role: role,
      availableDays: availableDays ?? this.availableDays,
      joinedAt: identical(joinedAt, _unset)
          ? this.joinedAt
          : joinedAt as DateTime?,
      lastAssignedAt: identical(lastAssignedAt, _unset)
          ? this.lastAssignedAt
          : lastAssignedAt as DateTime?,
    );
  }

  // Zorunlu metin alanlarini dogrular.
  static String _requiredString(Object? value, String fieldName) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Geçersiz veya eksik ev üyesi alanı: $fieldName');
    }

    return value.trim();
  }

  // Firestore'daki rol bilgisini enum tipine donusturur.
  static HouseMemberRole _parseRole(Object? value) {
    if (value == 'owner') {
      return HouseMemberRole.owner;
    }

    if (value == 'member') {
      return HouseMemberRole.member;
    }

    throw const FormatException('Geçersiz ev üyeliği rolü.');
  }

  // Musaitlik gunlerini dogrular ve siralar.
  // Pazartesi: 1, Pazar: 7.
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

  // Firestore Timestamp verisini DateTime tipine donusturur.
  static DateTime? _parseDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value == null) {
      return null;
    }

    throw const FormatException('Geçersiz ev üyesi tarih bilgisi.');
  }
}

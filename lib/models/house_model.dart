import 'package:cloud_firestore/cloud_firestore.dart';

class HouseModel {
  final String id;
  final String name;
  final String ownerId;
  final String inviteCode;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static const Object _unset = Object();

  HouseModel({
    required String id,
    required String name,
    required String ownerId,
    required String inviteCode,
    this.createdAt,
    this.updatedAt,
  }) : id = _requiredString(id, 'id'),
       name = _requiredString(name, 'name'),
       ownerId = _requiredString(ownerId, 'ownerId'),
       inviteCode = _requiredString(inviteCode, 'inviteCode');

  // Verilen kullanicinin ev sahibi olup olmadigini kontrol eder.
  bool isOwner(String userId) {
    return ownerId == userId;
  }

  // Firestore verisini HouseModel nesnesine donusturur.
  factory HouseModel.fromMap(Map<String, dynamic> map, {required String id}) {
    return HouseModel(
      id: id,
      name: _requiredString(map['name'], 'name'),
      ownerId: _requiredString(map['ownerId'], 'ownerId'),
      inviteCode: _requiredString(map['inviteCode'], 'inviteCode'),
      createdAt: _parseDateTime(map['createdAt']),
      updatedAt: _parseDateTime(map['updatedAt']),
    );
  }

  // Firestore belgesinden ev modeli olusturur.
  factory HouseModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    return HouseModel.fromDocumentData(
      documentId: document.id,
      data: document.exists ? document.data() : null,
    );
  }

  // Belge verisini Firebase baglantisindan bagimsiz donusturur.
  // Birim testlerinde de kullanilabilir.
  factory HouseModel.fromDocumentData({
    required String documentId,
    required Map<String, dynamic>? data,
  }) {
    if (data == null) {
      throw FormatException('Ev belgesi bulunamadı: $documentId');
    }

    return HouseModel.fromMap(data, id: documentId);
  }

  // Ev modelini Firestore'a uygun veri yapisina donusturur.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'ownerId': ownerId,
      'inviteCode': inviteCode,
      'createdAt': createdAt == null ? null : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
    };
  }

  // Mevcut nesneyi degistirmeden guncellenmis kopyasini olusturur.
  HouseModel copyWith({
    String? name,
    String? inviteCode,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
  }) {
    return HouseModel(
      id: id,
      name: name ?? this.name,
      ownerId: ownerId,
      inviteCode: inviteCode ?? this.inviteCode,
      createdAt: identical(createdAt, _unset)
          ? this.createdAt
          : createdAt as DateTime?,
      updatedAt: identical(updatedAt, _unset)
          ? this.updatedAt
          : updatedAt as DateTime?,
    );
  }

  // Zorunlu metin alanlarini dogrular.
  static String _requiredString(Object? value, String fieldName) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Geçersiz veya eksik ev alanı: $fieldName');
    }

    return value.trim();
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

    throw const FormatException('Geçersiz ev tarih bilgisi.');
  }
}

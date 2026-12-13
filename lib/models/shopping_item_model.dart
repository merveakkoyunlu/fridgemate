import 'package:cloud_firestore/cloud_firestore.dart';

class ShoppingItemModel {
  final String id;
  final String houseId;
  final String name;
  final String quantity;
  final bool purchased;
  final String createdBy;

  static const int maxNameLength = 100;
  static const int maxQuantityLength = 50;

  ShoppingItemModel({
    required String id,
    required String houseId,
    required String name,
    required String quantity,
    required String createdBy,
    this.purchased = false,
  }) : id = _requiredString(id, 'id'),
       houseId = _requiredString(houseId, 'houseId'),
       name = validateName(name),
       quantity = validateQuantity(quantity),
       createdBy = _requiredString(createdBy, 'createdBy');

  bool get isPending => !purchased;

  String get statusLabel => purchased ? 'Alındı' : 'Bekliyor';

  bool isCreatedBy(String userId) {
    return createdBy == userId;
  }

  // Firestore verisini modele donusturur.
  factory ShoppingItemModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
    required String houseId,
  }) {
    final purchased = map['purchased'];

    if (purchased is! bool) {
      throw const FormatException('Geçersiz satın alma durumu.');
    }

    return ShoppingItemModel(
      id: id,
      houseId: houseId,
      name: validateName(map['name']),
      quantity: validateQuantity(map['quantity']),
      purchased: purchased,
      createdBy: _requiredString(map['createdBy'], 'createdBy'),
    );
  }

  factory ShoppingItemModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    final data = document.data();

    if (!document.exists || data == null) {
      throw FormatException('Alışveriş ürünü bulunamadı: ${document.id}');
    }

    return ShoppingItemModel.fromMap(data, id: document.id, houseId: houseId);
  }

  // Modeli Firestore verisine donusturur.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'quantity': quantity,
      'purchased': purchased,
      'createdBy': createdBy,
    };
  }

  // Kimlik bilgilerini koruyarak yeni bir model olusturur.
  ShoppingItemModel copyWith({
    String? name,
    String? quantity,
    bool? purchased,
  }) {
    return ShoppingItemModel(
      id: id,
      houseId: houseId,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      purchased: purchased ?? this.purchased,
      createdBy: createdBy,
    );
  }

  static String validateName(Object? value) {
    final name = _requiredString(value, 'name');

    if (name.length > maxNameLength) {
      throw const FormatException('Ürün adı en fazla 100 karakter olabilir.');
    }

    return name;
  }

  static String validateQuantity(Object? value) {
    final quantity = _requiredString(value, 'quantity');

    if (quantity.length > maxQuantityLength) {
      throw const FormatException(
        'Ürün miktarı en fazla 50 karakter olabilir.',
      );
    }

    return quantity;
  }

  static String _requiredString(Object? value, String fieldName) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Geçersiz veya eksik ürün alanı: $fieldName');
    }

    return value.trim();
  }
}

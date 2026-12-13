import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/shopping_item_model.dart';

class ShoppingServiceException implements Exception {
  final String message;

  const ShoppingServiceException(this.message);

  @override
  String toString() => message;
}

class ShoppingService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ShoppingService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // Giris yapmis kullanicinin kimligini alir.
  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const ShoppingServiceException(
        'Bu işlemi yapabilmek için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  String _validateId(String value, String fieldName) {
    if (value.trim().isEmpty ||
        value != value.trim() ||
        value.contains('/') ||
        value == '.' ||
        value == '..') {
      throw ShoppingServiceException('Geçersiz $fieldName.');
    }

    return value;
  }

  // Ilgili evin alisveris koleksiyonunu getirir.
  CollectionReference<Map<String, dynamic>> _items(String houseId) {
    final validatedId = _validateId(houseId, 'ev kimliği');

    return _firestore
        .collection('houses')
        .doc(validatedId)
        .collection('shopping');
  }

  DocumentReference<Map<String, dynamic>> _item(String houseId, String itemId) {
    return _items(houseId).doc(_validateId(itemId, 'ürün kimliği'));
  }

  // Alisveris listesini anlik olarak dinler.
  Stream<List<ShoppingItemModel>> watchItems(String houseId) {
    final uid = _requireUid();

    return _items(houseId)
        .snapshots(includeMetadataChanges: true)
        .where(
          (snapshot) =>
              !snapshot.metadata.hasPendingWrites &&
              !snapshot.metadata.isFromCache,
        )
        .map((snapshot) {
          if (_auth.currentUser?.uid != uid) {
            throw const ShoppingServiceException('Kullanıcı oturumu değişti.');
          }

          final items = snapshot.docs
              .map(
                (document) =>
                    ShoppingItemModel.fromDocument(document, houseId: houseId),
              )
              .toList();

          items.sort((first, second) {
            // Alinmamis urunler ilk sirada gosterilir.
            if (first.purchased != second.purchased) {
              return first.purchased ? 1 : -1;
            }

            final comparison = first.name.toLowerCase().compareTo(
              second.name.toLowerCase(),
            );

            if (comparison != 0) {
              return comparison;
            }

            return first.id.compareTo(second.id);
          });

          return List<ShoppingItemModel>.unmodifiable(items);
        });
  }

  // Yeni alisveris urunu olusturur.
  Future<String> addItem({
    required String houseId,
    required String name,
    required String quantity,
  }) async {
    final uid = _requireUid();

    final reference = _items(houseId).doc();

    final item = ShoppingItemModel(
      id: reference.id,
      houseId: houseId,
      name: name,
      quantity: quantity,
      createdBy: uid,
    );

    await reference.set(item.toMap());

    return reference.id;
  }

  // Urunun adini ve miktarini gunceller.
  Future<void> updateItem({
    required String houseId,
    required String itemId,
    required String name,
    required String quantity,
  }) async {
    _requireUid();

    final validatedName = ShoppingItemModel.validateName(name);

    final validatedQuantity = ShoppingItemModel.validateQuantity(quantity);

    await _item(
      houseId,
      itemId,
    ).update({'name': validatedName, 'quantity': validatedQuantity});
  }

  // Urunun satin alinma durumunu gunceller.
  Future<void> setPurchased({
    required String houseId,
    required String itemId,
    required bool purchased,
  }) async {
    _requireUid();

    await _item(houseId, itemId).update({'purchased': purchased});
  }

  // Alisveris urununu siler.
  Future<void> deleteItem({
    required String houseId,
    required String itemId,
  }) async {
    _requireUid();

    await _item(houseId, itemId).delete();
  }
}

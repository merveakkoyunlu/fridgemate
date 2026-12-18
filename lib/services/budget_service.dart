import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/monthly_budget_model.dart';

class BudgetServiceException implements Exception {
  final String message;

  const BudgetServiceException(this.message);

  @override
  String toString() => message;
}

class BudgetService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  BudgetService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  DocumentReference<Map<String, dynamic>> _budget(
    String houseId,
    int year,
    int month,
  ) {
    final budgetId = MonthlyBudgetModel.documentId(year, month);

    return _firestore
        .collection('houses')
        .doc(houseId)
        .collection('budgets')
        .doc(budgetId);
  }

  DocumentReference<Map<String, dynamic>> _member(
    String houseId,
    String userId,
  ) {
    return _firestore
        .collection('houses')
        .doc(houseId)
        .collection('members')
        .doc(userId);
  }

  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const BudgetServiceException(
        'Bu işlemi yapabilmek için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const BudgetServiceException(
        'Kullanıcı oturumu değişti. Lütfen tekrar deneyin.',
      );
    }
  }

  String _validateId(String value) {
    if (value.trim().isEmpty ||
        value != value.trim() ||
        value.contains('/') ||
        value == '.' ||
        value == '..') {
      throw const BudgetServiceException('Geçersiz ev kimliği.');
    }

    return value;
  }

  // Ev yöneticisinin işlem yetkisini doğrular.
  Future<void> _requireOwner(
    Transaction transaction,
    String houseId,
    String userId,
  ) async {
    final document = await transaction.get(_member(houseId, userId));

    final data = document.data();

    if (!document.exists || data == null) {
      throw const BudgetServiceException('Bu evin üyesi değilsiniz.');
    }

    if (data['role'] != 'owner') {
      throw const BudgetServiceException(
        'Bütçeyi yalnızca ev yöneticisi değiştirebilir.',
      );
    }
  }

  // Seçilen ayın bütçesini anlık olarak takip eder.
  Stream<MonthlyBudgetModel?> watchBudget({
    required String houseId,
    required int year,
    required int month,
  }) async* {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    try {
      final budgetRef = _budget(validHouseId, year, month);

      final membership = await _member(
        validHouseId,
        uid,
      ).get(const GetOptions(source: Source.server));

      if (_auth.currentUser?.uid != uid) return;

      if (!membership.exists || membership.data() == null) {
        throw const BudgetServiceException(
          'Bu evin bütçe bilgilerine erişim yetkiniz yok.',
        );
      }

      await for (final snapshot in budgetRef.snapshots(
        includeMetadataChanges: true,
      )) {
        if (_auth.currentUser?.uid != uid) return;

        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) {
          continue;
        }

        if (!snapshot.exists) {
          yield null;
          continue;
        }

        yield MonthlyBudgetModel.fromDocument(snapshot, houseId: validHouseId);
      }
    } on FirebaseException catch (error) {
      if (_auth.currentUser?.uid != uid &&
          (error.code == 'permission-denied' ||
              error.code == 'unauthenticated')) {
        return;
      }
      rethrow;
    }
  }

  // Aylık bütçeyi oluşturur veya günceller.
  Future<void> saveBudget({
    required String houseId,
    required int year,
    required int month,
    required int amountKurus,
  }) async {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    final budget = MonthlyBudgetModel(
      houseId: validHouseId,
      year: year,
      month: month,
      amountKurus: amountKurus,
      updatedBy: uid,
      updatedAt: DateTime.now(),
    );

    final budgetRef = _budget(validHouseId, year, month);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireOwner(transaction, validHouseId, uid);

      _ensureSameUser(uid);

      final data = budget.toMap();

      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.set(budgetRef, data);
    });
  }

  // Seçilen ayın bütçesini kaldırır.
  Future<void> deleteBudget({
    required String houseId,
    required int year,
    required int month,
  }) async {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    final budgetRef = _budget(validHouseId, year, month);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireOwner(transaction, validHouseId, uid);

      final document = await transaction.get(budgetRef);

      if (!document.exists) {
        return;
      }

      _ensureSameUser(uid);

      transaction.delete(budgetRef);
    });
  }
}

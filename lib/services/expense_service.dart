import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/expense_model.dart';

class ExpenseServiceException implements Exception {
  final String message;

  const ExpenseServiceException(this.message);

  @override
  String toString() => message;
}

class ExpenseService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ExpenseService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _expenses(String houseId) {
    return _firestore.collection('houses').doc(houseId).collection('expenses');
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
      throw const ExpenseServiceException(
        'Bu işlemi yapabilmek için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const ExpenseServiceException(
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
      throw const ExpenseServiceException('Geçersiz belge kimliği.');
    }

    return value;
  }

  // İşlemi yapan kullanıcının ev üyeliğini doğrular.
  Future<Map<String, dynamic>> _requireMembership(
    Transaction transaction,
    String houseId,
    String uid,
  ) async {
    final document = await transaction.get(_member(houseId, uid));

    final data = document.data();

    if (!document.exists || data == null) {
      throw const ExpenseServiceException(
        'Bu evin giderlerine erişim yetkiniz yok.',
      );
    }

    return data;
  }

  // Ödeyen kişinin ve katılımcıların üyeliklerini doğrular.
  Future<void> _validateExpenseMembers(
    Transaction transaction,
    ExpenseModel expense,
    String currentUid,
  ) async {
    final userIds = <String>{expense.paidBy, ...expense.participantIds};

    userIds.remove(currentUid);

    for (final userId in userIds) {
      final document = await transaction.get(_member(expense.houseId, userId));

      if (!document.exists) {
        throw const ExpenseServiceException(
          'Seçilen kişilerden biri artık ev üyesi değil.',
        );
      }
    }
  }

  void _requireManagePermission({
    required ExpenseModel expense,
    required String uid,
    required Map<String, dynamic> membership,
  }) {
    final isOwner = membership['role'] == 'owner';
    final isCreator = expense.createdBy == uid;

    if (!isOwner && !isCreator) {
      throw const ExpenseServiceException(
        'Bu gideri yalnızca oluşturan kişi veya ev yöneticisi değiştirebilir.',
      );
    }
  }

  // Giderleri Firebase üzerinden anlık takip eder.
  Stream<List<ExpenseModel>> watchExpenses(String houseId) async* {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    try {
      final membership = await _member(
        validHouseId,
        uid,
      ).get(const GetOptions(source: Source.server));

      if (_auth.currentUser?.uid != uid) return;

      if (!membership.exists) {
        throw const ExpenseServiceException(
          'Bu evin giderlerine erişim yetkiniz yok.',
        );
      }

      await for (final snapshot in _expenses(
        validHouseId,
      ).snapshots(includeMetadataChanges: true)) {
        if (_auth.currentUser?.uid != uid) return;

        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) {
          continue;
        }

        final expenses = snapshot.docs
            .map(
              (document) =>
                  ExpenseModel.fromDocument(document, houseId: validHouseId),
            )
            .toList();

        expenses.sort((first, second) {
          final dateComparison = second.expenseDate.compareTo(
            first.expenseDate,
          );

          if (dateComparison != 0) {
            return dateComparison;
          }

          final createdComparison = second.createdAt.compareTo(first.createdAt);

          if (createdComparison != 0) {
            return createdComparison;
          }

          return first.id.compareTo(second.id);
        });

        yield List<ExpenseModel>.unmodifiable(expenses);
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

  // Yeni gider kaydeder.
  Future<String> addExpense({
    required String houseId,
    required String title,
    required ExpenseCategory category,
    BillType? billType,
    required int amountKurus,
    required String paidBy,
    required List<String> participantIds,
    required DateTime expenseDate,
    DateTime? dueDate,
  }) async {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    final reference = _expenses(validHouseId).doc();
    final now = DateTime.now();

    final expense = ExpenseModel(
      id: reference.id,
      houseId: validHouseId,
      title: title,
      category: category,
      billType: billType,
      amountKurus: amountKurus,
      paidBy: paidBy,
      participantIds: participantIds,
      expenseDate: expenseDate,
      dueDate: dueDate,
      createdBy: uid,
      createdAt: now,
      updatedAt: now,
    );

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireMembership(transaction, validHouseId, uid);

      await _validateExpenseMembers(transaction, expense, uid);

      _ensureSameUser(uid);

      final data = expense.toMap();

      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.set(reference, data);
    });

    return reference.id;
  }

  // Mevcut gideri düzenler.
  Future<void> updateExpense({
    required String houseId,
    required String expenseId,
    required String title,
    required ExpenseCategory category,
    BillType? billType,
    required int amountKurus,
    required String paidBy,
    required List<String> participantIds,
    required DateTime expenseDate,
    DateTime? dueDate,
  }) async {
    final validHouseId = _validateId(houseId);
    final validExpenseId = _validateId(expenseId);
    final uid = _requireUid();

    final reference = _expenses(validHouseId).doc(validExpenseId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      final membership = await _requireMembership(
        transaction,
        validHouseId,
        uid,
      );

      final document = await transaction.get(reference);

      if (!document.exists) {
        throw const ExpenseServiceException('Güncellenecek gider bulunamadı.');
      }

      final existing = ExpenseModel.fromDocument(
        document,
        houseId: validHouseId,
      );

      _requireManagePermission(
        expense: existing,
        uid: uid,
        membership: membership,
      );

      final updated = ExpenseModel(
        id: existing.id,
        houseId: existing.houseId,
        title: title,
        category: category,
        billType: billType,
        amountKurus: amountKurus,
        paidBy: paidBy,
        participantIds: participantIds,
        expenseDate: expenseDate,
        dueDate: dueDate,
        createdBy: existing.createdBy,
        createdAt: existing.createdAt,
        updatedAt: existing.updatedAt,
      );

      await _validateExpenseMembers(transaction, updated, uid);

      _ensureSameUser(uid);

      final data = updated.toMap();

      data.remove('createdBy');
      data.remove('createdAt');
      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.update(reference, data);
    });
  }

  // Gider kaydını siler.
  Future<void> deleteExpense({
    required String houseId,
    required String expenseId,
  }) async {
    final validHouseId = _validateId(houseId);
    final validExpenseId = _validateId(expenseId);
    final uid = _requireUid();

    final reference = _expenses(validHouseId).doc(validExpenseId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      final membership = await _requireMembership(
        transaction,
        validHouseId,
        uid,
      );

      final document = await transaction.get(reference);

      if (!document.exists) {
        throw const ExpenseServiceException('Silinecek gider bulunamadı.');
      }

      final expense = ExpenseModel.fromDocument(
        document,
        houseId: validHouseId,
      );

      _requireManagePermission(
        expense: expense,
        uid: uid,
        membership: membership,
      );

      _ensureSameUser(uid);

      transaction.delete(reference);
    });
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/expense_model.dart';
import '../models/upcoming_bill_model.dart';

class UpcomingBillServiceException implements Exception {
  final String message;

  const UpcomingBillServiceException(this.message);

  @override
  String toString() => message;
}

class UpcomingBillService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  UpcomingBillService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _bills(String houseId) {
    return _firestore
        .collection('houses')
        .doc(houseId)
        .collection('upcomingBills');
  }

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
      throw const UpcomingBillServiceException(
        'Bu işlemi yapabilmek için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const UpcomingBillServiceException(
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
      throw const UpcomingBillServiceException('Geçersiz belge kimliği.');
    }

    return value;
  }

  // Ev üyeliğini doğrular.
  Future<Map<String, dynamic>> _requireMembership(
    Transaction transaction,
    String houseId,
    String userId,
  ) async {
    final document = await transaction.get(_member(houseId, userId));

    final data = document.data();

    if (!document.exists || data == null) {
      throw const UpcomingBillServiceException(
        'İlgili kullanıcı bu evin üyesi değil.',
      );
    }

    return data;
  }

  // Fatura katılımcılarının ev üyeliğini kontrol eder.
  Future<void> _validateParticipants(
    Transaction transaction,
    String houseId,
    List<String> participantIds,
    String currentUserId,
  ) async {
    for (final participantId in participantIds) {
      if (participantId == currentUserId) {
        continue;
      }

      await _requireMembership(transaction, houseId, participantId);
    }
  }

  void _requireManagePermission({
    required UpcomingBillModel bill,
    required String uid,
    required Map<String, dynamic> membership,
  }) {
    final isOwner = membership['role'] == 'owner';

    if (!isOwner && bill.createdBy != uid) {
      throw const UpcomingBillServiceException(
        'Bu faturayı düzenleme veya silme yetkiniz yok.',
      );
    }
  }

  // Bekleyen faturaları anlık takip eder.
  Stream<List<UpcomingBillModel>> watchBills(String houseId) async* {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    try {
      final membership = await _member(
        validHouseId,
        uid,
      ).get(const GetOptions(source: Source.server));

      if (_auth.currentUser?.uid != uid) return;

      if (!membership.exists || membership.data() == null) {
        throw const UpcomingBillServiceException(
          'Bu evin faturalarına erişim yetkiniz yok.',
        );
      }

      await for (final snapshot in _bills(
        validHouseId,
      ).snapshots(includeMetadataChanges: true)) {
        if (_auth.currentUser?.uid != uid) return;

        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) {
          continue;
        }

        final bills = snapshot.docs
            .map(
              (document) => UpcomingBillModel.fromDocument(
                document,
                houseId: validHouseId,
              ),
            )
            .toList();

        bills.sort((first, second) {
          final dueComparison = first.dueDate.compareTo(second.dueDate);

          if (dueComparison != 0) {
            return dueComparison;
          }

          final createdComparison = first.createdAt.compareTo(second.createdAt);

          if (createdComparison != 0) {
            return createdComparison;
          }

          return first.id.compareTo(second.id);
        });

        yield List<UpcomingBillModel>.unmodifiable(bills);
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

  // Yeni fatura oluşturur.
  Future<String> addBill({
    required String houseId,
    required String title,
    required BillType billType,
    required int amountKurus,
    required List<String> participantIds,
    required DateTime dueDate,
  }) async {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    final billRef = _bills(validHouseId).doc();

    final now = DateTime.now();

    final bill = UpcomingBillModel(
      id: billRef.id,
      houseId: validHouseId,
      title: title,
      billType: billType,
      amountKurus: amountKurus,
      participantIds: participantIds,
      dueDate: dueDate,
      createdBy: uid,
      createdAt: now,
      updatedAt: now,
    );

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireMembership(transaction, validHouseId, uid);

      await _validateParticipants(
        transaction,
        validHouseId,
        bill.participantIds,
        uid,
      );

      _ensureSameUser(uid);

      final data = bill.toMap();

      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.set(billRef, data);
    });

    return billRef.id;
  }

  // Mevcut faturayı günceller.
  Future<void> updateBill({
    required String houseId,
    required String billId,
    required String title,
    required BillType billType,
    required int amountKurus,
    required List<String> participantIds,
    required DateTime dueDate,
  }) async {
    final validHouseId = _validateId(houseId);
    final validBillId = _validateId(billId);
    final uid = _requireUid();

    final billRef = _bills(validHouseId).doc(validBillId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      final membership = await _requireMembership(
        transaction,
        validHouseId,
        uid,
      );

      final document = await transaction.get(billRef);

      if (!document.exists) {
        throw const UpcomingBillServiceException('Fatura kaydı bulunamadı.');
      }

      final existingBill = UpcomingBillModel.fromDocument(
        document,
        houseId: validHouseId,
      );

      _requireManagePermission(
        bill: existingBill,
        uid: uid,
        membership: membership,
      );

      final updatedBill = UpcomingBillModel(
        id: existingBill.id,
        houseId: validHouseId,
        title: title,
        billType: billType,
        amountKurus: amountKurus,
        participantIds: participantIds,
        dueDate: dueDate,
        createdBy: existingBill.createdBy,
        createdAt: existingBill.createdAt,
        updatedAt: existingBill.updatedAt,
      );

      await _validateParticipants(
        transaction,
        validHouseId,
        updatedBill.participantIds,
        uid,
      );

      _ensureSameUser(uid);

      final data = updatedBill.toMap();

      data.remove('createdBy');
      data.remove('createdAt');

      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.update(billRef, data);
    });
  }

  // Bekleyen faturayı siler.
  Future<void> deleteBill({
    required String houseId,
    required String billId,
  }) async {
    final validHouseId = _validateId(houseId);
    final validBillId = _validateId(billId);
    final uid = _requireUid();

    final billRef = _bills(validHouseId).doc(validBillId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      final membership = await _requireMembership(
        transaction,
        validHouseId,
        uid,
      );

      final document = await transaction.get(billRef);

      if (!document.exists) {
        throw const UpcomingBillServiceException('Fatura kaydı bulunamadı.');
      }

      final bill = UpcomingBillModel.fromDocument(
        document,
        houseId: validHouseId,
      );

      _requireManagePermission(bill: bill, uid: uid, membership: membership);

      _ensureSameUser(uid);

      transaction.delete(billRef);
    });
  }

  // Ödenen faturayı gerçek gider kaydına dönüştürür.
  Future<String> markAsPaid({
    required String houseId,
    required String billId,
    required DateTime paymentDate,
    required DateTime expectedUpdatedAt,
    required int expectedAmountKurus,
  }) async {
    final validHouseId = _validateId(houseId);
    final validBillId = _validateId(billId);
    final uid = _requireUid();

    final localDate = paymentDate.toLocal();
    final now = DateTime.now();

    final expenseDate = DateTime(
      localDate.year,
      localDate.month,
      localDate.day,
    );

    final today = DateTime(now.year, now.month, now.day);

    if (expenseDate.isAfter(today)) {
      throw const UpcomingBillServiceException(
        'Ödeme tarihi gelecekte olamaz.',
      );
    }

    final billRef = _bills(validHouseId).doc(validBillId);

    final expenseRef = _expenses(validHouseId).doc('bill_$validBillId');

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireMembership(transaction, validHouseId, uid);

      final billDocument = await transaction.get(billRef);

      if (!billDocument.exists) {
        throw const UpcomingBillServiceException(
          'Fatura bulunamadı veya daha önce sonuçlandırıldı.',
        );
      }

      final expenseDocument = await transaction.get(expenseRef);

      if (expenseDocument.exists) {
        throw const UpcomingBillServiceException(
          'Bu faturaya ait gider kaydı zaten bulunuyor.',
        );
      }

      final bill = UpcomingBillModel.fromDocument(
        billDocument,
        houseId: validHouseId,
      );
      if (!bill.updatedAt.isAtSameMomentAs(expectedUpdatedAt) ||
          bill.amountKurus != expectedAmountKurus) {
        throw const UpcomingBillServiceException(
          'Fatura bilgileri değişti. Güncel faturayı kontrol '
          'ederek ödeme işlemini yeniden başlatın.',
        );
      }

      await _validateParticipants(
        transaction,
        validHouseId,
        bill.participantIds,
        uid,
      );

      final createdAt = DateTime.now();

      final dueDate = DateTime(
        bill.dueDate.year,
        bill.dueDate.month,
        bill.dueDate.day,
      );

      final expense = ExpenseModel(
        id: expenseRef.id,
        houseId: validHouseId,
        title: bill.title,
        category: ExpenseCategory.bill,
        billType: bill.billType,
        amountKurus: bill.amountKurus,
        paidBy: uid,
        participantIds: bill.participantIds,
        expenseDate: expenseDate,
        dueDate: dueDate,
        createdBy: uid,
        createdAt: createdAt,
        updatedAt: createdAt,
      );

      _ensureSameUser(uid);

      final data = expense.toMap();

      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.set(expenseRef, data);
      transaction.delete(billRef);
    });

    return expenseRef.id;
  }
}

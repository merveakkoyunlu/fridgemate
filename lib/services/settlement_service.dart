import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/settlement_model.dart';

class SettlementServiceException implements Exception {
  final String message;

  const SettlementServiceException(this.message);

  @override
  String toString() => message;
}

class SettlementService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  SettlementService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _settlements(String houseId) {
    return _firestore
        .collection('houses')
        .doc(houseId)
        .collection('settlements');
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

  DocumentReference<Map<String, dynamic>> _paymentLock(
    String houseId,
    String fromUserId,
    String toUserId,
  ) {
    return _firestore
        .collection('houses')
        .doc(houseId)
        .collection('settlementLocks')
        .doc(fromUserId)
        .collection('recipients')
        .doc(toUserId);
  }

  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const SettlementServiceException(
        'Bu işlemi yapabilmek için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const SettlementServiceException(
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
      throw const SettlementServiceException('Geçersiz belge kimliği.');
    }

    return value;
  }

  // Kullanıcının ev üyeliğini doğrular.
  Future<void> _requireMembership(
    Transaction transaction,
    String houseId,
    String userId,
  ) async {
    final document = await transaction.get(_member(houseId, userId));

    if (!document.exists || document.data() == null) {
      throw const SettlementServiceException(
        'İlgili kullanıcı bu evin üyesi değil.',
      );
    }
  }

  // Ödeme kayıtlarını anlık olarak takip eder.
  Stream<List<SettlementModel>> watchSettlements(String houseId) async* {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    try {
      final membership = await _member(
        validHouseId,
        uid,
      ).get(const GetOptions(source: Source.server));

      if (_auth.currentUser?.uid != uid) return;

      if (!membership.exists) {
        throw const SettlementServiceException(
          'Bu evin ödeme kayıtlarına erişim yetkiniz yok.',
        );
      }

      await for (final snapshot in _settlements(
        validHouseId,
      ).snapshots(includeMetadataChanges: true)) {
        if (_auth.currentUser?.uid != uid) return;

        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) {
          continue;
        }

        final settlements = snapshot.docs
            .map(
              (document) =>
                  SettlementModel.fromDocument(document, houseId: validHouseId),
            )
            .toList();

        settlements.sort((first, second) {
          final dateComparison = second.createdAt.compareTo(first.createdAt);

          if (dateComparison != 0) {
            return dateComparison;
          }

          return first.id.compareTo(second.id);
        });

        yield List<SettlementModel>.unmodifiable(settlements);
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

  // Yeni ödeme bildirimi oluşturur.
  Future<String> reportPayment({
    required String houseId,
    required String toUserId,
    required int amountKurus,
  }) async {
    final validHouseId = _validateId(houseId);
    final validReceiverId = _validateId(toUserId);
    final uid = _requireUid();

    if (uid == validReceiverId) {
      throw const SettlementServiceException(
        'Kendinize ödeme bildirimi oluşturamazsınız.',
      );
    }

    final settlementRef = _settlements(validHouseId).doc();

    final lockRef = _paymentLock(validHouseId, uid, validReceiverId);

    final settlement = SettlementModel(
      id: settlementRef.id,
      houseId: validHouseId,
      fromUserId: uid,
      toUserId: validReceiverId,
      amountKurus: amountKurus,
      status: SettlementStatus.pending,
      createdAt: DateTime.now(),
    );

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireMembership(transaction, validHouseId, uid);

      await _requireMembership(transaction, validHouseId, validReceiverId);

      final lockDocument = await transaction.get(lockRef);

      if (lockDocument.exists) {
        throw const SettlementServiceException(
          'Bu kullanıcıya ait onay bekleyen '
          'bir ödeme bildiriminiz zaten bulunuyor.',
        );
      }

      _ensureSameUser(uid);

      final data = settlement.toMap();

      data['createdAt'] = FieldValue.serverTimestamp();

      transaction.set(settlementRef, data);

      transaction.set(lockRef, {'settlementId': settlementRef.id});
    });

    return settlementRef.id;
  }

  // Alacaklı tarafından ödeme onaylanır.
  Future<void> approveSettlement({
    required String houseId,
    required String settlementId,
  }) async {
    await _resolveSettlement(
      houseId: houseId,
      settlementId: settlementId,
      status: SettlementStatus.approved,
    );
  }

  // Alacaklı tarafından ödeme reddedilir.
  Future<void> rejectSettlement({
    required String houseId,
    required String settlementId,
  }) async {
    await _resolveSettlement(
      houseId: houseId,
      settlementId: settlementId,
      status: SettlementStatus.rejected,
    );
  }

  // Ödeme sonucunu güvenli şekilde günceller.
  Future<void> _resolveSettlement({
    required String houseId,
    required String settlementId,
    required SettlementStatus status,
  }) async {
    if (status == SettlementStatus.pending) {
      throw const SettlementServiceException(
        'Geçersiz ödeme sonuçlandırma işlemi.',
      );
    }

    final validHouseId = _validateId(houseId);
    final validSettlementId = _validateId(settlementId);
    final uid = _requireUid();

    final settlementRef = _settlements(validHouseId).doc(validSettlementId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireMembership(transaction, validHouseId, uid);

      final document = await transaction.get(settlementRef);

      if (!document.exists) {
        throw const SettlementServiceException('Ödeme bildirimi bulunamadı.');
      }

      final settlement = SettlementModel.fromDocument(
        document,
        houseId: validHouseId,
      );

      if (!settlement.isReceiver(uid)) {
        throw const SettlementServiceException(
          'Bu ödemeyi yalnızca ödemeyi alan kişi '
          'onaylayabilir veya reddedebilir.',
        );
      }

      if (!settlement.isPending) {
        throw const SettlementServiceException(
          'Bu ödeme bildirimi daha önce sonuçlandırılmış.',
        );
      }

      final lockRef = _paymentLock(
        validHouseId,
        settlement.fromUserId,
        settlement.toUserId,
      );

      final lockDocument = await transaction.get(lockRef);

      final lockData = lockDocument.data();

      if (!lockDocument.exists ||
          lockData == null ||
          lockData['settlementId'] != settlement.id) {
        throw const SettlementServiceException(
          'Ödeme kayıtlarında tutarsızlık bulundu.',
        );
      }

      _ensureSameUser(uid);

      transaction.update(settlementRef, {
        'status': status.name,
        'resolvedAt': FieldValue.serverTimestamp(),
      });

      transaction.delete(lockRef);
    });
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/expense_model.dart';
import '../models/recurring_bill_model.dart';

class RecurringBillServiceException implements Exception {
  final String message;

  const RecurringBillServiceException(this.message);

  @override
  String toString() => message;
}

class RecurringBillService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  RecurringBillService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _templates(String houseId) {
    return _firestore
        .collection('houses')
        .doc(houseId)
        .collection('recurringBills');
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
      throw const RecurringBillServiceException(
        'Bu işlemi yapmak için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const RecurringBillServiceException(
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
      throw const RecurringBillServiceException('Geçersiz belge kimliği.');
    }

    return value;
  }

  // Kullanıcının ev üyeliğini doğrular.
  Future<Map<String, dynamic>> _requireMembership(
    Transaction transaction,
    String houseId,
    String userId,
  ) async {
    final document = await transaction.get(_member(houseId, userId));

    final data = document.data();

    if (!document.exists || data == null) {
      throw const RecurringBillServiceException(
        'İlgili kullanıcı bu evin üyesi değil.',
      );
    }

    return data;
  }

  // Şablon katılımcılarının güncel ev üyeliğini kontrol eder.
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
    required RecurringBillModel template,
    required String uid,
    required Map<String, dynamic> membership,
  }) {
    final isOwner = membership['role'] == 'owner';

    if (!isOwner && template.createdBy != uid) {
      throw const RecurringBillServiceException(
        'Bu şablonu yönetme yetkiniz yok.',
      );
    }
  }

  Future<RecurringBillModel> _readManagedTemplate({
    required Transaction transaction,
    required String houseId,
    required String uid,
    required DocumentReference<Map<String, dynamic>> reference,
  }) async {
    final membership = await _requireMembership(transaction, houseId, uid);

    final document = await transaction.get(reference);

    if (!document.exists) {
      throw const RecurringBillServiceException('Fatura şablonu bulunamadı.');
    }

    final template = RecurringBillModel.fromDocument(
      document,
      houseId: houseId,
    );

    _requireManagePermission(
      template: template,
      uid: uid,
      membership: membership,
    );

    return template;
  }

  // Tekrarlanan fatura şablonlarını anlık takip eder.
  Stream<List<RecurringBillModel>> watchTemplates(String houseId) async* {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    try {
      final membership = await _member(
        validHouseId,
        uid,
      ).get(const GetOptions(source: Source.server));

      if (_auth.currentUser?.uid != uid) return;

      if (!membership.exists || membership.data() == null) {
        throw const RecurringBillServiceException(
          'Bu evin fatura şablonlarına erişim yetkiniz yok.',
        );
      }

      await for (final snapshot in _templates(
        validHouseId,
      ).snapshots(includeMetadataChanges: true)) {
        if (_auth.currentUser?.uid != uid) return;

        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) {
          continue;
        }

        final templates = snapshot.docs
            .map(
              (document) => RecurringBillModel.fromDocument(
                document,
                houseId: validHouseId,
              ),
            )
            .toList();

        templates.sort((first, second) {
          if (first.isActive != second.isActive) {
            return first.isActive ? -1 : 1;
          }

          final dayComparison = first.dueDay.compareTo(second.dueDay);

          if (dayComparison != 0) {
            return dayComparison;
          }

          final titleComparison = first.title.compareTo(second.title);

          if (titleComparison != 0) {
            return titleComparison;
          }

          return first.id.compareTo(second.id);
        });

        yield List<RecurringBillModel>.unmodifiable(templates);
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

  // Yeni tekrarlanan fatura şablonu oluşturur.
  Future<String> addTemplate({
    required String houseId,
    required String title,
    required BillType billType,
    required int amountKurus,
    required List<String> participantIds,
    required int dueDay,
    required int startYear,
    required int startMonth,
  }) async {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    final reference = _templates(validHouseId).doc();

    final now = DateTime.now();

    final template = RecurringBillModel(
      id: reference.id,
      houseId: validHouseId,
      title: title,
      billType: billType,
      amountKurus: amountKurus,
      participantIds: participantIds,
      dueDay: dueDay,
      startYear: startYear,
      startMonth: startMonth,
      createdBy: uid,
      createdAt: now,
      updatedAt: now,
      isActive: true,
    );

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _requireMembership(transaction, validHouseId, uid);

      await _validateParticipants(
        transaction,
        validHouseId,
        template.participantIds,
        uid,
      );

      _ensureSameUser(uid);

      final data = template.toMap();

      data['createdAt'] = FieldValue.serverTimestamp();
      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.set(reference, data);
    });

    return reference.id;
  }

  // Mevcut fatura şablonunu günceller.
  Future<void> updateTemplate({
    required String houseId,
    required String templateId,
    required String title,
    required BillType billType,
    required int amountKurus,
    required List<String> participantIds,
    required int dueDay,
    required int startYear,
    required int startMonth,
  }) async {
    final validHouseId = _validateId(houseId);
    final validTemplateId = _validateId(templateId);
    final uid = _requireUid();

    final reference = _templates(validHouseId).doc(validTemplateId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      final existingTemplate = await _readManagedTemplate(
        transaction: transaction,
        houseId: validHouseId,
        uid: uid,
        reference: reference,
      );

      final updatedTemplate = RecurringBillModel(
        id: existingTemplate.id,
        houseId: validHouseId,
        title: title,
        billType: billType,
        amountKurus: amountKurus,
        participantIds: participantIds,
        dueDay: dueDay,
        startYear: startYear,
        startMonth: startMonth,
        createdBy: existingTemplate.createdBy,
        createdAt: existingTemplate.createdAt,
        updatedAt: existingTemplate.updatedAt,
        isActive: existingTemplate.isActive,
      );

      await _validateParticipants(
        transaction,
        validHouseId,
        updatedTemplate.participantIds,
        uid,
      );

      _ensureSameUser(uid);

      final data = updatedTemplate.toMap();

      data.remove('createdBy');
      data.remove('createdAt');

      data['updatedAt'] = FieldValue.serverTimestamp();

      transaction.update(reference, data);
    });
  }

  // Şablonu etkinleştirir veya duraklatır.
  Future<void> setActive({
    required String houseId,
    required String templateId,
    required bool isActive,
  }) async {
    final validHouseId = _validateId(houseId);
    final validTemplateId = _validateId(templateId);
    final uid = _requireUid();

    final reference = _templates(validHouseId).doc(validTemplateId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      final template = await _readManagedTemplate(
        transaction: transaction,
        houseId: validHouseId,
        uid: uid,
        reference: reference,
      );

      if (template.isActive == isActive) {
        return;
      }

      if (isActive) {
        await _validateParticipants(
          transaction,
          validHouseId,
          template.participantIds,
          uid,
        );
      }

      _ensureSameUser(uid);

      transaction.update(reference, {
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // Şablonu siler, oluşturulmuş faturaları korur.
  Future<void> deleteTemplate({
    required String houseId,
    required String templateId,
  }) async {
    final validHouseId = _validateId(houseId);
    final validTemplateId = _validateId(templateId);
    final uid = _requireUid();

    final reference = _templates(validHouseId).doc(validTemplateId);

    await _firestore.runTransaction<void>((transaction) async {
      _ensureSameUser(uid);

      await _readManagedTemplate(
        transaction: transaction,
        houseId: validHouseId,
        uid: uid,
        reference: reference,
      );

      _ensureSameUser(uid);

      transaction.delete(reference);
    });
  }
}

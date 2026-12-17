import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/recurring_bill_model.dart';

class RecurringBillGenerationException implements Exception {
  final String message;

  const RecurringBillGenerationException(this.message);

  @override
  String toString() => message;
}

enum _GenerationStatus { generated, alreadyGenerated, skipped }

class RecurringBillGenerationResult {
  final int year;
  final int month;
  final int generatedCount;
  final int alreadyGeneratedCount;
  final int skippedCount;
  final List<String> failedTemplateIds;

  RecurringBillGenerationResult({
    required this.year,
    required this.month,
    required this.generatedCount,
    required this.alreadyGeneratedCount,
    required this.skippedCount,
    required List<String> failedTemplateIds,
  }) : failedTemplateIds = List<String>.unmodifiable(failedTemplateIds);

  int get failedCount => failedTemplateIds.length;

  bool get hasErrors => failedCount > 0;

  int get totalCount =>
      generatedCount + alreadyGeneratedCount + skippedCount + failedCount;
}

class RecurringBillGenerationService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  RecurringBillGenerationService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  DocumentReference<Map<String, dynamic>> _house(String houseId) {
    return _firestore.collection('houses').doc(houseId);
  }

  CollectionReference<Map<String, dynamic>> _templates(String houseId) {
    return _house(houseId).collection('recurringBills');
  }

  CollectionReference<Map<String, dynamic>> _bills(String houseId) {
    return _house(houseId).collection('upcomingBills');
  }

  CollectionReference<Map<String, dynamic>> _expenses(String houseId) {
    return _house(houseId).collection('expenses');
  }

  CollectionReference<Map<String, dynamic>> _occurrences(String houseId) {
    return _house(houseId).collection('recurringBillOccurrences');
  }

  DocumentReference<Map<String, dynamic>> _member(
    String houseId,
    String userId,
  ) {
    return _house(houseId).collection('members').doc(userId);
  }

  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const RecurringBillGenerationException(
        'Fatura oluşturmak için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  void _ensureSameUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const RecurringBillGenerationException(
        'Kullanıcı oturumu değişti.',
      );
    }
  }

  String _validateId(String value) {
    if (value.trim().isEmpty ||
        value != value.trim() ||
        value.contains('/') ||
        value == '.' ||
        value == '..') {
      throw const RecurringBillGenerationException('Geçersiz belge kimliği.');
    }

    return value;
  }

  Future<void> _requireMembership(
    Transaction transaction,
    String houseId,
    String userId,
  ) async {
    final document = await transaction.get(_member(houseId, userId));

    if (!document.exists || document.data() == null) {
      throw const RecurringBillGenerationException(
        'İlgili kullanıcı artık bu evin üyesi değil.',
      );
    }
  }

  // İçinde bulunulan ayın bekleyen faturalarını oluşturur.
  Future<RecurringBillGenerationResult> generateCurrentMonth({
    required String houseId,
  }) async {
    final validHouseId = _validateId(houseId);
    final uid = _requireUid();

    final now = DateTime.now();

    final year = now.year;
    final month = now.month;

    final membership = await _member(
      validHouseId,
      uid,
    ).get(const GetOptions(source: Source.server));

    _ensureSameUser(uid);

    if (!membership.exists || membership.data() == null) {
      throw const RecurringBillGenerationException(
        'Bu ev için fatura oluşturma yetkiniz yok.',
      );
    }

    final snapshot = await _templates(validHouseId)
        .get(const GetOptions(source: Source.server));

    _ensureSameUser(uid);

    var generatedCount = 0;
    var alreadyGeneratedCount = 0;
    var skippedCount = 0;

    final failedTemplateIds = <String>[];

    for (final document in snapshot.docs) {
      _ensureSameUser(uid);

      try {
        final status = await _generateTemplate(
          houseId: validHouseId,
          templateId: document.id,
          uid: uid,
          year: year,
          month: month,
          now: now,
        );

        switch (status) {
          case _GenerationStatus.generated:
            generatedCount++;
            break;

          case _GenerationStatus.alreadyGenerated:
            alreadyGeneratedCount++;
            break;

          case _GenerationStatus.skipped:
            skippedCount++;
            break;
        }
      } catch (_) {
        _ensureSameUser(uid);

        failedTemplateIds.add(document.id);
      }
    }

    return RecurringBillGenerationResult(
      year: year,
      month: month,
      generatedCount: generatedCount,
      alreadyGeneratedCount: alreadyGeneratedCount,
      skippedCount: skippedCount,
      failedTemplateIds: failedTemplateIds,
    );
  }

  // Bir şablondan yalnızca bir dönemlik fatura oluşturur.
  Future<_GenerationStatus> _generateTemplate({
    required String houseId,
    required String templateId,
    required String uid,
    required int year,
    required int month,
    required DateTime now,
  }) async {
    final validTemplateId = _validateId(templateId);

    final templateRef = _templates(houseId).doc(validTemplateId);

    return _firestore.runTransaction<_GenerationStatus>((transaction) async {
      _ensureSameUser(uid);

      await _requireMembership(transaction, houseId, uid);

      final templateDocument = await transaction.get(templateRef);

      if (!templateDocument.exists) {
        return _GenerationStatus.skipped;
      }

      final template = RecurringBillModel.fromDocument(
        templateDocument,
        houseId: houseId,
      );

      if (!template.appliesToMonth(year, month)) {
        return _GenerationStatus.skipped;
      }

      final occurrenceId = template.occurrenceId(year, month);

      final occurrenceRef = _occurrences(houseId).doc(occurrenceId);

      final billRef = _bills(houseId).doc(occurrenceId);

      final expenseRef = _expenses(houseId).doc('bill_$occurrenceId');

      final occurrenceDocument = await transaction.get(occurrenceRef);

      if (occurrenceDocument.exists) {
        return _GenerationStatus.alreadyGenerated;
      }

      final billDocument = await transaction.get(billRef);

      final expenseDocument = await transaction.get(expenseRef);

      // Dönem kaydı dışında mevcut kayıt varsa üzerine yazılmaz.
      if (billDocument.exists || expenseDocument.exists) {
        throw const RecurringBillGenerationException(
          'Bu döneme ait mevcut fatura veya gider bulundu.',
        );
      }

      // Şablon katılımcılarının ev üyeliği doğrulanır.
      for (final participantId in template.participantIds) {
        if (participantId == uid) {
          continue;
        }

        await _requireMembership(transaction, houseId, participantId);
      }

      final bill = template.createPendingBill(
        year: year,
        month: month,
        generatingUserId: uid,
        now: now,
      );

      final billData = bill.toMap();

      billData['createdAt'] = FieldValue.serverTimestamp();

      billData['updatedAt'] = FieldValue.serverTimestamp();

      _ensureSameUser(uid);

      // Bekleyen fatura ve dönem kaydı birlikte oluşturulur.
      transaction.set(billRef, billData);

      transaction.set(occurrenceRef, {
        'templateId': template.id,
        'billId': bill.id,
        'year': year,
        'month': month,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return _GenerationStatus.generated;
    });
  }
}

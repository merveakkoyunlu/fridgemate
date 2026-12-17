import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/models/settlement_model.dart';

final createdAt = DateTime.utc(2026, 12, 16);
final resolvedAt = DateTime.utc(2026, 12, 17);

SettlementModel createSettlement({
  String id = 'settlement001',
  String fromUserId = 'userA',
  String toUserId = 'userB',
  int amountKurus = 30000,
  SettlementStatus status = SettlementStatus.pending,
  DateTime? resolutionDate,
}) {
  return SettlementModel(
    id: id,
    houseId: 'house001',
    fromUserId: fromUserId,
    toUserId: toUserId,
    amountKurus: amountKurus,
    status: status,
    createdAt: createdAt,
    resolvedAt: resolutionDate,
  );
}

void main() {
  group('Odeme modeli testleri', () {
    test('Bekleyen odeme olusturulabilir', () {
      final settlement = createSettlement();

      expect(settlement.isPending, isTrue);
      expect(settlement.isApproved, isFalse);
      expect(settlement.isRejected, isFalse);

      expect(settlement.amountKurus, 30000);
      expect(settlement.amountTl, 300);
      expect(settlement.resolvedAt, isNull);
      expect(settlement.statusLabel, 'Onay bekliyor');

      expect(settlement.involvesUser('userA'), isTrue);

      expect(settlement.involvesUser('userB'), isTrue);

      expect(settlement.involvesUser('userC'), isFalse);

      expect(settlement.isSender('userA'), isTrue);
      expect(settlement.isReceiver('userB'), isTrue);
    });

    test('Onaylanan odeme olusturulabilir', () {
      final settlement = createSettlement(
        status: SettlementStatus.approved,
        resolutionDate: resolvedAt,
      );

      expect(settlement.isApproved, isTrue);
      expect(settlement.isPending, isFalse);
      expect(settlement.statusLabel, 'Onaylandı');
      expect(settlement.resolvedAt, resolvedAt);
    });

    test('Reddedilen odeme olusturulabilir', () {
      final settlement = createSettlement(
        status: SettlementStatus.rejected,
        resolutionDate: resolvedAt,
      );

      expect(settlement.isRejected, isTrue);
      expect(settlement.isApproved, isFalse);
      expect(settlement.statusLabel, 'Reddedildi');
    });

    test('Kullanici kendisine odeme yapamaz', () {
      expect(
        () => createSettlement(fromUserId: 'userA', toUserId: 'userA'),
        throwsA(isA<FormatException>()),
      );
    });

    test('Gecersiz odeme tutarlari reddedilir', () {
      for (final amount in [0, -100, SettlementModel.maxAmountKurus + 1]) {
        expect(
          () => createSettlement(amountKurus: amount),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('Gecersiz kullanici kimlikleri reddedilir', () {
      for (final userId in ['', ' ', ' userA', 'user/A', '..']) {
        expect(
          () => createSettlement(fromUserId: userId),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('Bekleyen odemenin sonuc tarihi olamaz', () {
      expect(
        () => createSettlement(resolutionDate: resolvedAt),
        throwsA(isA<FormatException>()),
      );
    });

    test('Sonuclanan odemenin islem tarihi zorunludur', () {
      for (final status in [
        SettlementStatus.approved,
        SettlementStatus.rejected,
      ]) {
        expect(
          () => createSettlement(status: status),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('Sonuc tarihi olusturma tarihinden once olamaz', () {
      expect(
        () => createSettlement(
          status: SettlementStatus.approved,
          resolutionDate: DateTime.utc(2026, 12, 15),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Firestore donusumunde odeme bilgileri korunur', () {
      for (final status in SettlementStatus.values) {
        final original = createSettlement(
          status: status,
          resolutionDate: status == SettlementStatus.pending
              ? null
              : resolvedAt,
        );

        final restored = SettlementModel.fromMap(
          original.toMap(),
          id: original.id,
          houseId: original.houseId,
        );

        expect(restored.id, original.id);
        expect(restored.houseId, original.houseId);
        expect(restored.fromUserId, original.fromUserId);
        expect(restored.toUserId, original.toUserId);
        expect(restored.amountKurus, original.amountKurus);
        expect(restored.status, original.status);

        expect(restored.createdAt.isAtSameMomentAs(original.createdAt), isTrue);

        if (original.resolvedAt == null) {
          expect(restored.resolvedAt, isNull);
        } else {
          expect(
            restored.resolvedAt!.isAtSameMomentAs(original.resolvedAt!),
            isTrue,
          );
        }
      }
    });

    test('Gecersiz Firestore odeme durumu reddedilir', () {
      final settlement = createSettlement();

      final data = settlement.toMap();
      data['status'] = 'invalid';

      expect(
        () => SettlementModel.fromMap(
          data,
          id: settlement.id,
          houseId: settlement.houseId,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('Bulunamayan odeme belgesi reddedilir', () {
      expect(
        () => SettlementModel.fromDocumentData(
          documentId: 'missing001',
          houseId: 'house001',
          data: null,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/debt_calculator.dart';
import 'package:fridgemate/models/expense_model.dart';
import 'package:fridgemate/models/settlement_model.dart';

const houseId = 'house001';

const memberIds = ['userA', 'userB', 'userC'];

final createdAt = DateTime.utc(2026, 12, 16);
final resolvedAt = DateTime.utc(2026, 12, 17);

ExpenseModel createExpense() {
  return ExpenseModel(
    id: 'expense001',
    houseId: houseId,
    title: 'Ortak market harcamasi',
    category: ExpenseCategory.groceries,
    amountKurus: 180000,
    paidBy: 'userA',
    participantIds: memberIds,
    expenseDate: createdAt,
    createdBy: 'userA',
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

SettlementModel createSettlement({
  String id = 'settlement001',
  String settlementHouseId = houseId,
  String fromUserId = 'userB',
  String toUserId = 'userA',
  int amountKurus = 20000,
  SettlementStatus status = SettlementStatus.approved,
}) {
  return SettlementModel(
    id: id,
    houseId: settlementHouseId,
    fromUserId: fromUserId,
    toUserId: toUserId,
    amountKurus: amountKurus,
    status: status,
    createdAt: createdAt,
    resolvedAt: status == SettlementStatus.pending ? null : resolvedAt,
  );
}

DebtCalculationResult calculateResult(
  List<SettlementModel> settlements, {
  List<String> users = memberIds,
}) {
  return DebtCalculator.calculateWithSettlements(
    houseId: houseId,
    memberIds: users,
    expenses: [createExpense()],
    settlements: settlements,
  );
}

void main() {
  group('Onaylanan odemelerin borc hesaplamasi', () {
    test('Odeme yoksa mevcut bakiyeler korunur', () {
      final result = calculateResult([]);

      expect(result.balanceOf('userA'), 120000);
      expect(result.balanceOf('userB'), -60000);
      expect(result.balanceOf('userC'), -60000);

      expect(result.transfers.length, 2);
      expect(result.totalExpenseKurus, 180000);
    });

    test('Kismi odeme borc ve alacagi azaltir', () {
      final result = calculateResult([createSettlement(amountKurus: 20000)]);

      expect(result.balanceOf('userA'), 100000);
      expect(result.balanceOf('userB'), -40000);
      expect(result.balanceOf('userC'), -60000);

      expect(result.debtOf('userB'), 40000);
      expect(result.creditOf('userA'), 100000);

      expect(result.totalExpenseKurus, 180000);
      expect(result.paidAmounts['userA'], 180000);
      expect(result.shareAmounts['userB'], 60000);
    });

    test('Tam odeme ilgili borcu kapatir', () {
      final result = calculateResult([createSettlement(amountKurus: 60000)]);

      expect(result.balanceOf('userA'), 60000);
      expect(result.balanceOf('userB'), 0);
      expect(result.balanceOf('userC'), -60000);

      expect(result.transfers.length, 1);

      final transfer = result.transfers.single;

      expect(transfer.fromUserId, 'userC');
      expect(transfer.toUserId, 'userA');
      expect(transfer.amountKurus, 60000);
    });

    test('Bekleyen ve reddedilen odemeler bakiyeyi etkilemez', () {
      final result = calculateResult([
        createSettlement(id: 'pending001', status: SettlementStatus.pending),
        createSettlement(id: 'rejected001', status: SettlementStatus.rejected),
      ]);

      expect(result.balanceOf('userA'), 120000);
      expect(result.balanceOf('userB'), -60000);
      expect(result.balanceOf('userC'), -60000);
    });

    test('Tum borclar odendiginde bakiyeler dengelenir', () {
      final result = calculateResult([
        createSettlement(
          id: 'payment001',
          fromUserId: 'userB',
          amountKurus: 60000,
        ),
        createSettlement(
          id: 'payment002',
          fromUserId: 'userC',
          amountKurus: 60000,
        ),
      ]);

      expect(result.balanceOf('userA'), 0);
      expect(result.balanceOf('userB'), 0);
      expect(result.balanceOf('userC'), 0);

      expect(result.transfers, isEmpty);
      expect(result.totalExpenseKurus, 180000);
    });

    test('Fazla odeme yeni alacak olarak korunur', () {
      final result = calculateResult([
        createSettlement(
          id: 'payment001',
          fromUserId: 'userB',
          amountKurus: 70000,
        ),
        createSettlement(
          id: 'payment002',
          fromUserId: 'userC',
          amountKurus: 60000,
        ),
      ]);

      expect(result.balanceOf('userA'), -10000);
      expect(result.balanceOf('userB'), 10000);
      expect(result.balanceOf('userC'), 0);

      final transfer = result.transfers.single;

      expect(transfer.fromUserId, 'userA');
      expect(transfer.toUserId, 'userB');
      expect(transfer.amountKurus, 10000);
    });

    test('Ayni odeme iki kez hesaplanamaz', () {
      final settlement = createSettlement();

      expect(
        () => calculateResult([settlement, settlement]),
        throwsA(isA<FormatException>()),
      );
    });

    test('Baska eve ait odeme reddedilir', () {
      expect(
        () => calculateResult([
          createSettlement(settlementHouseId: 'otherHouse'),
        ]),
        throwsA(isA<FormatException>()),
      );
    });

    test('Hesaplama disindaki kullanicinin odemesi reddedilir', () {
      expect(
        () => calculateResult([createSettlement(fromUserId: 'unknownUser')]),
        throwsA(isA<FormatException>()),
      );
    });

    test('Eski uyelerin onaylanan odemeleri korunabilir', () {
      final result = calculateResult(
        [createSettlement(fromUserId: 'formerUser', amountKurus: 15000)],
        users: [...memberIds, 'formerUser'],
      );

      expect(result.balanceOf('formerUser'), 15000);
      expect(result.balanceOf('userA'), 105000);

      final totalBalance = result.balances.values.fold<int>(
        0,
        (total, balance) => total + balance,
      );

      expect(totalBalance, 0);
      expect(result.totalExpenseKurus, 180000);
    });
  });
}

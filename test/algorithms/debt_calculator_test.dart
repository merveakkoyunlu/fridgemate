import 'package:flutter_test/flutter_test.dart';

import 'package:fridgemate/algorithms/debt_calculator.dart';
import 'package:fridgemate/models/expense_model.dart';

const houseId = 'house001';
const memberIds = ['userA', 'userB', 'userC'];

ExpenseModel createExpense({
  String id = 'expense001',
  String expenseHouseId = houseId,
  int amountKurus = 90000,
  String paidBy = 'userA',
  List<String> participants = memberIds,
}) {
  final date = DateTime.utc(2026, 12, 16);

  return ExpenseModel(
    id: id,
    houseId: expenseHouseId,
    title: 'Ortak gider',
    category: ExpenseCategory.groceries,
    amountKurus: amountKurus,
    paidBy: paidBy,
    participantIds: participants,
    expenseDate: date,
    dueDate: date,
    createdBy: paidBy,
    createdAt: date,
    updatedAt: date,
  );
}

DebtCalculationResult calculate(List<ExpenseModel> expenses) {
  return DebtCalculator.calculate(
    houseId: houseId,
    memberIds: memberIds,
    expenses: expenses,
  );
}

void main() {
  group('Esit gider paylasimi testleri', () {
    test('Gider uc kisiye esit paylastirilir', () {
      final expense = createExpense();

      final shares = DebtCalculator.calculateShares(expense);

      expect(shares, {'userA': 30000, 'userB': 30000, 'userC': 30000});
    });

    test('Tam bolunemeyen kuruslar kaybolmaz', () {
      final expense = createExpense(amountKurus: 10000);

      final shares = DebtCalculator.calculateShares(expense);

      expect(shares, {'userA': 3334, 'userB': 3333, 'userC': 3333});

      expect(shares.values.fold<int>(0, (sum, value) => sum + value), 10000);
    });

    test('Bir kurusluk gider dogru paylastirilir', () {
      final expense = createExpense(amountKurus: 1);

      final shares = DebtCalculator.calculateShares(expense);

      expect(shares, {'userA': 1, 'userB': 0, 'userC': 0});
    });

    test('Tek katilimci giderin tamamini ustlenir', () {
      final expense = createExpense(participants: ['userA']);

      final shares = DebtCalculator.calculateShares(expense);

      expect(shares, {'userA': 90000});

      final result = calculate([expense]);

      expect(result.balanceOf('userA'), 0);
      expect(result.transfers, isEmpty);
    });

    test('Odeyen kisi katilimci olmak zorunda degildir', () {
      final expense = createExpense(participants: ['userB', 'userC']);

      final result = calculate([expense]);

      expect(result.balances, {
        'userA': 90000,
        'userB': -45000,
        'userC': -45000,
      });

      expect(result.transfers.length, 2);
    });
  });

  group('Net borc hesaplama testleri', () {
    test('Tek gider icin borc ve alacak dogru hesaplanir', () {
      final result = calculate([createExpense()]);

      expect(result.totalExpenseKurus, 90000);

      expect(result.paidAmounts, {'userA': 90000, 'userB': 0, 'userC': 0});

      expect(result.shareAmounts, {
        'userA': 30000,
        'userB': 30000,
        'userC': 30000,
      });

      expect(result.balances, {
        'userA': 60000,
        'userB': -30000,
        'userC': -30000,
      });

      expect(result.creditOf('userA'), 60000);
      expect(result.debtOf('userB'), 30000);
      expect(result.debtOf('userC'), 30000);
      expect(result.debtOf('userA'), 0);
      expect(result.creditOf('userB'), 0);
    });

    test('Birden fazla gider sadeleştirilir', () {
      final result = calculate([
        createExpense(id: 'expense001', amountKurus: 90000, paidBy: 'userA'),
        createExpense(id: 'expense002', amountKurus: 60000, paidBy: 'userB'),
        createExpense(id: 'expense003', amountKurus: 30000, paidBy: 'userC'),
      ]);

      expect(result.totalExpenseKurus, 180000);

      expect(result.balances, {'userA': 30000, 'userB': 0, 'userC': -30000});

      expect(result.transfers.length, 1);

      final transfer = result.transfers.single;

      expect(transfer.fromUserId, 'userC');
      expect(transfer.toUserId, 'userA');
      expect(transfer.amountKurus, 30000);
    });

    test('Farkli katilimcilara sahip giderler hesaplanir', () {
      final result = calculate([
        createExpense(),
        createExpense(
          id: 'expense002',
          amountKurus: 30000,
          paidBy: 'userB',
          participants: ['userB', 'userC'],
        ),
      ]);

      expect(result.balances, {
        'userA': 60000,
        'userB': -15000,
        'userC': -45000,
      });

      expect(result.transfers.length, 2);

      expect(result.transfers.first.fromUserId, 'userC');

      expect(result.transfers.first.amountKurus, 45000);

      expect(result.transfers.last.amountKurus, 15000);
    });

    test('Gider bulunmadiginda tum bakiyeler sifirdir', () {
      final result = calculate([]);

      expect(result.totalExpenseKurus, 0);

      expect(result.balances, {'userA': 0, 'userB': 0, 'userC': 0});

      expect(result.transfers, isEmpty);
    });

    test('Onerilen transferler tum net borclari kapatir', () {
      final result = calculate([
        createExpense(amountKurus: 10001),
        createExpense(id: 'expense002', amountKurus: 7003, paidBy: 'userB'),
      ]);

      final remaining = Map<String, int>.from(result.balances);

      for (final transfer in result.transfers) {
        expect(transfer.amountKurus, greaterThan(0));

        expect(transfer.fromUserId, isNot(transfer.toUserId));

        remaining[transfer.fromUserId] =
            remaining[transfer.fromUserId]! + transfer.amountKurus;

        remaining[transfer.toUserId] =
            remaining[transfer.toUserId]! - transfer.amountKurus;
      }

      expect(remaining.values.every((value) => value == 0), isTrue);

      expect(
        result.balances.values.fold<int>(0, (sum, value) => sum + value),
        0,
      );
    });
  });

  group('Veri tutarliligi testleri', () {
    test('Baska eve ait gider reddedilir', () {
      final expense = createExpense(expenseHouseId: 'house002');

      expect(() => calculate([expense]), throwsA(isA<FormatException>()));
    });

    test('Ev uyesi olmayan odeyen kisi reddedilir', () {
      final expense = createExpense(paidBy: 'outsider');

      expect(() => calculate([expense]), throwsA(isA<FormatException>()));
    });

    test('Ev uyesi olmayan katilimci reddedilir', () {
      final expense = createExpense(participants: ['userA', 'outsider']);

      expect(() => calculate([expense]), throwsA(isA<FormatException>()));
    });

    test('Ayni gider iki kez hesaplanamaz', () {
      final expense = createExpense();

      expect(
        () => calculate([expense, expense]),
        throwsA(isA<FormatException>()),
      );
    });

    test('Katilimci sirasi hesaplama sonucunu degistirmez', () {
      final first = createExpense(
        amountKurus: 10001,
        participants: ['userA', 'userB', 'userC'],
      );

      final second = createExpense(
        amountKurus: 10001,
        participants: ['userC', 'userA', 'userB'],
      );

      expect(
        DebtCalculator.calculateShares(first),
        DebtCalculator.calculateShares(second),
      );
    });

    test('Hesaplama sonuclari disaridan degistirilemez', () {
      final result = calculate([createExpense()]);

      expect(() => result.balances['userA'] = 0, throwsUnsupportedError);

      expect(() => result.transfers.clear(), throwsUnsupportedError);
    });
  });
}

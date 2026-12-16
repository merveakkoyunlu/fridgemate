import '../models/expense_model.dart';
import '../models/settlement_model.dart';

class DebtTransfer {
  final String fromUserId;
  final String toUserId;
  final int amountKurus;

  const DebtTransfer({
    required this.fromUserId,
    required this.toUserId,
    required this.amountKurus,
  });
}

class DebtCalculationResult {
  final int totalExpenseKurus;
  final Map<String, int> paidAmounts;
  final Map<String, int> shareAmounts;
  final Map<String, int> balances;
  final List<DebtTransfer> transfers;

  DebtCalculationResult({
    required this.totalExpenseKurus,
    required Map<String, int> paidAmounts,
    required Map<String, int> shareAmounts,
    required Map<String, int> balances,
    required List<DebtTransfer> transfers,
  }) : paidAmounts = Map<String, int>.unmodifiable(paidAmounts),
       shareAmounts = Map<String, int>.unmodifiable(shareAmounts),
       balances = Map<String, int>.unmodifiable(balances),
       transfers = List<DebtTransfer>.unmodifiable(transfers);

  int balanceOf(String userId) {
    return balances[userId] ?? 0;
  }

  int debtOf(String userId) {
    final balance = balanceOf(userId);

    return balance < 0 ? -balance : 0;
  }

  int creditOf(String userId) {
    final balance = balanceOf(userId);

    return balance > 0 ? balance : 0;
  }
}

class DebtCalculator {
  // Gider tutarını katılımcılara eşit olarak dağıtır.
  static Map<String, int> calculateShares(ExpenseModel expense) {
    final participants = expense.participantIds.toList()..sort();

    final participantCount = participants.length;

    final baseShare = expense.amountKurus ~/ participantCount;

    final remainder = expense.amountKurus % participantCount;

    final shares = <String, int>{};

    for (var index = 0; index < participantCount; index++) {
      final userId = participants[index];

      shares[userId] = baseShare + (index < remainder ? 1 : 0);
    }

    return Map<String, int>.unmodifiable(shares);
  }

  // Giderlerden kaynaklanan borç ve alacakları hesaplar.
  static DebtCalculationResult calculate({
    required String houseId,
    required Iterable<String> memberIds,
    required Iterable<ExpenseModel> expenses,
  }) {
    if (houseId.trim().isEmpty) {
      throw const FormatException('Ev kimliği boş olamaz.');
    }

    final uniqueMemberIds = <String>{};

    for (final memberId in memberIds) {
      if (memberId.trim().isEmpty) {
        throw const FormatException('Üye kimliği boş olamaz.');
      }

      uniqueMemberIds.add(memberId);
    }

    final sortedMemberIds = uniqueMemberIds.toList()..sort();

    final paidAmounts = <String, int>{
      for (final memberId in sortedMemberIds) memberId: 0,
    };

    final shareAmounts = <String, int>{
      for (final memberId in sortedMemberIds) memberId: 0,
    };

    final balances = <String, int>{
      for (final memberId in sortedMemberIds) memberId: 0,
    };

    final processedExpenseIds = <String>{};

    var totalExpenseKurus = 0;

    for (final expense in expenses) {
      if (expense.houseId != houseId) {
        throw const FormatException(
          'Başka bir eve ait gider hesaplamaya dahil edilemez.',
        );
      }

      if (!processedExpenseIds.add(expense.id)) {
        throw const FormatException(
          'Aynı gider birden fazla kez hesaplanamaz.',
        );
      }

      if (!uniqueMemberIds.contains(expense.paidBy)) {
        throw const FormatException(
          'Gideri ödeyen kişi hesaplama listesinde bulunamadı.',
        );
      }

      for (final participantId in expense.participantIds) {
        if (!uniqueMemberIds.contains(participantId)) {
          throw const FormatException(
            'Gider katılımcısı hesaplama listesinde bulunamadı.',
          );
        }
      }

      totalExpenseKurus += expense.amountKurus;

      paidAmounts[expense.paidBy] =
          paidAmounts[expense.paidBy]! + expense.amountKurus;

      final expenseShares = calculateShares(expense);

      for (final entry in expenseShares.entries) {
        shareAmounts[entry.key] = shareAmounts[entry.key]! + entry.value;
      }
    }

    // Pozitif bakiye alacağı, negatif bakiye borcu ifade eder.
    for (final memberId in sortedMemberIds) {
      balances[memberId] = paidAmounts[memberId]! - shareAmounts[memberId]!;
    }

    final totalBalance = balances.values.fold<int>(
      0,
      (total, balance) => total + balance,
    );

    if (totalBalance != 0) {
      throw const FormatException('Borç ve alacak toplamları dengeli değil.');
    }

    return DebtCalculationResult(
      totalExpenseKurus: totalExpenseKurus,
      paidAmounts: paidAmounts,
      shareAmounts: shareAmounts,
      balances: balances,
      transfers: _simplifyDebts(balances),
    );
  }

  // Onaylanan ödemeleri net bakiyelere dahil eder.
  static DebtCalculationResult calculateWithSettlements({
    required String houseId,
    required Iterable<String> memberIds,
    required Iterable<ExpenseModel> expenses,
    required Iterable<SettlementModel> settlements,
  }) {
    final baseResult = calculate(
      houseId: houseId,
      memberIds: memberIds,
      expenses: expenses,
    );

    final balances = Map<String, int>.of(baseResult.balances);

    final processedSettlementIds = <String>{};

    for (final settlement in settlements) {
      if (settlement.houseId != houseId) {
        throw const FormatException(
          'Başka bir eve ait ödeme hesaplamaya dahil edilemez.',
        );
      }

      if (!processedSettlementIds.add(settlement.id)) {
        throw const FormatException(
          'Aynı ödeme birden fazla kez hesaplanamaz.',
        );
      }

      // Bekleyen ve reddedilen ödemeler bakiyeyi etkilemez.
      if (!settlement.isApproved) {
        continue;
      }

      final fromUserId = settlement.fromUserId;
      final toUserId = settlement.toUserId;

      if (!balances.containsKey(fromUserId) ||
          !balances.containsKey(toUserId)) {
        throw const FormatException(
          'Ödeme yapan veya alan kişi hesaplama listesinde bulunamadı.',
        );
      }

      // Borçlu kişinin bakiyesini artırır.
      balances[fromUserId] = balances[fromUserId]! + settlement.amountKurus;

      // Alacaklı kişinin bakiyesini azaltır.
      balances[toUserId] = balances[toUserId]! - settlement.amountKurus;
    }

    final totalBalance = balances.values.fold<int>(
      0,
      (total, balance) => total + balance,
    );

    if (totalBalance != 0) {
      throw const FormatException('Borç ve alacak toplamları dengeli değil.');
    }

    return DebtCalculationResult(
      totalExpenseKurus: baseResult.totalExpenseKurus,
      paidAmounts: baseResult.paidAmounts,
      shareAmounts: baseResult.shareAmounts,
      balances: balances,
      transfers: _simplifyDebts(balances),
    );
  }

  // Karşılıklı borçları sadeleştirerek ödeme önerileri üretir.
  static List<DebtTransfer> _simplifyDebts(Map<String, int> balances) {
    final debtors = <_RemainingBalance>[];
    final creditors = <_RemainingBalance>[];

    for (final entry in balances.entries) {
      if (entry.value < 0) {
        debtors.add(_RemainingBalance(entry.key, -entry.value));
      } else if (entry.value > 0) {
        creditors.add(_RemainingBalance(entry.key, entry.value));
      }
    }

    int compareBalances(_RemainingBalance first, _RemainingBalance second) {
      final amountComparison = second.amount.compareTo(first.amount);

      if (amountComparison != 0) {
        return amountComparison;
      }

      return first.userId.compareTo(second.userId);
    }

    debtors.sort(compareBalances);
    creditors.sort(compareBalances);

    final transfers = <DebtTransfer>[];

    var debtorIndex = 0;
    var creditorIndex = 0;

    while (debtorIndex < debtors.length && creditorIndex < creditors.length) {
      final debtor = debtors[debtorIndex];
      final creditor = creditors[creditorIndex];

      final transferAmount = debtor.amount < creditor.amount
          ? debtor.amount
          : creditor.amount;

      if (transferAmount > 0) {
        transfers.add(
          DebtTransfer(
            fromUserId: debtor.userId,
            toUserId: creditor.userId,
            amountKurus: transferAmount,
          ),
        );

        debtor.amount -= transferAmount;
        creditor.amount -= transferAmount;
      }

      if (debtor.amount == 0) {
        debtorIndex++;
      }

      if (creditor.amount == 0) {
        creditorIndex++;
      }
    }

    return List<DebtTransfer>.unmodifiable(transfers);
  }
}

// Ödeme önerileri oluşturulurken kalan bakiyeyi tutar.
class _RemainingBalance {
  final String userId;
  int amount;

  _RemainingBalance(this.userId, this.amount);
}

import '../models/expense_model.dart';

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
  }) : paidAmounts = Map.unmodifiable(paidAmounts),
       shareAmounts = Map.unmodifiable(shareAmounts),
       balances = Map.unmodifiable(balances),
       transfers = List.unmodifiable(transfers);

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
  // Gideri katılımcılara kuruş kaybı olmadan paylaştırır.
  static Map<String, int> calculateShares(ExpenseModel expense) {
    final participants = expense.participantIds.toList()..sort();

    final baseShare = expense.amountKurus ~/ participants.length;

    final remainder = expense.amountKurus % participants.length;

    final shares = <String, int>{};

    for (var i = 0; i < participants.length; i++) {
      shares[participants[i]] = baseShare + (i < remainder ? 1 : 0);
    }

    return Map.unmodifiable(shares);
  }

  // Ev üyelerinin toplam gider ve net borç durumunu hesaplar.
  static DebtCalculationResult calculate({
    required String houseId,
    required Iterable<String> memberIds,
    required Iterable<ExpenseModel> expenses,
  }) {
    if (houseId.trim().isEmpty) {
      throw const FormatException('Ev kimliği boş olamaz.');
    }

    final members = memberIds.toSet().toList()..sort();

    if (members.any((id) => id.trim().isEmpty)) {
      throw const FormatException('Geçersiz ev üyesi kimliği.');
    }

    final paidAmounts = <String, int>{for (final id in members) id: 0};

    final shareAmounts = <String, int>{for (final id in members) id: 0};

    final expenseIds = <String>{};

    var totalExpenseKurus = 0;

    for (final expense in expenses) {
      if (expense.houseId != houseId) {
        throw const FormatException('Başka bir eve ait gider hesaplanamaz.');
      }

      if (!expenseIds.add(expense.id)) {
        throw const FormatException(
          'Aynı gider birden fazla kez hesaplanamaz.',
        );
      }

      if (!paidAmounts.containsKey(expense.paidBy)) {
        throw const FormatException('Gideri ödeyen kişi ev üyesi değil.');
      }

      for (final participant in expense.participantIds) {
        if (!shareAmounts.containsKey(participant)) {
          throw const FormatException('Gider katılımcısı ev üyesi değil.');
        }
      }

      totalExpenseKurus += expense.amountKurus;

      paidAmounts[expense.paidBy] =
          paidAmounts[expense.paidBy]! + expense.amountKurus;

      final shares = calculateShares(expense);

      for (final entry in shares.entries) {
        shareAmounts[entry.key] = shareAmounts[entry.key]! + entry.value;
      }
    }

    final balances = <String, int>{
      for (final id in members) id: paidAmounts[id]! - shareAmounts[id]!,
    };

    final transfers = _simplifyDebts(balances);

    return DebtCalculationResult(
      totalExpenseKurus: totalExpenseKurus,
      paidAmounts: paidAmounts,
      shareAmounts: shareAmounts,
      balances: balances,
      transfers: transfers,
    );
  }

  // Borçlular ve alacaklılar arasında ödeme önerileri üretir.
  static List<DebtTransfer> _simplifyDebts(Map<String, int> balances) {
    final creditors = balances.entries
        .where((entry) => entry.value > 0)
        .map((entry) => _RemainingBalance(entry.key, entry.value))
        .toList();

    final debtors = balances.entries
        .where((entry) => entry.value < 0)
        .map((entry) => _RemainingBalance(entry.key, -entry.value))
        .toList();

    int compareBalances(_RemainingBalance first, _RemainingBalance second) {
      final amountComparison = second.amount.compareTo(first.amount);

      if (amountComparison != 0) {
        return amountComparison;
      }

      return first.userId.compareTo(second.userId);
    }

    creditors.sort(compareBalances);
    debtors.sort(compareBalances);

    final transfers = <DebtTransfer>[];

    var creditorIndex = 0;
    var debtorIndex = 0;

    while (creditorIndex < creditors.length && debtorIndex < debtors.length) {
      final creditor = creditors[creditorIndex];
      final debtor = debtors[debtorIndex];

      final amount = debtor.amount < creditor.amount
          ? debtor.amount
          : creditor.amount;

      transfers.add(
        DebtTransfer(
          fromUserId: debtor.userId,
          toUserId: creditor.userId,
          amountKurus: amount,
        ),
      );

      debtor.amount -= amount;
      creditor.amount -= amount;

      if (debtor.amount == 0) {
        debtorIndex++;
      }

      if (creditor.amount == 0) {
        creditorIndex++;
      }
    }

    return transfers;
  }
}

class _RemainingBalance {
  final String userId;
  int amount;

  _RemainingBalance(this.userId, this.amount);
}

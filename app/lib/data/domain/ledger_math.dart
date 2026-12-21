/// Pure domain math for sales, collections, and outstanding balances (AGENTS.md §2).
class LedgerMath {
  LedgerMath._();

  /// Derives sale type: `creditAdded == 0 -> READY`, else `CREDIT`.
  static String deriveSaleType({
    required int totalAmount,
    required int advanceAmount,
  }) {
    if (advanceAmount < 0 || totalAmount < 0) {
      throw ArgumentError('Amounts must be non-negative');
    }
    if (advanceAmount > totalAmount) {
      throw ArgumentError(
        'Advance amount ($advanceAmount) cannot exceed sale total ($totalAmount)',
      );
    }
    final creditAdded = totalAmount - advanceAmount;
    return creditAdded == 0 ? 'READY' : 'CREDIT';
  }

  /// Computes net outstanding:
  /// `SUM(financed_amount) - SUM(collections WHERE status IN (PAYMENT, PARTIAL_PAYMENT))`.
  /// `CARRY_FORWARD` never reduces outstanding.
  static int computeOutstanding({
    required Iterable<int> financedAmounts,
    required Iterable<({String status, int amount})> collections,
  }) {
    final totalFinanced = financedAmounts.fold<int>(0, (s, v) => s + v);
    final totalCollected = collections.fold<int>(0, (s, c) {
      if (c.status == 'PAYMENT' || c.status == 'PARTIAL_PAYMENT') {
        return s + c.amount;
      }
      return s;
    });
    return totalFinanced - totalCollected;
  }

  /// Distributes [totalAmount] equally across [itemCaps] using water-filling
  /// so no item exceeds its cap and no remainder is silently dropped.
  static List<int> distributeEqually(int totalAmount, List<int> itemCaps) {
    final allocated = List<int>.filled(itemCaps.length, 0);
    int remaining = totalAmount;
    final active = <int>[
      for (int i = 0; i < itemCaps.length; i++)
        if (itemCaps[i] > 0) i,
    ];

    while (remaining > 0 && active.isNotEmpty) {
      final share = remaining ~/ active.length;
      int extra = remaining % active.length;
      int distributed = 0;
      final nextActive = <int>[];

      for (final idx in active) {
        final cap = itemCaps[idx] - allocated[idx];
        if (cap <= 0) continue;
        final desired = share + (extra > 0 ? 1 : 0);
        if (extra > 0) extra--;
        final take = desired < cap ? desired : cap;
        allocated[idx] += take;
        distributed += take;
        if (allocated[idx] < itemCaps[idx]) {
          nextActive.add(idx);
        }
      }

      if (distributed == 0) break;
      remaining -= distributed;
      active
        ..clear()
        ..addAll(nextActive);
    }

    return allocated;
  }
}

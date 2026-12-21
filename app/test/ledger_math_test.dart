import 'package:flutter_test/flutter_test.dart';
import 'package:legacy_notebook/core/utils/weekday_constants.dart';
import 'package:legacy_notebook/data/domain/ledger_math.dart';

void main() {
  group('LedgerMath.deriveSaleType', () {
    test('returns READY when advance equals total', () {
      expect(
        LedgerMath.deriveSaleType(totalAmount: 5000, advanceAmount: 5000),
        'READY',
      );
    });

    test('returns CREDIT when advance is less than total', () {
      expect(
        LedgerMath.deriveSaleType(totalAmount: 5000, advanceAmount: 1000),
        'CREDIT',
      );
    });

    test('throws ArgumentError when advance exceeds total', () {
      expect(
        () => LedgerMath.deriveSaleType(totalAmount: 5000, advanceAmount: 6000),
        throwsArgumentError,
      );
    });
  });

  group('LedgerMath.computeOutstanding', () {
    test('accumulates multiple credit sales and ignores CARRY_FORWARD', () {
      final outstanding = LedgerMath.computeOutstanding(
        financedAmounts: [4000, 3000],
        collections: [
          (status: 'PAYMENT', amount: 1500),
          (status: 'PARTIAL_PAYMENT', amount: 500),
          (status: 'CARRY_FORWARD', amount: 9999),
        ],
      );
      expect(outstanding, 5000);
    });
  });

  group('LedgerMath.distributeEqually', () {
    test('redistributes excess when an item hits its cap', () {
      final result = LedgerMath.distributeEqually(1000, [200, 600, 800]);
      expect(result, [200, 400, 400]);
      expect(result.fold<int>(0, (s, v) => s + v), 1000);
    });

    test('caps total distributed at sum of item caps', () {
      final result = LedgerMath.distributeEqually(1000, [100, 200]);
      expect(result, [100, 200]);
    });
  });

  group('WeekdayConstants', () {
    test('maps weekday IDs and names consistently', () {
      expect(WeekdayConstants.nameForId('w-1'), 'Monday');
      expect(WeekdayConstants.idForName('sunday'), 'w-7');
    });
  });
}

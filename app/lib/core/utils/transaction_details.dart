import 'formatters.dart';

/// Parsed metadata stored in `collections.reason` using `COLLECTION_TARGET:`.
class CollectionDetails {
  const CollectionDetails({required this.target, required this.note});

  final String target;
  final String note;

  factory CollectionDetails.parse(String? reason) {
    if (reason == null || !reason.startsWith('COLLECTION_TARGET:')) {
      return CollectionDetails(target: 'SALE', note: reason ?? '');
    }
    try {
      final query = reason.substring('COLLECTION_TARGET:'.length);
      final params = Uri.splitQueryString(query);
      return CollectionDetails(
        target: params['target'] ?? 'SALE',
        note: params['note'] ?? '',
      );
    } catch (_) {
      return CollectionDetails(target: 'SALE', note: reason);
    }
  }
}

/// Parsed metadata stored in `sales.remarks` using `LEND_DETAILS:`.
class LendDetails {
  const LendDetails({
    required this.principal,
    required this.charge,
    required this.note,
    this.chargeType,
    this.chargeVal,
  });

  final int principal;
  final int charge;
  final String note;
  final String? chargeType;
  final double? chargeVal;

  String get chargeLabel =>
      CreditChargeDetails.formatLabel(chargeType: chargeType, chargeVal: chargeVal);

  factory LendDetails.parse(String remarks) {
    if (!remarks.startsWith('LEND_DETAILS:')) {
      return LendDetails(principal: 0, charge: 0, note: remarks);
    }
    try {
      final query = remarks.substring('LEND_DETAILS:'.length);
      final params = Uri.splitQueryString(query);
      return LendDetails(
        principal: int.parse(params['principal'] ?? '0'),
        charge: int.parse(params['charge'] ?? '0'),
        note: params['note'] ?? '',
        chargeType: params['chargeType'],
        chargeVal: double.tryParse(params['chargeVal'] ?? ''),
      );
    } catch (_) {
      return LendDetails(principal: 0, charge: 0, note: remarks);
    }
  }

  String toSimpleInfo() {
    if (principal == 0 && charge == 0) return note;
    final notePart = note.isNotEmpty ? ' ($note)' : '';
    return 'Principal: ${rupees(principal)} + Charge: ${rupees(charge)}$notePart';
  }
}

/// Parsed metadata stored in regular `sales.remarks` using `[CREDIT_CHARGE:...]`.
class CreditChargeDetails {
  const CreditChargeDetails({
    required this.amount,
    required this.cleanNote,
    this.chargeType,
    this.chargeVal,
  });

  final int amount;
  final String cleanNote;
  final String? chargeType;
  final double? chargeVal;

  String get label =>
      formatLabel(chargeType: chargeType, chargeVal: chargeVal);

  static String formatLabel({String? chargeType, double? chargeVal}) {
    if (chargeType == 'RUPEE') {
      return 'Credit Charge (₹)';
    }
    if (chargeType == 'PERCENT' && chargeVal != null && chargeVal > 0) {
      final formatted = chargeVal == chargeVal.roundToDouble()
          ? chargeVal.toStringAsFixed(0)
          : chargeVal.toStringAsFixed(1);
      return 'Credit Charge ($formatted%)';
    }
    return 'Credit Charge';
  }

  static final RegExp _tagRegex = RegExp(r'\[CREDIT_CHARGE:([^\]]+)\]');

  factory CreditChargeDetails.parse(String? remarks) {
    if (remarks == null || remarks.isEmpty) {
      return const CreditChargeDetails(amount: 0, cleanNote: '');
    }
    final match = _tagRegex.firstMatch(remarks);
    if (match == null) {
      return CreditChargeDetails(amount: 0, cleanNote: remarks);
    }
    final query = match.group(1) ?? '';
    final clean = remarks.replaceAll(_tagRegex, '').trim();
    try {
      final params = Uri.splitQueryString(query);
      return CreditChargeDetails(
        amount: int.tryParse(params['amount'] ?? '0') ?? 0,
        cleanNote: clean,
        chargeType: params['type'],
        chargeVal: double.tryParse(params['val'] ?? ''),
      );
    } catch (_) {
      return CreditChargeDetails(amount: 0, cleanNote: clean);
    }
  }
}

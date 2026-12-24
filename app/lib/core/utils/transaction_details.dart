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
  });

  final int principal;
  final int charge;
  final String note;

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

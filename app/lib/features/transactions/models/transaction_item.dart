import '../../../data/models/customer.dart';
export '../../../core/utils/transaction_details.dart';

class TransactionItem {
  final String id;
  final String customerId;
  final String customerName;
  final Customer? customer;
  final DateTime date;
  final String type; // 'SALE' or 'COLLECTION'
  final String
      status; // 'READY', 'CREDIT', 'PAYMENT', 'PARTIAL_PAYMENT', 'CARRY_FORWARD', 'LEND', 'LEND_COLLECTION'
  final int amount;
  final String subtitle;
  final String remarks;

  TransactionItem({
    required this.id,
    required this.customerId,
    required this.customerName,
    this.customer,
    required this.date,
    required this.type,
    required this.status,
    required this.amount,
    required this.subtitle,
    required this.remarks,
  });
}

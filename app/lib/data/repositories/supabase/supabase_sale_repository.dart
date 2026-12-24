part of '../supabase_repositories.dart';

class SupabaseSaleRepository implements SaleRepository {
  final _client = Supabase.instance.client;

  @override
  Stream<List<Sale>> watchAllSales() {
    return _client.from('sales').stream(primaryKey: ['id']).order('sale_datetime').map(
      (list) => list.map((s) {
        final remarks = s['remarks'] as String?;
        final isLend = remarks != null && remarks.startsWith('LEND_DETAILS:');
        final saleType = isLend ? 'LEND' : s['sale_type'];
        return Sale.fromJson({
          'id': s['id'],
          'customerId': s['customer_id'],
          'saleDatetime': s['sale_datetime'],
          'saleType': saleType,
          'totalAmount': s['total_amount'],
          'advanceAmount': s['advance_amount'],
          'financedAmount': s['financed_amount'],
          'soldBy': s['sold_by'],
          'remarks': remarks,
        });
      }).toList()
    );
  }

  @override
  Future<List<Sale>> getAllSales() async {
    final maps = await _client
        .from('sales')
        .select()
        .order('sale_datetime', ascending: false)
        .limit(500);
    return maps.map((s) {
      final remarks = s['remarks'] as String?;
      final isLend = remarks != null && remarks.startsWith('LEND_DETAILS:');
      final saleType = isLend ? 'LEND' : s['sale_type'];

      return Sale.fromJson({
        'id': s['id'],
        'customerId': s['customer_id'],
        'saleDatetime': s['sale_datetime'],
        'saleType': saleType,
        'totalAmount': s['total_amount'],
        'advanceAmount': s['advance_amount'],
        'financedAmount': s['financed_amount'],
        'soldBy': s['sold_by'],
        'remarks': remarks,
      });
    }).toList();
  }

  @override
  Future<List<Sale>> getSalesByCustomer(String customerId) async {
    final maps = await _client
        .from('sales')
        .select()
        .eq('customer_id', customerId)
        .order('sale_datetime', ascending: false)
        .limit(200);
    return maps.map((s) {
      final remarks = s['remarks'] as String?;
      final isLend = remarks != null && remarks.startsWith('LEND_DETAILS:');
      final saleType = isLend ? 'LEND' : s['sale_type'];

      return Sale.fromJson({
        'id': s['id'],
        'customerId': s['customer_id'],
        'saleDatetime': s['sale_datetime'],
        'saleType': saleType,
        'totalAmount': s['total_amount'],
        'advanceAmount': s['advance_amount'],
        'financedAmount': s['financed_amount'],
        'soldBy': s['sold_by'],
        'remarks': remarks,
      });
    }).toList();
  }

  @override
  Future<void> saveSale({
    required String customerId,
    required List<Map<String, dynamic>> items,
    required int advanceAmount,
    required String soldBy,
    int discount = 0,
    int creditCharge = 0,
    String? remarks,
    DateTime? customDate,
    int? lendAmount,
    int appliedCredit = 0,
  }) async {
    await _trackWrite('sale_save', () async {
      await IdempotencyLock.instance.run('save_sale_$customerId', () async {
      final date = customDate ?? DateTime.now();

      int totalAmount = 0;
      if (lendAmount != null) {
        totalAmount = lendAmount;
      } else {
        for (final item in items) {
          totalAmount += (item['quantity'] as int) * (item['unitPrice'] as int);
        }
      }
      totalAmount = totalAmount - discount + creditCharge;

      // Business Rule 5: Enforce advance <= totalAmount before RPC call
      if (advanceAmount > totalAmount) {
        throw ArgumentError('Advance amount (₹$advanceAmount) cannot exceed sale total (₹$totalAmount)');
      }

      final custRes = await _client.from('customers').select('credit').eq('id', customerId).single();
      final currentCredit = custRes['credit'] as int? ?? 0;
      final int creditUsed = appliedCredit.clamp(0, currentCredit < totalAmount ? currentCredit : totalAmount);

      final finalAdvanceAmount = (advanceAmount + creditUsed).clamp(0, totalAmount);

      final int totalBaseAmount = items.fold<int>(
        0,
        (sum, i) => sum + ((i['quantity'] as int) * (i['unitPrice'] as int)),
      );
      final int netAdjustment = creditCharge - discount;

      int remainingAdvance = finalAdvanceAmount;
      int adjustmentRemaining = netAdjustment;
      final List<Map<String, dynamic>> rpcItems = [];

      for (int i = 0; i < items.length; i++) {
        final item = items[i];
        final productId = item['productId'] as String;
        final qty = item['quantity'] as int;
        final baseUnitPrice = item['unitPrice'] as int;
        final baseItemTotal = qty * baseUnitPrice;

        final int itemAdjustment = (i == items.length - 1)
            ? adjustmentRemaining
            : (totalBaseAmount > 0 ? ((baseItemTotal * netAdjustment) / totalBaseAmount).round() : 0);
        adjustmentRemaining -= itemAdjustment;

        final itemTotal = baseItemTotal + itemAdjustment;
        final unitPrice = qty > 0 ? (itemTotal / qty).round() : itemTotal;

        final customAlloc = item['allocatedAmount'] as int?;
        final itemCollected = customAlloc != null
            ? customAlloc.clamp(0, itemTotal)
            : (remainingAdvance >= itemTotal ? itemTotal : remainingAdvance);
        if (customAlloc == null) {
          remainingAdvance -= itemCollected;
        }

        rpcItems.add({
          'product_id': productId,
          'quantity': qty,
          'unit_price': unitPrice,
          'total_price': itemTotal,
          'status': item['status'] as String? ?? 'purchased',
          'collected_amount': itemCollected,
        });
      }

      await _client.rpc('record_sale', params: {
        'p_customer_id': customerId,
        'p_total_amount': totalAmount,
        'p_advance_amount': finalAdvanceAmount,
        'p_credit_used': creditUsed,
        'p_sold_by': soldBy,
        'p_remarks': creditUsed > 0
            ? '${remarks ?? ""}\n(Credit used: ₹$creditUsed)'.trim()
            : remarks,
        'p_items': rpcItems,
        'p_sale_datetime': date.toIso8601String(),
      });
      });
    });
  }

  @override
  Future<void> undoSale(String saleId) async {
    await _trackWrite('sale_undo', () async {
      int creditUsed = 0;
      final saleRow = await _client.from('sales').select('remarks').eq('id', saleId).maybeSingle();
      final remarks = saleRow?['remarks'] as String?;
      if (remarks != null) {
        final match = RegExp(r'\(Credit used: ₹(\d+)\)').firstMatch(remarks);
        if (match != null) {
          creditUsed = int.tryParse(match.group(1) ?? '0') ?? 0;
        }
      }
      await _client.rpc('undo_sale', params: {
        'p_sale_id': saleId,
        'p_credit_used': creditUsed,
      });
    });
  }

  @override
  Future<List<SaleItem>> getSaleItemsForCustomer(String customerId) async {
    final salesRes = await _client.from('sales').select('id').eq('customer_id', customerId);
    final salesList = salesRes as List;
    if (salesList.isEmpty) return [];

    final saleIds = salesList.map((s) => s['id'] as String).toList();
    final itemsRes = await _client.from('sale_items').select().inFilter('sale_id', saleIds);
    final itemsList = itemsRes as List;

    return itemsList.map((map) {
      final qty = (map['quantity'] as num?)?.toInt() ?? 1;
      final rawTotal = (map['total_price'] as num?)?.toInt() ?? 0;
      final rawUnit = (map['unit_price'] as num?)?.toInt() ?? (qty > 0 ? (rawTotal / qty).round() : rawTotal);

      return SaleItem.fromJson({
        'id': map['id'],
        'saleId': map['sale_id'],
        'productId': map['product_id'],
        'quantity': qty,
        'unitPrice': rawUnit,
        'totalPrice': rawTotal,
        'status': map['status'] ?? 'purchased',
        'collectedAmount': map['collected_amount'] ?? 0,
      });
    }).toList();
  }

  @override
  Future<void> returnProduct({
    required String saleItemId,
    required int collectedAmount,
    required String processedBy,
    required bool tallyOut,
    String? tallySaleItemId,
    String? tallyProductName,
    int? tallyAmount,
  }) async {
    await _trackWrite('sale_return_product', () async {
      await IdempotencyLock.instance.run('return_product_$saleItemId', () async {
        await _client.rpc('return_product', params: {
          'p_sale_item_id': saleItemId,
          'p_collected_amount': collectedAmount,
          'p_processed_by': processedBy,
          'p_tally_out': tallyOut,
          'p_tally_sale_item_id': tallySaleItemId,
          'p_tally_product_name': tallyProductName,
          'p_tally_amount': tallyAmount,
        });
      });
    });
  }

  @override
  Future<void> settleProduct(String saleItemId) async {
    await _trackWrite('sale_settle_product', () async {
      await IdempotencyLock.instance.run('settle_product_$saleItemId', () async {
        await _client.from('sale_items').update({'status': 'settled'}).eq('id', saleItemId);
      });
    });
  }
}


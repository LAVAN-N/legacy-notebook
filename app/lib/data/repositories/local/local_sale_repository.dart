part of '../local_sqlite_repositories.dart';

class LocalSqliteSaleRepository implements SaleRepository {
  @override
  Stream<List<Sale>> watchAllSales() {
    return watchQuery(tables: ['sales'], query: _getAllSales);
  }

  @override
  Future<List<Sale>> getAllSales() => _getAllSales();

  @override
  Future<List<Sale>> getSalesPage({int offset = 0, int limit = 100}) async {
    final all = await _getAllSales();
    return all.skip(offset).take(limit).toList();
  }

  @override
  Future<List<Sale>> getSalesByCustomer(String customerId) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'sales',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'sale_datetime ASC',
    );
    return maps.map((m) {
      final remarks = m['remarks'] as String?;
      final dbSaleType = m['sale_type'] as String;
      final isLend = remarks != null && remarks.startsWith('LEND_DETAILS:');
      return Sale(
        id: m['id'] as String,
        customerId: m['customer_id'] as String,
        saleDatetime: DateTime.parse(m['sale_datetime'] as String).toLocal(),
        saleType: isLend ? 'LEND' : dbSaleType,
        totalAmount: m['total_amount'] as int,
        advanceAmount: m['advance_amount'] as int,
        financedAmount: m['financed_amount'] as int,
        soldBy: m['sold_by'] as String,
        remarks: remarks,
        creditChargeType: m['credit_charge_type'] as String?,
        creditChargeValue: (m['credit_charge_value'] as num?)?.toDouble() ?? 0.0,
        creditChargeAmount: (m['credit_charge_amount'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

  Future<List<Sale>> _getAllSales() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('sales', orderBy: 'sale_datetime DESC');
    return maps.map((m) {
      final remarks = m['remarks'] as String?;
      final dbSaleType = m['sale_type'] as String;
      final isLend = remarks != null && remarks.startsWith('LEND_DETAILS:');
      return Sale(
        id: m['id'] as String,
        customerId: m['customer_id'] as String,
        saleDatetime: DateTime.parse(m['sale_datetime'] as String).toLocal(),
        saleType: isLend ? 'LEND' : dbSaleType,
        totalAmount: m['total_amount'] as int,
        advanceAmount: m['advance_amount'] as int,
        financedAmount: m['financed_amount'] as int,
        soldBy: m['sold_by'] as String,
        remarks: remarks,
        creditChargeType: m['credit_charge_type'] as String?,
        creditChargeValue: (m['credit_charge_value'] as num?)?.toDouble() ?? 0.0,
        creditChargeAmount: (m['credit_charge_amount'] as num?)?.toInt() ?? 0,
      );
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
    String? creditChargeType,
    double creditChargeValue = 0,
    String? remarks,
    DateTime? customDate,
    int? lendAmount,
    int appliedCredit = 0,
  }) async {
    await IdempotencyLock.instance.run('save_sale_$customerId', () async {
      final db = await DatabaseHelper.instance.database;
      final saleId = UuidUtils.generate();

      // Calculate totals
      int totalAmount = 0;
      if (lendAmount != null) {
        totalAmount = lendAmount;
      } else {
        for (var item in items) {
          final qty = item['quantity'] as int;
          final unitPrice = item['unitPrice'] as int;
          totalAmount += qty * unitPrice;
        }
      }
      totalAmount -= discount;
      totalAmount += creditCharge;

      // Business Rule 5: Enforce advance <= totalAmount
      if (advanceAmount > totalAmount) {
        throw ArgumentError('Advance amount (₹${advanceAmount / 100}) cannot exceed sale total (₹${totalAmount / 100})');
      }

      late String saleDate;
      late int creditUsed;
      late int finalAdvanceAmount;
      late String finalRemarks;
      final List<Map<String, dynamic>> rpcItems = [];

      await db.transaction((txn) async {
        final customerMaps = await txn.query('customers', where: 'id = ?', whereArgs: [customerId]);
        if (customerMaps.isEmpty) throw Exception('Customer not found');
        final int currentCredit = customerMaps.first['credit'] as int? ?? 0;

        creditUsed = appliedCredit.clamp(0, currentCredit < totalAmount ? currentCredit : totalAmount);

        if (creditUsed > 0) {
          await txn.update('customers', {
            'credit': currentCredit - creditUsed,
          }, where: 'id = ?', whereArgs: [customerId]);
        }

        finalAdvanceAmount = advanceAmount + creditUsed;
        final finalFinancedAmount = totalAmount - finalAdvanceAmount < 0 ? 0 : totalAmount - finalAdvanceAmount;
        final finalSaleType = lendAmount != null ? 'LEND' : ((finalFinancedAmount == 0) ? 'READY' : 'CREDIT');

        saleDate = (customDate ?? DateTime.now()).toUtc().toIso8601String();
        finalRemarks = creditUsed > 0
            ? '${remarks ?? ""}\n(Credit used: ₹$creditUsed)'.trim()
            : (remarks ?? '');

        // Save sale
        await txn.insert('sales', {
          'id': saleId,
          'customer_id': customerId,
          'sale_datetime': saleDate,
          'sale_type': finalSaleType,
          'total_amount': totalAmount,
          'advance_amount': finalAdvanceAmount,
          'financed_amount': finalFinancedAmount,
          'sold_by': soldBy,
          'remarks': finalRemarks.isEmpty ? null : finalRemarks,
          'credit_charge_type': creditCharge > 0 ? creditChargeType : null,
          'credit_charge_value': creditCharge > 0 ? creditChargeValue : 0.0,
          'credit_charge_amount': creditCharge,
        });

        // Save sale items and log inventory transactions
        final int totalBaseAmount = items.fold<int>(0, (sum, i) => sum + ((i['quantity'] as int) * (i['unitPrice'] as int)));
        final int netAdjustment = creditCharge - discount;

        int remainingAdvance = finalAdvanceAmount;
        int adjustmentRemaining = netAdjustment;
        for (int i = 0; i < items.length; i++) {
          final item = items[i];
          final productId = item['productId'] as String;
          final qty = item['quantity'] as int;
          final baseUnitPrice = item['unitPrice'] as int;
          final baseItemTotal = qty * baseUnitPrice;
          final itemId = UuidUtils.generate();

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

          await txn.insert('sale_items', {
            'id': itemId,
            'sale_id': saleId,
            'product_id': productId,
            'quantity': qty,
            'unit_price': unitPrice,
            'total_price': itemTotal,
            'collected_amount': itemCollected,
            'created_at': saleDate,
          });

          rpcItems.add({
            'product_id': productId,
            'quantity': qty,
            'unit_price': unitPrice,
            'total_price': itemTotal,
            'status': item['status'] as String? ?? 'purchased',
            'collected_amount': itemCollected,
          });

          // Rule 11: Transaction-driven inventory deduct
          await txn.insert('inventory_transactions', {
            'id': UuidUtils.generate(),
            'product_id': productId,
            'transaction_type': 'SALE',
            'quantity': qty,
            'reference_id': saleId,
            'remarks': 'Sale to customer',
            'created_by': soldBy,
            'created_at': saleDate,
          });
        }
      });

      await SyncOutboxService.instance.enqueue(
        entityType: 'sale',
        entityId: saleId,
        operation: 'rpc_record_sale',
        payload: {
          'p_customer_id': customerId,
          'p_total_amount': totalAmount,
          'p_advance_amount': finalAdvanceAmount,
          'p_credit_used': creditUsed,
          'p_sold_by': soldBy,
          'p_remarks': finalRemarks.isEmpty ? null : finalRemarks,
          'p_items': rpcItems,
          'p_sale_datetime': saleDate,
          'p_credit_charge_type': creditCharge > 0 ? creditChargeType : null,
          'p_credit_charge_value': creditCharge > 0 ? creditChargeValue : 0.0,
          'p_credit_charge_amount': creditCharge,
        },
        idempotencyKey: 'record_sale_$saleId',
      );

      TableBroadcaster.instance.notify('sales');
      TableBroadcaster.instance.notify('inventory_transactions');
    });
  }

  @override
  Future<void> undoSale(String saleId) async {
    final db = await DatabaseHelper.instance.database;
    int creditUsed = 0;
    await db.transaction((txn) async {
      final saleRows = await txn.query('sales', columns: ['customer_id', 'remarks'], where: 'id = ?', whereArgs: [saleId]);
      if (saleRows.isNotEmpty) {
        final customerId = saleRows.first['customer_id'] as String?;
        final remarks = saleRows.first['remarks'] as String?;
        if (customerId != null && remarks != null) {
          final match = RegExp(r'\(Credit used: ₹(\d+)\)').firstMatch(remarks);
          creditUsed = int.tryParse(match?.group(1) ?? '0') ?? 0;
          if (creditUsed > 0) {
            await txn.rawUpdate(
              'UPDATE customers SET credit = credit + ? WHERE id = ?',
              [creditUsed, customerId],
            );
          }
        }
      }
      await txn.delete('sales', where: 'id = ?', whereArgs: [saleId]);
      await txn.delete('inventory_transactions', where: 'reference_id = ?', whereArgs: [saleId]);
    });
    final cancelledPending = await SyncOutboxService.instance.cancelPendingByEntity(
      entityType: 'sale',
      entityId: saleId,
      operation: 'rpc_record_sale',
    );
    if (!cancelledPending) {
      await SyncOutboxService.instance.enqueue(
        entityType: 'sale',
        entityId: saleId,
        operation: 'rpc_undo_sale',
        payload: {
          'p_sale_id': saleId,
          'p_credit_used': creditUsed,
        },
        idempotencyKey: 'undo_sale_$saleId',
      );
    }
    TableBroadcaster.instance.notify('customers');
    TableBroadcaster.instance.notify('sales');
    TableBroadcaster.instance.notify('inventory_transactions');
  }

  @override
  Future<List<SaleItem>> getSaleItemsForCustomer(String customerId) async {
    final db = await DatabaseHelper.instance.database;
    final results = await db.rawQuery('''
      SELECT si.*
      FROM sale_items si
      INNER JOIN sales s ON si.sale_id = s.id
      WHERE s.customer_id = ?
    ''', [customerId]);

    return results.map((r) {
      final qty = (r['quantity'] as num?)?.toInt() ?? 1;
      final rawTotal = (r['total_price'] as num?)?.toInt() ?? 0;
      final rawUnit = (r['unit_price'] as num?)?.toInt() ?? (qty > 0 ? (rawTotal / qty).round() : rawTotal);

      return SaleItem.fromJson({
        'id': r['id'],
        'saleId': r['sale_id'],
        'productId': r['product_id'],
        'quantity': qty,
        'unitPrice': rawUnit,
        'totalPrice': rawTotal,
        'status': r['status'] ?? 'purchased',
        'collectedAmount': r['collected_amount'] ?? 0,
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
    await IdempotencyLock.instance.run('return_product_$saleItemId', () async {
      final db = await DatabaseHelper.instance.database;
      
      await db.transaction((txn) async {
        final itemMaps = await txn.query('sale_items', where: 'id = ?', whereArgs: [saleItemId]);
        if (itemMaps.isEmpty) throw Exception('Sale item not found');
        final r = itemMaps.first;
        final item = SaleItem.fromJson({
          'id': r['id'],
          'saleId': r['sale_id'],
          'productId': r['product_id'],
          'quantity': r['quantity'],
          'unitPrice': r['unit_price'],
          'totalPrice': r['total_price'],
          'status': r['status'] ?? 'purchased',
          'collectedAmount': r['collected_amount'] ?? 0,
        });
        
        final saleMaps = await txn.query('sales', where: 'id = ?', whereArgs: [item.saleId]);
        if (saleMaps.isEmpty) throw Exception('Parent sale not found');
        final saleMap = saleMaps.first;
        final customerId = saleMap['customer_id'] as String;
        final int totalAmount = saleMap['total_amount'] as int;
        final int financedAmount = saleMap['financed_amount'] as int;

        await txn.update('sale_items', {
          'status': 'returned',
        }, where: 'id = ?', whereArgs: [saleItemId]);

        int actualTallyAmount = 0;
        int creditRemainder = collectedAmount;

        if (tallyOut) {
          if (tallyAmount != null) {
            actualTallyAmount = tallyAmount;
          } else {
            final financedResult = await txn.rawQuery(
              'SELECT SUM(financed_amount) AS total FROM sales WHERE customer_id = ?',
              [customerId],
            );
            final collectionResult = await txn.rawQuery(
              'SELECT SUM(amount) AS total FROM collections WHERE customer_id = ? AND status IN (\'PAYMENT\', \'PARTIAL_PAYMENT\')',
              [customerId],
            );
            final totalFinanced = (financedResult.first['total'] as num?)?.toInt() ?? 0;
            final totalCollected = (collectionResult.first['total'] as num?)?.toInt() ?? 0;
            final outstanding = totalFinanced - totalCollected;

            final unpaidPortion = item.totalPrice - collectedAmount;
            final otherOutstanding = outstanding - unpaidPortion;
            final actualOtherOutstanding = otherOutstanding < 0 ? 0 : otherOutstanding;
            actualTallyAmount = collectedAmount < actualOtherOutstanding ? collectedAmount : actualOtherOutstanding;
          }
          creditRemainder = collectedAmount - actualTallyAmount;
        }

        final productMaps = await txn.query('products', where: 'id = ?', whereArgs: [item.productId]);
        final productName = productMaps.isNotEmpty ? productMaps.first['name'] as String : 'Product';

        if (actualTallyAmount > 0) {
          final reasonText = tallyProductName != null
              ? 'Return Tally Out: $productName applied to $tallyProductName'
              : 'Return Tally Out: $productName';
          
          final Map<String, int> allocationMap = {};
          if (tallySaleItemId != null) {
            allocationMap[tallySaleItemId] = actualTallyAmount;
          }

          final finalReason = reasonText + (tallySaleItemId != null ? '&allocations=${jsonEncode(allocationMap)}' : '');

          await txn.insert('collections', {
            'id': UuidUtils.generate(),
            'customer_id': customerId,
            'visit_datetime': DateTime.now().toUtc().toIso8601String(),
            'status': 'PAYMENT',
            'amount': actualTallyAmount.toDouble(),
            'reason': finalReason,
            'collected_by': processedBy,
          });

          if (tallySaleItemId != null) {
            await txn.rawUpdate(
              'UPDATE sale_items SET collected_amount = collected_amount + ? WHERE id = ?',
              [actualTallyAmount, tallySaleItemId],
            );
          }
        }

        if (creditRemainder > 0) {
          final customerMaps = await txn.query('customers', where: 'id = ?', whereArgs: [customerId]);
          if (customerMaps.isEmpty) throw Exception('Customer not found');
          final int currentCredit = customerMaps.first['credit'] as int? ?? 0;
          await txn.update('customers', {
            'credit': currentCredit + creditRemainder,
          }, where: 'id = ?', whereArgs: [customerId]);
        }

        await txn.insert('inventory_transactions', {
          'id': UuidUtils.generate(),
          'product_id': item.productId,
          'transaction_type': 'ADJUSTMENT',
          'quantity': item.quantity,
          'reference_id': saleItemId,
          'remarks': 'Customer product return',
          'created_by': processedBy,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });

        final unpaidPortion = (item.totalPrice - collectedAmount).clamp(0, item.totalPrice);
        final financedReduction = unpaidPortion;

        final newTotalAmount = totalAmount - unpaidPortion < 0 ? 0 : totalAmount - unpaidPortion;
        final newFinancedAmount = financedAmount - financedReduction < 0 ? 0 : financedAmount - financedReduction;

        await txn.update('sales', {
          'total_amount': newTotalAmount,
          'financed_amount': newFinancedAmount,
        }, where: 'id = ?', whereArgs: [item.saleId]);
      });

      await SyncOutboxService.instance.enqueue(
        entityType: 'sale',
        entityId: saleItemId,
        operation: 'rpc_return_product',
        payload: {
          'p_sale_item_id': saleItemId,
          'p_collected_amount': collectedAmount,
          'p_processed_by': processedBy,
          'p_tally_out': tallyOut,
          'p_tally_sale_item_id': tallySaleItemId,
          'p_tally_product_name': tallyProductName,
          'p_tally_amount': tallyAmount,
        },
        idempotencyKey: 'return_product_$saleItemId',
      );

      TableBroadcaster.instance.notify('sales');
      TableBroadcaster.instance.notify('sale_items');
      TableBroadcaster.instance.notify('customers');
      TableBroadcaster.instance.notify('collections');
      TableBroadcaster.instance.notify('inventory_transactions');
    });
  }

  @override
  Future<void> settleProduct(String saleItemId) async {
    await IdempotencyLock.instance.run('settle_product_$saleItemId', () async {
      final db = await DatabaseHelper.instance.database;
      await db.update('sale_items', {
        'status': 'settled',
      }, where: 'id = ?', whereArgs: [saleItemId]);
      
      TableBroadcaster.instance.notify('sale_items');
      TableBroadcaster.instance.notify('sales');
    });
  }
}

// ─── ProductRepository ───────────────────────────────────────


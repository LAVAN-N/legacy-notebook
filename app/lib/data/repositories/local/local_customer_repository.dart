part of '../local_sqlite_repositories.dart';

class LocalSqliteCustomerRepository implements CustomerRepository {
  static Location? _parseLocation(dynamic lat, dynamic lng, dynamic locationUrl) {
    if (lat != null && lng != null) {
      final parsedLat = (lat is num) ? lat.toDouble() : double.tryParse(lat.toString());
      final parsedLng = (lng is num) ? lng.toDouble() : double.tryParse(lng.toString());
      if (parsedLat != null && parsedLng != null) {
        return Location(lat: parsedLat, lng: parsedLng);
      }
    }
    if (locationUrl is String && locationUrl.isNotEmpty) {
      try {
        final uri = Uri.parse(locationUrl);
        final q = uri.queryParameters['q'];
        if (q != null) {
          final parts = q.split(',');
          if (parts.length >= 2) {
            final parsedLat = double.tryParse(parts[0].trim());
            final parsedLng = double.tryParse(parts[1].trim());
            if (parsedLat != null && parsedLng != null) {
              return Location(lat: parsedLat, lng: parsedLng);
            }
          }
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Stream<List<Customer>> watchAllCustomers() {
    return watchQuery(
      tables: ['customers'],
      query: getAllCustomers,
    );
  }

  @override
  Future<List<Customer>> getCustomersPage({int offset = 0, int limit = 100}) async {
    final all = await getAllCustomers();
    return all.skip(offset).take(limit).toList();
  }

  @override
  Future<List<Customer>> getAllCustomers() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('customers', orderBy: 'id ASC');
    final List<Customer> results = [];

    for (final map in maps) {
      final List<dynamic> nomineeList = map['nominees'] != null
          ? jsonDecode(map['nominees'] as String) as List<dynamic>
          : [];
      final nominees = nomineeList
          .map((item) => Nominee.fromJson(item as Map<String, dynamic>))
          .toList();

      final List<dynamic> proofList = map['id_proofs'] != null
          ? jsonDecode(map['id_proofs'] as String) as List<dynamic>
          : [];
      final idProofs = proofList
          .map((item) => IdProof.fromJsonCustom(item as Map<String, dynamic>))
          .toList();

      results.add(Customer(
        id: map['id'] as String,
        customerCode: map['customer_code'] as String,
        name: map['name'] as String,
        phone: map['phone'] as String,
        alternatePhone: map['alternate_phone'] as String?,
        address: map['address'] as String,
        landmark: map['landmark'] as String?,
        profileUrl: map['profile_url'] as String?,
        locationUrl: map['location_url'] as String?,
        location: _parseLocation(map['latitude'], map['longitude'], map['location_url']),
        nominees: nominees,
        idProofs: idProofs,
        weekdayId: map['weekday_id'] as String,
        placeId: map['place_id'] as String,
        areaId: map['area_id'] as String,
        status: map['status'] as String,
        dob: map['dob'] as String?,
        occupation: map['occupation'] as String?,
        residenceType: map['residence_type'] as String?,
        yearsAtAddress: map['years_at_address'] as int?,
        placePhotos: map['place_photos'] != null
            ? List<String>.from(jsonDecode(map['place_photos'] as String) as List)
            : const [],
        notes: map['notes'] as String?,
        credit: map['credit'] as int? ?? 0,
      ));
    }
    return results;
  }

  @override
  Stream<List<Customer>> watchCustomersByArea(String areaId) {
    return watchQuery(
      tables: ['customers'],
      query: () => getCustomersByArea(areaId),
    );
  }

  @override
  Future<List<Customer>> getCustomersByArea(String areaId) async {
    final all = await getAllCustomers();
    return all.where((c) => c.areaId == areaId).toList();
  }

  @override
  Future<Customer?> getCustomerById(String id) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('customers', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;

    final map = maps.first;
    final List<dynamic> nomineeList = map['nominees'] != null
        ? jsonDecode(map['nominees'] as String) as List<dynamic>
        : [];
    final nominees = nomineeList
        .map((item) => Nominee.fromJson(item as Map<String, dynamic>))
        .toList();

    final List<dynamic> proofList = map['id_proofs'] != null
        ? jsonDecode(map['id_proofs'] as String) as List<dynamic>
        : [];
    final idProofs = proofList
        .map((item) => IdProof.fromJsonCustom(item as Map<String, dynamic>))
        .toList();

    return Customer(
      id: id,
      customerCode: map['customer_code'] as String,
      name: map['name'] as String,
      phone: map['phone'] as String,
      alternatePhone: map['alternate_phone'] as String?,
      address: map['address'] as String,
      landmark: map['landmark'] as String?,
      profileUrl: map['profile_url'] as String?,
      locationUrl: map['location_url'] as String?,
      location: map['latitude'] != null && map['longitude'] != null
          ? Location(lat: map['latitude'] as double, lng: map['longitude'] as double)
          : null,
      nominees: nominees,
      idProofs: idProofs,
      weekdayId: map['weekday_id'] as String,
      placeId: map['place_id'] as String,
      areaId: map['area_id'] as String,
      status: map['status'] as String,
      dob: map['dob'] as String?,
      occupation: map['occupation'] as String?,
      residenceType: map['residence_type'] as String?,
      yearsAtAddress: map['years_at_address'] as int?,
      placePhotos: map['place_photos'] != null
          ? List<String>.from(jsonDecode(map['place_photos'] as String) as List)
          : const [],
      notes: map['notes'] as String?,
      credit: map['credit'] as int? ?? 0,
    );
  }

  @override
  Stream<Customer?> watchCustomerById(String id) {
    return watchQuery(
      tables: ['customers'],
      query: () => getCustomerById(id),
    );
  }

  @override
  Stream<Outstanding> watchCustomerOutstanding(String customerId, {bool skipInitialFetch = false}) {
    return watchQuery(
      tables: ['sales', 'collections'],
      query: () => getCustomerOutstanding(customerId),
    );
  }

  @override
  Future<Outstanding> getCustomerOutstanding(String customerId) async {
    final db = await DatabaseHelper.instance.database;

    final saleResult = await db.rawQuery(
      'SELECT SUM(financed_amount) AS total FROM sales WHERE customer_id = ?',
      [customerId],
    );
    final collectionResult = await db.rawQuery(
      'SELECT SUM(amount) AS total FROM collections WHERE customer_id = ? AND status IN (\'PAYMENT\', \'PARTIAL_PAYMENT\')',
      [customerId],
    );

    final lendSaleResult = await db.rawQuery(
      'SELECT SUM(financed_amount) AS total FROM sales WHERE customer_id = ? AND (sale_type = \'LEND\' OR remarks LIKE \'LEND_DETAILS:%\')',
      [customerId],
    );
    final saleSaleResult = await db.rawQuery(
      'SELECT SUM(financed_amount) AS total FROM sales WHERE customer_id = ? AND sale_type != \'LEND\' AND (remarks IS NULL OR remarks NOT LIKE \'LEND_DETAILS:%\')',
      [customerId],
    );

    final lendCollectionResult = await db.rawQuery(
      'SELECT SUM(amount) AS total FROM collections WHERE customer_id = ? AND status IN (\'PAYMENT\', \'PARTIAL_PAYMENT\') AND reason LIKE \'COLLECTION_TARGET:target=LEND%\'',
      [customerId],
    );
    final saleCollectionResult = await db.rawQuery(
      'SELECT SUM(amount) AS total FROM collections WHERE customer_id = ? AND status IN (\'PAYMENT\', \'PARTIAL_PAYMENT\') AND (reason IS NULL OR reason NOT LIKE \'COLLECTION_TARGET:target=LEND%\')',
      [customerId],
    );

    int sumFrom(List<Map<String, Object?>> rows) {
      if (rows.isEmpty) return 0;
      return (rows.first['total'] as num?)?.toInt() ?? 0;
    }

    final totalFinanced = sumFrom(saleResult);
    final totalCollected = sumFrom(collectionResult);

    final totalLendFinanced = sumFrom(lendSaleResult);
    final totalSaleFinanced = sumFrom(saleSaleResult);

    final totalLendCollected = sumFrom(lendCollectionResult);
    final totalSaleCollected = sumFrom(saleCollectionResult);

    return Outstanding(
      customerId: customerId,
      totalFinanced: totalFinanced,
      totalCollected: totalCollected,
      outstandingAmount: totalFinanced - totalCollected,
      totalLendFinanced: totalLendFinanced,
      totalLendCollected: totalLendCollected,
      totalSaleFinanced: totalSaleFinanced,
      totalSaleCollected: totalSaleCollected,
    );
  }

  @override
  Stream<List<Activity>> watchCustomerTimeline(String customerId, {bool skipInitialFetch = false}) {
    return watchQuery(
      tables: ['sales', 'collections', 'sale_items', 'products'],
      query: () => getCustomerTimeline(customerId),
    );
  }

  @override
  Future<List<Activity>> getCustomerTimeline(String customerId) async {
    final db = await DatabaseHelper.instance.database;
    final List<Activity> activities = [];

    // Query collections
    final collectionMaps = await db.query(
      'collections',
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );

    for (final col in collectionMaps) {
      final id = col['id'] as String;
      final at = DateTime.parse(col['visit_datetime'] as String).toLocal();
      final status = col['status'] as String;
      final amount = (col['amount'] as num?)?.toInt() ?? 0;
      final reason = col['reason'] as String?;
      final collectedBy = col['collected_by'] as String;

      if (status == 'PAYMENT') {
        activities.add(Activity.payment(
          id: id,
          at: at,
          amount: amount,
          note: reason,
          collectorName: collectedBy,
        ));
      } else if (status == 'PARTIAL_PAYMENT') {
        activities.add(Activity.partialPayment(
          id: id,
          at: at,
          amount: amount,
          note: reason ?? '',
          collectorName: collectedBy,
        ));
      } else if (status == 'CARRY_FORWARD') {
        activities.add(Activity.carryForward(
          id: id,
          at: at,
          note: reason ?? '',
          collectorName: collectedBy,
        ));
      }
    }

    // Query sales
    final saleMaps = await db.query(
      'sales',
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );

    for (final sale in saleMaps) {
      final id = sale['id'] as String;
      final at = DateTime.parse(sale['sale_datetime'] as String).toLocal();
      final remarks = sale['remarks'] as String?;
      final dbSaleType = sale['sale_type'] as String;
      final isLend = remarks != null && remarks.startsWith('LEND_DETAILS:');
      final saleType = isLend ? 'LEND' : dbSaleType;
      final total = sale['total_amount'] as int;
      final advance = sale['advance_amount'] as int;
      final creditAdded = sale['financed_amount'] as int;
      final soldBy = sale['sold_by'] as String;

      // Query sale items left join products to get the product name
      final itemMaps = await db.rawQuery('''
        SELECT si.quantity, si.unit_price, si.status, p.name AS product_name
        FROM sale_items si
        JOIN products p ON p.id = si.product_id
        WHERE si.sale_id = ?
      ''', [id]);

      final items = itemMaps.map((it) => SaleItemDetail(
        productName: it['product_name'] as String,
        quantity: it['quantity'] as int,
        unitPrice: it['unit_price'] as int,
        status: it['status'] as String? ?? 'purchased',
      )).toList();

      activities.add(Activity.sale(
        id: id,
        at: at,
        items: items,
        total: total,
        advance: advance,
        creditAdded: creditAdded,
        saleType: saleType,
        collectorName: soldBy,
        note: remarks,
      ));
    }

    // Unified customer timeline sorted by at DESC
    activities.sort((a, b) => b.at.compareTo(a.at));
    return activities;
  }

  @override
  Future<void> updateCustomerProfile(String id, {String? phone, String? profileUrl, String? locationUrl}) async {
    final db = await DatabaseHelper.instance.database;
    final Map<String, dynamic> updates = {};
    if (phone != null) updates['phone'] = phone;
    if (profileUrl != null) updates['profile_url'] = profileUrl;
    if (locationUrl != null) updates['location_url'] = locationUrl;

    if (updates.isNotEmpty) {
      await db.update('customers', updates, where: 'id = ?', whereArgs: [id]);
      TableBroadcaster.instance.notify('customers');
    }
  }

  @override
  Future<void> addNominee(String customerId, String name, String phone, String relation) async {
    final customer = await getCustomerById(customerId);
    if (customer != null) {
      final newNominee = Nominee(
        id: 'nom_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        phone: phone,
        relation: relation,
      );
      final updated = customer.copyWith(
        nominees: [...customer.nominees, newNominee],
      );
      await updateCustomer(updated);
    }
  }

  @override
  Future<void> addProofImage(String customerId, String proofType, String imageUrl) async {
    final customer = await getCustomerById(customerId);
    if (customer != null) {
      final newProof = IdProof(
        id: 'prf_${DateTime.now().millisecondsSinceEpoch}',
        type: proofType,
        proofUrl: imageUrl,
        document: IdProofDocument(
          filename: 'proof',
          mimeType: 'image/jpeg',
          sizeBytes: 0,
          localUri: imageUrl,
        ),
      );
      final updated = customer.copyWith(
        idProofs: [...customer.idProofs, newProof],
      );
      await updateCustomer(updated);
    }
  }

  @override
  Future<Customer> addCustomer({
    required String name,
    required String phone,
    required String address,
    required String weekdayId,
    required String placeId,
    required String areaId,
    String? alternatePhone,
    String? landmark,
    String? notes,
    String? dob,
    String? occupation,
    String? residenceType,
    int? yearsAtAddress,
    List<String>? placePhotos,
    int openingBalance = 0,
    List<Nominee>? nominees,
    List<IdProof>? idProofs,
    Location? location,
    String? profileUrl,
  }) async {
    final result = await IdempotencyLock.instance.run('add_customer_${phone}_$name', () async {
      final db = await DatabaseHelper.instance.database;
      final idResult = await db.rawQuery("SELECT id FROM customers WHERE id LIKE 'CU-%'");
      int maxId = 0;
      for (final row in idResult) {
        final rawId = row['id']?.toString() ?? '';
        final numPart = rawId.replaceAll('CU-', '');
        final parsed = int.tryParse(numPart);
        if (parsed != null && parsed > maxId) {
          maxId = parsed;
        }
      }
      final nextIdNum = maxId + 1;
      final customerId = 'CU-${nextIdNum.toString().padLeft(3, '0')}';

      final wCode = weekdayId.replaceAll('w-', 'W').toUpperCase();
      final pCode = placeId.replaceAll('p-', 'P').toUpperCase();
      final aCode = areaId.replaceAll('a-', 'A').toUpperCase();
      final paddedId = nextIdNum.toString().padLeft(3, '0');
      final customerCode = '$wCode-$pCode-$aCode-$paddedId';

      final customerMap = {
        'id': customerId,
        'customer_code': customerCode,
        'name': name,
        'phone': phone,
        'alternate_phone': alternatePhone,
        'address': address,
        'landmark': landmark,
        'profile_url': profileUrl,
        'location_url': location != null ? 'https://maps.google.com/?q=${location.lat},${location.lng}' : null,
        'latitude': location?.lat,
        'longitude': location?.lng,
        'weekday_id': weekdayId,
        'place_id': placeId,
        'area_id': areaId,
        'status': 'ACTIVE',
        'dob': dob,
        'occupation': occupation,
        'residence_type': residenceType,
        'years_at_address': yearsAtAddress,
        'place_photos': jsonEncode(placePhotos ?? const []),
        'notes': notes,
        'created_by': 'collector_local',
        'nominees': jsonEncode((nominees ?? []).map((n) => n.toJson()).toList()),
        'id_proofs': jsonEncode((idProofs ?? []).map((p) => p.toJson()).toList()),
      };

      await db.transaction((txn) async {
        await txn.insert('customers', customerMap);

        // Handle opening balance as initial credit sale
        if (openingBalance > 0) {
          final saleId = 'sale_ob_$customerId';
          await txn.insert('sales', {
            'id': saleId,
            'customer_id': customerId,
            'sale_datetime': DateTime.now().toIso8601String(),
            'sale_type': 'CREDIT',
            'total_amount': openingBalance,
            'advance_amount': 0,
            'financed_amount': openingBalance,
            'sold_by': 'system',
            'remarks': 'Opening balance',
          });
        }
      });

      await SyncOutboxService.instance.enqueue(
        entityType: 'customer',
        entityId: customerId,
        operation: 'upsert',
        payload: {
          'id': customerId,
          'customer_code': customerCode,
          'name': name,
          'phone': phone,
          'alternate_phone': alternatePhone,
          'address': address,
          'landmark': landmark,
          'profile_url': profileUrl,
          'location_url': location != null ? 'https://maps.google.com/?q=${location.lat},${location.lng}' : null,
          'latitude': location?.lat,
          'longitude': location?.lng,
          'weekday_id': weekdayId,
          'place_id': placeId,
          'area_id': areaId,
          'status': 'ACTIVE',
          'residence_type': residenceType,
          'years_at_address': yearsAtAddress,
          'place_photos': placePhotos ?? const [],
          'notes': notes,
          'created_by': 'collector_local',
        },
        idempotencyKey: 'upsert_customer_$customerId',
      );

      if (openingBalance > 0) {
        final saleId = 'sale_ob_$customerId';
        await SyncOutboxService.instance.enqueue(
          entityType: 'sale',
          entityId: saleId,
          operation: 'upsert',
          payload: {
            'id': saleId,
            'customer_id': customerId,
            'sale_datetime': DateTime.now().toIso8601String(),
            'sale_type': 'CREDIT',
            'total_amount': openingBalance,
            'advance_amount': 0,
            'financed_amount': openingBalance,
            'sold_by': 'system',
            'remarks': 'Opening balance',
          },
          idempotencyKey: 'upsert_sale_ob_$customerId',
        );
      }

      TableBroadcaster.instance.notify('customers');
      TableBroadcaster.instance.notify('sales');

      final created = await getCustomerById(customerId);
      return created!;
    });
    if (result != null) return result;
    final all = await getAllCustomers();
    return all.firstWhere((c) => c.phone == phone && c.name == name);
  }

  @override
  Future<void> updateCustomer(Customer customer) async {
    final db = await DatabaseHelper.instance.database;
    await db.update('customers', {
      'name': customer.name,
      'phone': customer.phone,
      'alternate_phone': customer.alternatePhone,
      'address': customer.address,
      'landmark': customer.landmark,
      'profile_url': customer.profileUrl,
      'location_url': customer.locationUrl ?? (customer.location != null ? 'https://maps.google.com/?q=${customer.location!.lat},${customer.location!.lng}' : null),
      'latitude': customer.location?.lat,
      'longitude': customer.location?.lng,
      'weekday_id': customer.weekdayId,
      'place_id': customer.placeId,
      'area_id': customer.areaId,
      'status': customer.status,
      'dob': customer.dob,
      'occupation': customer.occupation,
      'residence_type': customer.residenceType,
      'years_at_address': customer.yearsAtAddress,
      'place_photos': jsonEncode(customer.placePhotos),
      'notes': customer.notes,
      'credit': customer.credit,
      'nominees': jsonEncode(customer.nominees.map((n) => n.toJson()).toList()),
      'id_proofs': jsonEncode(customer.idProofs.map((p) => p.toJson()).toList()),
    }, where: 'id = ?', whereArgs: [customer.id]);

    await SyncOutboxService.instance.enqueue(
      entityType: 'customer',
      entityId: customer.id,
      operation: 'upsert',
      payload: {
        'id': customer.id,
        'customer_code': customer.customerCode,
        'name': customer.name,
        'phone': customer.phone,
        'alternate_phone': customer.alternatePhone,
        'address': customer.address,
        'landmark': customer.landmark,
        'profile_url': customer.profileUrl,
        'location_url': customer.locationUrl ?? (customer.location != null ? 'https://maps.google.com/?q=${customer.location!.lat},${customer.location!.lng}' : null),
        'latitude': customer.location?.lat,
        'longitude': customer.location?.lng,
        'weekday_id': customer.weekdayId,
        'place_id': customer.placeId,
        'area_id': customer.areaId,
        'status': customer.status,
        'residence_type': customer.residenceType,
        'years_at_address': customer.yearsAtAddress,
        'place_photos': customer.placePhotos,
        'notes': customer.notes,
        'credit': customer.credit,
        'created_by': 'collector_local',
      },
      idempotencyKey: 'upsert_customer_${customer.id}_${DateTime.now().millisecondsSinceEpoch}',
    );

    TableBroadcaster.instance.notify('customers');
  }

  @override
  Future<void> undoCustomer(String customerId) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      await txn.delete('customers', where: 'id = ?', whereArgs: [customerId]);
      await txn.delete('sales', where: 'customer_id = ? AND remarks = ?', whereArgs: [customerId, 'Opening balance']);
    });

    final cancelledPending = await SyncOutboxService.instance.cancelPendingByEntity(
      entityType: 'customer',
      entityId: customerId,
      operation: 'upsert',
    );
    await SyncOutboxService.instance.cancelPendingByEntity(
      entityType: 'sale',
      entityId: 'sale_ob_$customerId',
      operation: 'upsert',
    );
    if (!cancelledPending) {
      await SyncOutboxService.instance.enqueue(
        entityType: 'customer',
        entityId: customerId,
        operation: 'delete',
        payload: {'id': customerId},
        idempotencyKey: 'delete_customer_$customerId',
      );
    }

    TableBroadcaster.instance.notify('customers');
    TableBroadcaster.instance.notify('sales');
  }
}

// ─── RouteRepository ─────────────────────────────────────────


part of '../supabase_repositories.dart';

class SupabaseCustomerRepository implements CustomerRepository {
  final _client = Supabase.instance.client;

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

  Customer _mapToCustomer(Map<String, dynamic> map) {
    final List<dynamic> nomineeList = map['nominees'] != null
        ? (map['nominees'] is String 
            ? jsonDecode(map['nominees'] as String) 
            : map['nominees']) as List<dynamic>
        : [];
    final nominees = nomineeList
        .map((item) => Nominee.fromJson(item as Map<String, dynamic>))
        .toList();

    final List<dynamic> proofList = map['id_proofs'] != null
        ? (map['id_proofs'] is String 
            ? jsonDecode(map['id_proofs'] as String) 
            : map['id_proofs']) as List<dynamic>
        : [];
    final idProofs = proofList
        .map((item) => IdProof.fromJsonCustom(item as Map<String, dynamic>))
        .toList();

    return Customer(
      id: map['id'] as String,
      customerCode: (map['customer_code'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      alternatePhone: map['alternate_phone'] as String?,
      address: (map['address'] as String?) ?? '',
      landmark: map['landmark'] as String?,
      profileUrl: map['profile_url'] as String?,
      locationUrl: map['location_url'] as String?,
      location: _parseLocation(map['latitude'], map['longitude'], map['location_url']),
      nominees: nominees,
      idProofs: idProofs,
      weekdayId: (map['weekday_id'] as String?) ?? '',
      placeId: (map['place_id'] as String?) ?? '',
      areaId: (map['area_id'] as String?) ?? '',
      status: (map['status'] as String?) ?? 'ACTIVE',
      residenceType: map['residence_type'] as String?,
      yearsAtAddress: (map['years_at_address'] as num?)?.toInt(),
      placePhotos: map['place_photos'] != null
          ? List<String>.from(
              (map['place_photos'] is String
                  ? jsonDecode(map['place_photos'] as String)
                  : map['place_photos']) as List,
            )
          : const [],
      notes: map['notes'] as String?,
      credit: (map['credit'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Stream<List<Customer>> watchAllCustomers() {
    return _client
        .from('customers')
        .stream(primaryKey: ['id'])
        .order('id')
        .limit(1000)
        .map((maps) => maps.map((map) => _mapToCustomer(map)).toList());
  }

  @override
  Future<List<Customer>> getAllCustomers() async {
    final maps = await _client
        .from('customers')
        .select()
        .order('id')
        .limit(1000);
    return maps.map((map) => _mapToCustomer(map)).toList();
  }

  @override
  Future<List<Customer>> getCustomersPage({int offset = 0, int limit = 100}) async {
    final maps = await _client
        .from('customers')
        .select()
        .order('id')
        .range(offset, offset + limit - 1);
    return maps.map((map) => _mapToCustomer(map)).toList();
  }

  @override
  Stream<List<Customer>> watchCustomersByArea(String areaId) {
    return _client
        .from('customers')
        .stream(primaryKey: ['id'])
        .eq('area_id', areaId)
        .order('sequence_number')
        .limit(500)
        .map((maps) => maps.map((map) => _mapToCustomer(map)).toList());
  }

  @override
  Future<List<Customer>> getCustomersByArea(String areaId) async {
    final maps = await _client
        .from('customers')
        .select()
        .eq('area_id', areaId)
        .order('sequence_number')
        .limit(500);
    return maps.map((map) => _mapToCustomer(map)).toList();
  }

  @override
  Future<Customer?> getCustomerById(String id) async {
    final res = await _client.from('customers').select().eq('id', id).maybeSingle();
    if (res == null) return null;
    return _mapToCustomer(res);
  }

  @override
  Stream<Customer?> watchCustomerById(String id) {
    return _client
        .from('customers')
        .stream(primaryKey: ['id'])
        .eq('id', id)
        .limit(1)
        .map((maps) => maps.isEmpty ? null : _mapToCustomer(maps.first));
  }

  @override
  Stream<Outstanding> watchCustomerOutstanding(String customerId, {bool skipInitialFetch = false}) {
    final controller = StreamController<Outstanding>();
    Future<void> reload() async {
      try {
        final outstanding = await getCustomerOutstanding(customerId);
        if (!controller.isClosed) {
          controller.add(outstanding);
        }
      } catch (e) {
        if (!controller.isClosed) {
          controller.addError(e);
        }
      }
    }

    if (!skipInitialFetch) reload();

    final channel = _client.channel('outstanding_${customerId}_${DateTime.now().microsecondsSinceEpoch}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'collections',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'customer_id',
          value: customerId,
        ),
        callback: (payload) => reload(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'sales',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'customer_id',
          value: customerId,
        ),
        callback: (payload) => reload(),
      )
      ..subscribe();

    controller.onCancel = () async {
      await channel.unsubscribe();
      await _client.removeChannel(channel);
      await controller.close();
    };

    return controller.stream;
  }

  @override
  Future<Outstanding> getCustomerOutstanding(String customerId) async {
    // Query sales total and lend total
    final salesRes = await _client
        .from('sales')
        .select('financed_amount, sale_type, remarks')
        .eq('customer_id', customerId);

    // Query collections total and target totals
    final collectionsRes = await _client
        .from('collections')
        .select('amount, status, reason')
        .eq('customer_id', customerId)
        .inFilter('status', ['PAYMENT', 'PARTIAL_PAYMENT']);

    int totalFinanced = 0;
    int totalLendFinanced = 0;
    int totalSaleFinanced = 0;

    for (final s in salesRes) {
      final amount = (s['financed_amount'] as num?)?.toInt() ?? 0;
      final type = (s['sale_type'] as String?)?.toUpperCase() ?? '';
      final remarks = s['remarks'] as String?;
      final isLend = type == 'LEND' || (remarks != null && remarks.startsWith('LEND_DETAILS:'));

      totalFinanced += amount;
      if (isLend) {
        totalLendFinanced += amount;
      } else {
        totalSaleFinanced += amount;
      }
    }

    int totalCollected = 0;
    int totalLendCollected = 0;
    int totalSaleCollected = 0;

    for (final col in collectionsRes) {
      final amount = (col['amount'] as num?)?.toInt() ?? 0;
      final reason = col['reason'] as String?;
      totalCollected += amount;
      final isLend = reason != null && reason.startsWith('COLLECTION_TARGET:target=LEND');
      if (isLend) {
        totalLendCollected += amount;
      } else {
        totalSaleCollected += amount;
      }
    }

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
    final controller = StreamController<List<Activity>>();
    Future<void> reload() async {
      try {
        final timeline = await getCustomerTimeline(customerId);
        if (!controller.isClosed) {
          controller.add(timeline);
        }
      } catch (e) {
        if (!controller.isClosed) {
          controller.addError(e);
        }
      }
    }

    if (!skipInitialFetch) reload();

    final channel = _client.channel('timeline_${customerId}_${DateTime.now().microsecondsSinceEpoch}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'collections',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'customer_id',
          value: customerId,
        ),
        callback: (payload) => reload(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'sales',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'customer_id',
          value: customerId,
        ),
        callback: (payload) => reload(),
      )
      ..subscribe();

    controller.onCancel = () async {
      await channel.unsubscribe();
      await _client.removeChannel(channel);
      await controller.close();
    };

    return controller.stream;
  }

  @override
  Future<List<Activity>> getCustomerTimeline(String customerId) async {
    final List<Activity> activities = [];

    // Query collections
    final collectionMaps = await _client
        .from('collections')
        .select()
        .eq('customer_id', customerId);

    for (final col in collectionMaps) {
      final id = col['id'] as String;
      final at = DateTime.parse(col['visit_datetime'] as String);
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

    // Query sales and nested sale items
    final saleMaps = await _client
        .from('sales')
        .select('*, sale_items(*, products(*))')
        .eq('customer_id', customerId);

    for (final sale in saleMaps) {
      final id = sale['id'] as String;
      final at = DateTime.parse(sale['sale_datetime'] as String);
      final total = (sale['total_amount'] as num?)?.toInt() ?? 0;
      final advance = (sale['advance_amount'] as num?)?.toInt() ?? 0;
      final creditAdded = (sale['financed_amount'] as num?)?.toInt() ?? 0;
      final dbSaleType = sale['sale_type'] as String;
      final soldBy = sale['sold_by'] as String;
      final remarks = sale['remarks'] as String?;
      final isLend = remarks != null && remarks.startsWith('LEND_DETAILS:');
      final saleTypeStr = isLend ? 'LEND' : dbSaleType;

      final List<SaleItemDetail> items = [];
      for (final item in sale['sale_items'] as List<dynamic>) {
        final prod = item['products'] as Map<String, dynamic>;
        items.add(SaleItemDetail(
          productName: prod['name'] as String,
          quantity: (item['quantity'] as num?)?.toInt() ?? 1,
          unitPrice: (item['unit_price'] as num?)?.toInt() ?? 0,
          status: item['status'] as String? ?? 'purchased',
        ));
      }

      activities.add(Activity.sale(
        id: id,
        at: at,
        items: items,
        total: total,
        advance: advance,
        creditAdded: creditAdded,
        saleType: saleTypeStr,
        collectorName: soldBy,
        note: remarks,
      ));
    }

    activities.sort((a, b) => b.at.compareTo(a.at));
    return activities;
  }

  @override
  Future<void> updateCustomerProfile(String id, {String? phone, String? profileUrl, String? locationUrl}) async {
    final Map<String, dynamic> updates = {};
    if (phone != null) updates['phone'] = phone;
    if (locationUrl != null) updates['location_url'] = locationUrl;

    if (profileUrl != null && profileUrl.isNotEmpty && !profileUrl.startsWith('http')) {
      final existing = await getCustomerById(id);
      if (existing?.profileUrl != null && existing!.profileUrl!.startsWith('http')) {
        await _deleteFile('customer-photos', existing.profileUrl!);
      }
      final extension = profileUrl.split('.').last.split('?').first.toLowerCase();
      final remotePath = '$id/profile_${DateTime.now().millisecondsSinceEpoch}.$extension'.toLowerCase();
      final remoteProfileUrl = await _uploadFile('customer-photos', profileUrl, remotePath);
      updates['profile_url'] = remoteProfileUrl;
    } else if (profileUrl != null && profileUrl.isEmpty) {
      final existing = await getCustomerById(id);
      if (existing?.profileUrl != null && existing!.profileUrl!.startsWith('http')) {
        await _deleteFile('customer-photos', existing.profileUrl!);
      }
      updates['profile_url'] = null;
    }

    if (updates.isNotEmpty) {
      await _client.from('customers').update(updates).eq('id', id);
    }
  }

  @override
  Future<void> addNominee(String customerId, String name, String phone, String relation) async {
    final customer = await getCustomerById(customerId);
    if (customer != null) {
      final newNominee = Nominee(
        id: 'nom_${DateTime.now().microsecondsSinceEpoch}',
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

  Future<List<String>> _uploadPlacePhotos(
    String customerId,
    List<String> paths,
  ) async {
    final List<String> uploaded = [];
    for (int i = 0; i < paths.length; i++) {
      final path = paths[i];
      if (path.isEmpty) continue;
      if (path.startsWith('http')) {
        uploaded.add(path);
        continue;
      }
      final ext = path.split('.').last.split('?').first.toLowerCase();
      final remotePath =
          '$customerId/place_${i + 1}_${DateTime.now().millisecondsSinceEpoch}.$ext'
              .toLowerCase();
      final remoteUrl = await _uploadFile('customer-photos', path, remotePath);
      uploaded.add(remoteUrl);
    }
    return uploaded;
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
    final result = await _trackWrite('customer_add', () async {
      return IdempotencyLock.instance.run('add_customer_${phone}_$name', () async {
      final latestRes = await _client
          .from('customers')
          .select('id')
          .order('id', ascending: false)
          .limit(1);
      int maxId = 0;
      for (final row in latestRes) {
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
      final code = '$wCode-$pCode-$aCode-$paddedId';

      String? remoteProfileUrl;
      if (profileUrl != null && profileUrl.isNotEmpty) {
        final extension = profileUrl.split('.').last.split('?').first.toLowerCase();
        final remotePath = '$customerId/profile.$extension'.toLowerCase();
        remoteProfileUrl = await _uploadFile('customer-photos', profileUrl, remotePath);
      }

      final updatedNominees = (nominees ?? []).map((n) {
        return n.copyWith(
          id: n.id.isNotEmpty ? n.id : 'nom_${DateTime.now().microsecondsSinceEpoch}',
        );
      }).toList();

      final List<IdProof> uploadedProofs = [];
      if (idProofs != null) {
        for (var p in idProofs) {
          final localPath = p.document?.localUri ?? '';
          String remoteUrl = localPath;
          if (localPath.isNotEmpty) {
            final extension = localPath.split('.').last.toLowerCase();
            final sanitizedName = name.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
            final sanitizedType = p.type.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
            final remotePath = '$customerId/${sanitizedName}_$sanitizedType.$extension'.toLowerCase();
            remoteUrl = await _uploadFile('customer-proofs', localPath, remotePath);
          }
          uploadedProofs.add(p.copyWith(
            id: p.id.isNotEmpty ? p.id : 'proof_${DateTime.now().microsecondsSinceEpoch}',
            document: p.document?.copyWith(localUri: remoteUrl) ?? IdProofDocument(
              filename: 'proof',
              mimeType: 'image/jpeg',
              sizeBytes: 0,
              localUri: remoteUrl,
            ),
          ));
        }
      }

      final uploadedPlacePhotos = await _uploadPlacePhotos(
        customerId,
        placePhotos ?? const [],
      );

      final customerData = {
        'id': customerId,
        'customer_code': code,
        'name': name,
        'phone': phone,
        'alternate_phone': alternatePhone,
        'address': address,
        'landmark': landmark,
        'profile_url': remoteProfileUrl,
        'location_url': location?.lat != null ? 'https://maps.google.com/?q=${location!.lat},${location.lng}' : null,
        'latitude': location?.lat,
        'longitude': location?.lng,
        'weekday_id': weekdayId,
        'place_id': placeId,
        'area_id': areaId,
        'status': 'ACTIVE',
        'residence_type': residenceType,
        'years_at_address': yearsAtAddress,
        'place_photos': uploadedPlacePhotos,
        'notes': notes,
        'created_by': 'collector_local',
        'nominees': updatedNominees.map((n) => n.toJson()).toList(),
        'id_proofs': uploadedProofs.map((p) => p.toJson()).toList(),
      };

      await _client.from('customers').insert(customerData);

      if (openingBalance > 0) {
        final saleId = 'sale_ob_$customerId';
        await _client.from('sales').insert({
          'id': saleId,
          'customer_id': customerId,
          'sale_datetime': DateTime.now().toIso8601String(),
          'sale_type': 'CREDIT',
          'total_amount': openingBalance,
          'advance_amount': 0,
          'financed_amount': openingBalance,
          'sold_by': 'system',
          'remarks': 'Opening Balance',
        });
      }

      final created = await getCustomerById(customerId);
      return created!;
      });
    });
    if (result != null) return result;
    throw StateError('Duplicate addCustomer request in flight for $phone');
  }

  @override
  Future<void> updateCustomer(Customer customer) async {
    await _trackWrite('customer_update', () async {
      final existing = await getCustomerById(customer.id);
    if (existing != null) {
      // 1. Delete removed ID proofs from S3
      final existingProofUrls = existing.idProofs
          .map((p) => p.document?.localUri)
          .whereType<String>()
          .where((uri) => uri.startsWith('http'))
          .toList();
      final newProofUrls = customer.idProofs
          .map((p) => p.document?.localUri)
          .whereType<String>()
          .toList();

      for (final oldUrl in existingProofUrls) {
        if (!newProofUrls.contains(oldUrl)) {
          await _deleteFile('customer-proofs', oldUrl);
        }
      }

      // 2. Delete removed / replaced profile photo from S3
      final oldProfileUrl = existing.profileUrl;
      final newProfileUrl = customer.profileUrl;
      if (oldProfileUrl != null &&
          oldProfileUrl.startsWith('http') &&
          (newProfileUrl == null || newProfileUrl.isEmpty || !newProfileUrl.startsWith('http'))) {
        await _deleteFile('customer-photos', oldProfileUrl);
      }
    }

    String? remoteProfileUrl = customer.profileUrl;
    if (remoteProfileUrl != null && remoteProfileUrl.isNotEmpty && !remoteProfileUrl.startsWith('http')) {
      final extension = remoteProfileUrl.split('.').last.split('?').first.toLowerCase();
      final remotePath = '${customer.id}/profile_${DateTime.now().millisecondsSinceEpoch}.$extension'.toLowerCase();
      remoteProfileUrl = await _uploadFile('customer-photos', remoteProfileUrl, remotePath);
    }

    final List<IdProof> uploadedProofs = [];
    for (var p in customer.idProofs) {
      final localPath = p.document?.localUri ?? '';
      String remoteUrl = localPath;
      if (localPath.isNotEmpty && !localPath.startsWith('http')) {
        final extension = localPath.split('.').last.split('?').first.toLowerCase();
        final sanitizedName = customer.name.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
        final sanitizedType = p.type.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_');
        final remotePath = '${customer.id}/${sanitizedName}_$sanitizedType.$extension'.toLowerCase();
        remoteUrl = await _uploadFile('customer-proofs', localPath, remotePath);
      }
      uploadedProofs.add(p.copyWith(
        id: p.id.isNotEmpty ? p.id : 'proof_${DateTime.now().microsecondsSinceEpoch}',
        document: p.document?.copyWith(localUri: remoteUrl) ?? IdProofDocument(
          filename: 'proof',
          mimeType: 'image/jpeg',
          sizeBytes: 0,
          localUri: remoteUrl,
        ),
      ));
    }

    final uploadedPlacePhotos = await _uploadPlacePhotos(
      customer.id,
      customer.placePhotos,
    );

    final locUrl = customer.locationUrl ?? (customer.location != null ? 'https://maps.google.com/?q=${customer.location!.lat},${customer.location!.lng}' : null);

    await _client.from('customers').update({
      'name': customer.name,
      'phone': customer.phone,
      'alternate_phone': customer.alternatePhone,
      'address': customer.address,
      'landmark': customer.landmark,
      'profile_url': remoteProfileUrl,
      'location_url': locUrl,
      'latitude': customer.location?.lat,
      'longitude': customer.location?.lng,
      'weekday_id': customer.weekdayId,
      'place_id': customer.placeId,
      'area_id': customer.areaId,
      'status': customer.status,
      'residence_type': customer.residenceType,
      'years_at_address': customer.yearsAtAddress,
      'place_photos': uploadedPlacePhotos,
      'notes': customer.notes,
      'nominees': customer.nominees.map((n) => n.toJson()).toList(),
      'id_proofs': uploadedProofs.map((p) => p.toJson()).toList(),
      'credit': customer.credit,
    }).eq('id', customer.id);
    });
  }

  @override
  Future<void> undoCustomer(String customerId) async {
    await _trackWrite('customer_undo', () async {
      await _client.from('customers').delete().eq('id', customerId);
    });
  }
}


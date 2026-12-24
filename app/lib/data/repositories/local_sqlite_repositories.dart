import 'dart:async';
import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/customer.dart';
import '../models/outstanding.dart';
import '../models/activity.dart';
import '../models/location.dart';
import '../models/nominee.dart';
import '../models/id_proof.dart';
import '../models/weekday.dart';
import '../models/place.dart';
import '../models/area.dart';
import '../models/collection.dart';
import '../models/sale.dart';
import '../models/sale_item.dart';
import '../models/product.dart';
import '../models/category.dart';
import '../local/database_helper.dart';

import '../../core/services/sync_outbox.dart';
import '../../core/utils/uuid.dart';
import '../../core/utils/idempotency.dart';
import 'customer_repository.dart';
import 'route_repository.dart';
import 'collection_repository.dart';
import 'sale_repository.dart';
import 'product_repository.dart';
import 'config_repository.dart';

part 'local/local_customer_repository.dart';
part 'local/local_route_repository.dart';
part 'local/local_collection_repository.dart';
part 'local/local_sale_repository.dart';
part 'local/local_product_repository.dart';
part 'local/local_config_repository.dart';

/// A lightweight broadcaster that notifies subscribers of updates on specific tables
/// to mimic real-time reactive streams.
class TableBroadcaster {
  TableBroadcaster._init();
  static final TableBroadcaster instance = TableBroadcaster._init();

  final _controller = StreamController<String>.broadcast();

  Stream<String> get stream => _controller.stream;

  void notify(String tableName) {
    _controller.add(tableName);
  }
}

/// Helper to watch tables and re-run queries reactively
Stream<T> watchQuery<T>({
  required List<String> tables,
  required Future<T> Function() query,
}) {
  final controller = StreamController<T>();

  void runQuery() {
    query().then((val) {
      if (!controller.isClosed) {
        controller.add(val);
      }
    }).catchError((err) {
      if (!controller.isClosed) {
        controller.addError(err);
      }
    });
  }

  // Initial load
  runQuery();

  final subscription = TableBroadcaster.instance.stream.listen((tableName) {
    if (tables.contains(tableName)) {
      runQuery();
    }
  });

  controller.onCancel = () {
    subscription.cancel();
    controller.close();
  };

  return controller.stream;
}

// ─── CustomerRepository ──────────────────────────────────────


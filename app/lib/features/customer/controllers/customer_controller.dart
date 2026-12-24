import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/activity.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/outstanding.dart';
import '../../../data/models/product.dart';
import '../../../data/models/sale.dart';
import '../../../data/models/sale_item.dart';
import '../../../data/providers.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../route/controllers/route_controller.dart';
import '../widgets/financial_summary_block.dart';

class PurchasedProductItem {
  const PurchasedProductItem({
    required this.saleItemId,
    required this.productId,
    required this.productName,
    required this.productSku,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    required this.status, // 'purchased', 'returned', 'settled'
    required this.purchaseDate,
    required this.collectedAmount,
    this.unitLabel,
  });

  final String saleItemId;
  final String productId;
  final String productName;
  final String productSku;
  final int quantity;
  final int unitPrice;
  final int totalPrice;
  final String status;
  final DateTime purchaseDate;
  final int collectedAmount;
  final String? unitLabel;
}

class CustomerDetailData {
  const CustomerDetailData({
    required this.customer,
    required this.outstanding,
    required this.timeline,
    required this.purchasedProducts,
    required this.groupedSales,
    required this.activitiesByDate,
    this.createdDate,
  });

  final Customer customer;
  final Outstanding outstanding;
  final List<Activity> timeline;
  final List<PurchasedProductItem> purchasedProducts;
  final List<GroupedSales> groupedSales;
  final Map<DateTime, List<Activity>> activitiesByDate;
  final DateTime? createdDate;
}

final customerDetailControllerProvider = AsyncNotifierProvider.autoDispose
    .family<CustomerDetailNotifier, CustomerDetailData, String>((arg) {
  return CustomerDetailNotifier(arg);
});

class CustomerDetailNotifier extends AsyncNotifier<CustomerDetailData> {
  CustomerDetailNotifier(this.arg);
  final String arg;

  void _invalidateRelatedProviders(Customer? customer) {
    ref.invalidate(dashboardControllerProvider);
    if (customer != null) {
      ref.invalidate(areaCustomersProvider(customer.areaId));
      ref.invalidate(placeAreasProvider(customer.placeId));
      ref.invalidate(weekdayPlacesProvider(customer.weekdayId));
    }
  }

  @override
  Future<CustomerDetailData> build() async {
    // Reactively rebuild whenever local/remote sales, collections, or customers change.
    ref.watch(collectionsStreamProvider);
    ref.watch(salesStreamProvider);
    ref.watch(customerOutstandingProvider(arg));

    final customerRepo = ref.read(customerRepositoryProvider);
    final saleRepo = ref.read(saleRepositoryProvider);
    final productRepo = ref.read(productRepositoryProvider);

    final results = await Future.wait([
      customerRepo.getCustomerById(arg),
      customerRepo.getCustomerOutstanding(arg),
      customerRepo.getCustomerTimeline(arg),
      saleRepo.getSaleItemsForCustomer(arg),
      saleRepo.getSalesByCustomer(arg),
    ]);

    final customer = results[0] as Customer?;
    if (customer == null) throw Exception('Customer not found');

    final outstanding = results[1] as Outstanding;
    final timeline = results[2] as List<Activity>;
    final saleItems = results[3] as List<SaleItem>;
    final customerSales = (results[4] as List<Sale>)
      ..sort((a, b) => a.saleDatetime.compareTo(b.saleDatetime));

    // Scoped O(1) product lookup — only fetch products actually purchased by this customer
    final uniqueProductIds = saleItems.map((si) => si.productId).toSet();
    final productResults = await Future.wait(
      uniqueProductIds.map((id) async {
        try {
          return await productRepo.getProductById(id);
        } catch (_) {
          return null;
        }
      }),
    );
    final Map<String, Product> productMap = {
      for (final p in productResults)
        if (p != null) p.id: p,
    };

    final Map<String, Sale> saleMap = {
      for (final s in customerSales) s.id: s,
    };

    // Sort active items chronologically based on parent sale datetime
    final activeSaleItems =
        saleItems.where((si) => si.status != 'returned').toList()
          ..sort((a, b) => (saleMap[a.saleId]?.saleDatetime ?? DateTime.now())
              .compareTo(saleMap[b.saleId]?.saleDatetime ?? DateTime.now()));

    final int totalPaid =
        customerSales.fold<int>(0, (sum, s) => sum + s.advanceAmount) +
            outstanding.totalCollected;

    // Fallback chronological allocation when legacy rows have collectedAmount == 0
    final Map<String, int> allocatedCollectedAmount = {};
    int remainingPaid = totalPaid;
    for (final item in activeSaleItems) {
      final int allocated =
          remainingPaid < item.totalPrice ? remainingPaid : item.totalPrice;
      allocatedCollectedAmount[item.id] = allocated;
      remainingPaid -= allocated;
    }

    // 1 PurchasedProductItem per sale_items row — avoids saleItemId collisions on return/settle
    final List<PurchasedProductItem> purchasedProducts = [];
    for (final item in saleItems) {
      final product = productMap[item.productId];
      final parentSale = saleMap[item.saleId];

      final collected = item.status == 'returned'
          ? item.collectedAmount
          : (item.collectedAmount > 0
              ? item.collectedAmount
              : (allocatedCollectedAmount[item.id] ?? 0));

      purchasedProducts.add(PurchasedProductItem(
        saleItemId: item.id,
        productId: item.productId,
        productName: product?.name ?? 'Unknown Product',
        productSku: product?.sku ?? 'unknown',
        quantity: item.quantity,
        unitPrice: item.unitPrice,
        totalPrice: item.totalPrice,
        status: item.status,
        purchaseDate: parentSale?.saleDatetime ?? DateTime.now(),
        collectedAmount: collected,
      ));
    }

    purchasedProducts.sort((a, b) => b.purchaseDate.compareTo(a.purchaseDate));

    // Pre-compute grouped sales & calendar map once instead of on every build()
    final groupedSalesMap = <DateTime, List<SaleActivity>>{};
    final activitiesByDate = <DateTime, List<Activity>>{};
    for (final activity in timeline) {
      final dateOnly =
          DateTime(activity.at.year, activity.at.month, activity.at.day);
      activitiesByDate.putIfAbsent(dateOnly, () => []).add(activity);
      if (activity is SaleActivity) {
        groupedSalesMap.putIfAbsent(dateOnly, () => []).add(activity);
      }
    }

    final groupedSales = groupedSalesMap.entries.map((e) {
      final sales = e.value;
      final hasLend = sales.any((s) => s.saleType.toUpperCase() == 'LEND');
      final hasCredit = sales.any((s) => s.saleType.toUpperCase() == 'CREDIT');
      final derivedType = hasLend ? 'LEND' : (hasCredit ? 'CREDIT' : 'READY');
      return GroupedSales(
        date: e.key,
        saleType: derivedType,
        sales: sales,
      );
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final saleActivities = timeline.whereType<SaleActivity>();
    final createdDate = saleActivities.isNotEmpty
        ? saleActivities.last.at
        : (timeline.isNotEmpty ? timeline.last.at : null);

    return CustomerDetailData(
      customer: customer,
      outstanding: outstanding,
      timeline: timeline,
      purchasedProducts: purchasedProducts,
      groupedSales: groupedSales,
      activitiesByDate: activitiesByDate,
      createdDate: createdDate,
    );
  }

  Future<void> updatePhone(String newPhone) async {
    final customerRepo = ref.read(customerRepositoryProvider);
    await customerRepo.updateCustomerProfile(arg, phone: newPhone);
    _invalidateRelatedProviders(state.asData?.value.customer);
  }

  Future<void> addNominee(String name, String phone, String relation) async {
    final customerRepo = ref.read(customerRepositoryProvider);
    await customerRepo.addNominee(arg, name, phone, relation);
    _invalidateRelatedProviders(state.asData?.value.customer);
  }

  Future<void> addProof(String proofType, String imageUrl) async {
    final customerRepo = ref.read(customerRepositoryProvider);
    await customerRepo.addProofImage(arg, proofType, imageUrl);
    _invalidateRelatedProviders(state.asData?.value.customer);
  }

  Future<void> returnProduct(
    String saleItemId,
    int collectedAmount,
    String processedBy, {
    required bool tallyOut,
    String? tallySaleItemId,
    String? tallyProductName,
    int? tallyAmount,
  }) async {
    final saleRepo = ref.read(saleRepositoryProvider);
    await saleRepo.returnProduct(
      saleItemId: saleItemId,
      collectedAmount: collectedAmount,
      processedBy: processedBy,
      tallyOut: tallyOut,
      tallySaleItemId: tallySaleItemId,
      tallyProductName: tallyProductName,
      tallyAmount: tallyAmount,
    );
    _invalidateRelatedProviders(state.asData?.value.customer);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => build());
  }

  Future<void> settleProduct(String saleItemId) async {
    final saleRepo = ref.read(saleRepositoryProvider);
    await saleRepo.settleProduct(saleItemId);
    _invalidateRelatedProviders(state.asData?.value.customer);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => build());
  }
}

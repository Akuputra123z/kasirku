import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/local_cache.dart';
import '../services/offline_queue_service.dart';

class PosProvider extends ChangeNotifier {
  final ApiClient api;
  final _random = Random();

  bool loading = false;
  bool submitting = false;
  bool _syncing = false;
  bool syncingOfflineQueue = false;
  bool isOffline = false;
  Future<void>? _bootstrapInFlight;
  String? error;
  int transactionRevision = 0;
  int? _lastSyncVersion;
  int _lastTransactionsVersion = 0;
  final Map<int, int> _qtyByProductId = {};
  final OfflineQueueService _offlineQueue = OfflineQueueService();
  List<OfflineTransactionEntry> pendingOfflineTransactions = [];

  int get pendingOfflineCount => pendingOfflineTransactions.length;

  List<CategoryItem> categories = [];
  List<ProductItem> products = [];
  List<PaymentMethodItem> paymentMethods = [];
  List<CustomerItem> customers = [];
  List<VoucherItem> vouchers = [];
  ShiftItem? activeShift;
  StoreInfo? store;

  final List<CartItem> cart = [];
  final List<HeldOrder> heldOrders = [];
  CustomerItem? selectedCustomer;
  VoucherItem? selectedVoucher;
  bool memberPromoActive = false;
  double manualDiscount = 0;

  // Diskon Transaksi (toggle ON/OFF + persentase/nominal)
  bool transactionDiscountEnabled = false;
  String transactionDiscountType = 'percentage'; // 'percentage' | 'fixed'
  double transactionDiscountValue = 10;

  // Biaya Tambahan (Pajak, Ongkos Kirim, Kemasan)
  bool taxFeeEnabled = false;
  double taxFeePercent = 11;
  bool shippingFeeEnabled = false;
  double shippingFeeAmount = 0;
  bool packagingFeeEnabled = false;
  double packagingFeeAmount = 0;

  late String activeOrderCode = _nextOrderCode();

  PosProvider(this.api);

  String _nextOrderCode() {
    final num = 1000 + _random.nextInt(9000);
    return 'FP-$num';
  }

  double get subtotal => cart.fold(0, (sum, item) => sum + item.subtotal);

  double get discount {
    if (transactionDiscountEnabled) {
      if (transactionDiscountType == 'percentage') {
        return (subtotal * transactionDiscountValue.clamp(0, 100) / 100)
            .roundToDouble();
      }
      return transactionDiscountValue.clamp(0, subtotal);
    }
    if (memberPromoActive) {
      return (subtotal * 0.15).roundToDouble();
    }
    return manualDiscount.clamp(0, subtotal);
  }

  double get taxFeeAmount {
    if (!taxFeeEnabled) return 0;
    final taxable = (subtotal - discount).clamp(0, double.infinity);
    return (taxable * taxFeePercent.clamp(0, 100) / 100).roundToDouble();
  }

  double get extraFeesTotal =>
      taxFeeAmount +
      (shippingFeeEnabled ? shippingFeeAmount.clamp(0, double.infinity) : 0) +
      (packagingFeeEnabled ? packagingFeeAmount.clamp(0, double.infinity) : 0);

  int get activeExtraFeeCount =>
      (taxFeeEnabled ? 1 : 0) +
      (shippingFeeEnabled && shippingFeeAmount > 0 ? 1 : 0) +
      (packagingFeeEnabled && packagingFeeAmount > 0 ? 1 : 0);

  double get voucherEligibleAmount =>
      (subtotal + extraFeesTotal - discount).clamp(0, double.infinity);

  double get voucherDiscount {
    final v = selectedVoucher;
    if (v == null) return 0;
    return v.calculateDiscount(voucherEligibleAmount);
  }

  double get total =>
      (subtotal + extraFeesTotal - discount - voucherDiscount)
          .clamp(0, double.infinity);
  int get totalItems => cart.fold(0, (sum, item) => sum + item.quantity);

  String? selectVoucher(VoucherItem? voucher) {
    if (voucher == null) {
      selectedVoucher = null;
      notifyListeners();
      return null;
    }
    if (!voucher.isEligible(voucherEligibleAmount)) {
      return 'Min. belanja untuk kode ${voucher.code} adalah Rp ${voucher.minOrderAmount.round()}.';
    }
    selectedVoucher = voucher;
    notifyListeners();
    return null;
  }

  void setTransactionDiscountEnabled(bool enabled) {
    transactionDiscountEnabled = enabled;
    if (enabled) memberPromoActive = false;
    notifyListeners();
  }

  void setTransactionDiscount({
    required String type,
    required double value,
  }) {
    transactionDiscountType = type;
    transactionDiscountValue = value.clamp(0, double.infinity);
    transactionDiscountEnabled = transactionDiscountValue > 0;
    if (transactionDiscountEnabled) memberPromoActive = false;
    notifyListeners();
  }

  void setExtraFees({
    bool? taxEnabled,
    double? taxPercent,
    bool? shippingEnabled,
    double? shippingAmount,
    bool? packagingEnabled,
    double? packagingAmount,
  }) {
    if (taxEnabled != null) taxFeeEnabled = taxEnabled;
    if (taxPercent != null) taxFeePercent = taxPercent.clamp(0, 100);
    if (shippingEnabled != null) shippingFeeEnabled = shippingEnabled;
    if (shippingAmount != null) {
      shippingFeeAmount = shippingAmount.clamp(0, double.infinity);
    }
    if (packagingEnabled != null) packagingFeeEnabled = packagingEnabled;
    if (packagingAmount != null) {
      packagingFeeAmount = packagingAmount.clamp(0, double.infinity);
    }
    notifyListeners();
  }

  @override
  void notifyListeners() {
    _qtyByProductId.clear();
    for (final item in cart) {
      _qtyByProductId[item.product.id] =
          (_qtyByProductId[item.product.id] ?? 0) + item.quantity;
    }
    super.notifyListeners();
  }

  int quantityForProduct(int productId) => _qtyByProductId[productId] ?? 0;

  void _applyBootstrapData(Map<String, dynamic> data) {
    categories = ((data['categories'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CategoryItem.fromJson)
        .toList();
    products = ((data['products'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ProductItem.fromJson)
        .toList();
    paymentMethods = ((data['payment_methods'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(PaymentMethodItem.fromJson)
        .toList();
    customers = ((data['customers'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(CustomerItem.fromJson)
        .toList();
    vouchers = ((data['vouchers'] as List?) ?? [])
        .whereType<Map<String, dynamic>>()
        .map(VoucherItem.fromJson)
        .toList();
    if (selectedVoucher != null &&
        !vouchers.any((v) => v.id == selectedVoucher!.id)) {
      selectedVoucher = null;
    }
    activeShift = data['active_shift'] is Map<String, dynamic>
        ? ShiftItem.fromJson(data['active_shift'] as Map<String, dynamic>)
        : null;
    store = data['store'] is Map<String, dynamic>
        ? StoreInfo.fromJson(data['store'] as Map<String, dynamic>)
        : null;
  }

  Future<void> loadBootstrap({bool silent = false}) {
    if (_bootstrapInFlight != null) {
      return _bootstrapInFlight!;
    }
    final future = _runLoadBootstrap(silent: silent);
    _bootstrapInFlight = future;
    future.whenComplete(() {
      if (identical(_bootstrapInFlight, future)) {
        _bootstrapInFlight = null;
      }
    });
    return future;
  }

  Future<void> loadOfflineQueue() async {
    pendingOfflineTransactions = await _offlineQueue.loadAll();
    notifyListeners();
  }

  Future<OfflineSyncResult> syncOfflineQueue({bool silent = true}) async {
    if (syncingOfflineQueue ||
        pendingOfflineTransactions.isEmpty ||
        api.token == null ||
        api.token!.isEmpty) {
      return const OfflineSyncResult(
        syncedCount: 0,
        failedCount: 0,
        stoppedByNetwork: false,
      );
    }

    syncingOfflineQueue = true;
    notifyListeners();

    try {
      final out = await _offlineQueue.syncAll(api);
      pendingOfflineTransactions = out.remaining;
      isOffline = out.result.stoppedByNetwork;

      if (out.result.syncedCount > 0) {
        transactionRevision++;
        loadBootstrap(silent: true);
      }
      return out.result;
    } finally {
      syncingOfflineQueue = false;
      notifyListeners();
    }
  }

  Future<void> removeOfflineTransaction(String clientRef) async {
    pendingOfflineTransactions = await _offlineQueue.removeByRef(clientRef);
    notifyListeners();
  }

  Future<void> _runLoadBootstrap({required bool silent}) async {
    if (pendingOfflineTransactions.isEmpty) {
      pendingOfflineTransactions = await _offlineQueue.loadAll();
    }

    var hydratedFromCache = false;
    if (!silent && products.isEmpty) {
      final cached = await LocalCache.readJson(LocalCache.posBootstrapKey);
      if (cached != null) {
        _applyBootstrapData(cached);
        hydratedFromCache = true;
        loading = false;
        error = null;
        notifyListeners();
      }
    }

    if (!silent && !hydratedFromCache) {
      loading = true;
      error = null;
      notifyListeners();
    }

    try {
      final data = await api.get('/pos/bootstrap');
      _applyBootstrapData(data);
      error = null;
      isOffline = false;
      LocalCache.writeJson(LocalCache.posBootstrapKey, data);
    } catch (e) {
      if (e is ApiException && e.isNetworkError) {
        isOffline = true;
      }
      if (!silent && !hydratedFromCache && products.isEmpty) {
        error = e.toString();
      }
    } finally {
      if (!silent && !hydratedFromCache) {
        loading = false;
      }
      notifyListeners();
    }
  }

  Future<void> syncFromServer() async {
    if (_syncing || submitting || api.token == null || api.token!.isEmpty) {
      return;
    }

    _syncing = true;
    try {
      // Prioritaskan auto-sync antrean transaksi offline begitu jaringan tersedia.
      if (pendingOfflineTransactions.isNotEmpty) {
        await syncOfflineQueue(silent: true);
      }

      final data = await api.get('/sync-state');
      isOffline = false;
      final version = (data['version'] as num?)?.toInt() ?? 0;
      final txVersion = (data['transactions'] as num?)?.toInt() ?? 0;

      if (_lastSyncVersion == null) {
        _lastSyncVersion = version;
        _lastTransactionsVersion = txVersion;
        return;
      }

      if (version > 0 && version != _lastSyncVersion) {
        final txChanged = txVersion != _lastTransactionsVersion;
        _lastSyncVersion = version;
        _lastTransactionsVersion = txVersion;

        await loadBootstrap(silent: true);
        if (txChanged) {
          transactionRevision++;
          notifyListeners();
        }
      }
    } catch (_) {
      // Abaikan error jaringan sementara saat polling sync.
    } finally {
      _syncing = false;
    }
  }

  void setActiveShift(ShiftItem? shift) {
    activeShift = shift;
    notifyListeners();
  }

  void setStore(StoreInfo? updated) {
    store = updated;
    notifyListeners();
  }

  void selectCustomer(CustomerItem? customer) {
    selectedCustomer = customer;
    notifyListeners();
  }

  void toggleMemberPromo() {
    memberPromoActive = !memberPromoActive;
    if (memberPromoActive) manualDiscount = 0;
    notifyListeners();
  }

  void setManualDiscount(double value) {
    memberPromoActive = false;
    manualDiscount = value < 0 ? 0 : value;
    notifyListeners();
  }

  int quantityForVariant(int productId, int variantId) {
    final key = '${productId}_$variantId';
    for (final item in cart) {
      if (item.key == key) return item.quantity;
    }
    return 0;
  }

  /// Menyinkronkan pilihan multi-varian produk sekaligus dalam 1x notifyListeners()
  /// agar grid POS tidak melakukan rebuild berulang saat kasir memilih banyak varian.
  String? setVariantQuantities(
    ProductItem product,
    Map<int, int> targetQtyByVariantId,
  ) {
    String? warning;
    for (final variant in product.variants) {
      final rawTarget = targetQtyByVariantId[variant.id] ?? 0;
      final maxStock =
          variant.stock < product.stock ? variant.stock : product.stock;
      final key = '${product.id}_${variant.id}';
      final idx = cart.indexWhere((c) => c.key == key);

      if (rawTarget <= 0) {
        if (idx >= 0) cart.removeAt(idx);
        continue;
      }

      if (maxStock <= 0) {
        if (idx >= 0) cart.removeAt(idx);
        warning ??= 'Stok ${product.name} (${variant.name}) sedang habis.';
        continue;
      }

      final clamped = rawTarget > maxStock ? maxStock : rawTarget;
      if (rawTarget > maxStock) {
        warning ??=
            'Stok ${variant.name} maksimal tersisa $maxStock ${product.unit}.';
      }

      if (idx >= 0) {
        cart[idx].quantity = clamped;
      } else {
        cart.add(
          CartItem(product: product, variant: variant, quantity: clamped),
        );
      }
    }
    notifyListeners();
    return warning;
  }

  String? addToCart(ProductItem product, {ProductVariantItem? variant}) {
    final key = '${product.id}_${variant?.id ?? 0}';
    final maxStock = variant != null
        ? (variant.stock < product.stock ? variant.stock : product.stock)
        : product.stock;

    if (maxStock <= 0) {
      return 'Stok ${product.name} sedang habis.';
    }

    final idx = cart.indexWhere((c) => c.key == key);
    if (idx >= 0) {
      if (cart[idx].quantity >= maxStock) {
        return 'Stok maksimal tersisa $maxStock.';
      }
      cart[idx].quantity++;
    } else {
      cart.add(CartItem(product: product, variant: variant, quantity: 1));
    }

    notifyListeners();
    return null;
  }

  void updateQuantity(String key, int delta) {
    final idx = cart.indexWhere((c) => c.key == key);
    if (idx < 0) return;

    final next = cart[idx].quantity + delta;
    if (next <= 0) {
      cart.removeAt(idx);
    } else if (next <= cart[idx].maxStock) {
      cart[idx].quantity = next;
    }
    notifyListeners();
  }

  void removeItem(String key) {
    cart.removeWhere((c) => c.key == key);
    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    selectedCustomer = null;
    selectedVoucher = null;
    memberPromoActive = false;
    manualDiscount = 0;
    transactionDiscountEnabled = false;
    taxFeeEnabled = false;
    shippingFeeEnabled = false;
    shippingFeeAmount = 0;
    packagingFeeEnabled = false;
    packagingFeeAmount = 0;
    activeOrderCode = _nextOrderCode();
    notifyListeners();
  }

  String? holdCurrentOrder() {
    if (cart.isEmpty) return null;

    final code = activeOrderCode;
    heldOrders.insert(
      0,
      HeldOrder(
        orderCode: code,
        items: cart
            .map(
              (c) => CartItem(
                product: c.product,
                variant: c.variant,
                quantity: c.quantity,
              ),
            )
            .toList(),
        customer: selectedCustomer,
        memberPromoActive: memberPromoActive,
        heldAt: DateTime.now(),
      ),
    );
    clearCart();
    return code;
  }

  void resumeHeldOrder(int index) {
    if (index < 0 || index >= heldOrders.length) return;
    final held = heldOrders.removeAt(index);

    if (cart.isNotEmpty) {
      heldOrders.add(
        HeldOrder(
          orderCode: activeOrderCode,
          items: cart
              .map(
                (c) => CartItem(
                  product: c.product,
                  variant: c.variant,
                  quantity: c.quantity,
                ),
              )
              .toList(),
          customer: selectedCustomer,
          memberPromoActive: memberPromoActive,
          heldAt: DateTime.now(),
        ),
      );
    }

    cart
      ..clear()
      ..addAll(held.items);
    activeOrderCode = held.orderCode;
    selectedCustomer = held.customer;
    memberPromoActive = held.memberPromoActive;
    manualDiscount = 0;
    notifyListeners();
  }

  void deleteHeldOrder(int index) {
    if (index < 0 || index >= heldOrders.length) return;
    heldOrders.removeAt(index);
    notifyListeners();
  }

  Future<({ProductItem product, ProductVariantItem? variant})?>
      findByBarcodeWithVariant(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.toLowerCase();

    ({ProductItem product, ProductVariantItem? variant})? matchLocal() {
      for (final p in products) {
        if (p.barcode != null && p.barcode!.trim().toLowerCase() == normalized) {
          return (product: p, variant: null);
        }
        if (p.sku != null && p.sku!.trim().toLowerCase() == normalized) {
          return (product: p, variant: null);
        }
        for (final v in p.variants) {
          if (v.sku != null && v.sku!.trim().toLowerCase() == normalized) {
            return (product: p, variant: v);
          }
        }
      }
      return null;
    }

    final local = matchLocal();
    if (local != null) return local;

    try {
      final res = await api.get('/pos/scan/${Uri.encodeComponent(trimmed)}');
      if (res['found'] == true && res['product'] is Map<String, dynamic>) {
        final id = (res['product']['id'] as num).toInt();
        var match = products.where((p) => p.id == id);
        if (match.isNotEmpty) return (product: match.first, variant: null);

        // Produk baru saja dibuat di web & belum ada di cache lokal: muat ulang katalog.
        await loadBootstrap(silent: true);
        final refreshed = matchLocal();
        if (refreshed != null) return refreshed;
        match = products.where((p) => p.id == id);
        if (match.isNotEmpty) return (product: match.first, variant: null);
      }
    } catch (_) {}
    return null;
  }

  Future<ProductItem?> findByBarcode(String code) async {
    final match = await findByBarcodeWithVariant(code);
    return match?.product;
  }

  Future<DynamicQrisData> fetchDynamicQris(int amount) async {
    final res = await api.get('/pos/qris-dynamic', query: {'amount': amount});
    return DynamicQrisData.fromJson(res);
  }

  void _deductLocalStockFromCart(List<CartItem> soldItems) {
    final qtyByProduct = <int, int>{};
    final qtyByVariant = <int, int>{};
    for (final item in soldItems) {
      qtyByProduct[item.product.id] =
          (qtyByProduct[item.product.id] ?? 0) + item.quantity;
      if (item.variant != null) {
        qtyByVariant[item.variant!.id] =
            (qtyByVariant[item.variant!.id] ?? 0) + item.quantity;
      }
    }
    products = products.map((p) {
      final sold = qtyByProduct[p.id];
      if (sold == null || sold <= 0) return p;
      final nextStock = (p.stock - sold).clamp(0, 1 << 30);
      final nextVariants = p.variants.map((v) {
        final vSold = qtyByVariant[v.id];
        if (vSold == null || vSold <= 0) return v;
        return ProductVariantItem(
          id: v.id,
          name: v.name,
          sku: v.sku,
          additionalPrice: v.additionalPrice,
          stock: (v.stock - vSold).clamp(0, 1 << 30),
        );
      }).toList();
      return ProductItem(
        id: p.id,
        sku: p.sku,
        barcode: p.barcode,
        name: p.name,
        price: p.price,
        stock: nextStock,
        unit: p.unit,
        categoryId: p.categoryId,
        categoryName: p.categoryName,
        imageUrl: p.imageUrl,
        variants: nextVariants,
      );
    }).toList();
  }

  Future<TransactionItem> checkout({
    required int paymentMethodId,
    required double paidAmount,
    bool isKasbon = false,
    int? overrideCustomerId,
    String? dueDate,
    String? kasbonNotes,
  }) async {
    submitting = true;
    notifyListeners();

    final customerId = overrideCustomerId ?? selectedCustomer?.id;
    final clientRef = OfflineQueueService.generateClientRef();
    final cartSnapshot = List<CartItem>.from(cart);
    final subtotalSnapshot = subtotal;
    final taxSnapshot = extraFeesTotal;
    final discountSnapshot = discount;
    final totalSnapshot = total;
    final itemCountSnapshot = totalItems;

    final matchedMethod = paymentMethods.where((m) => m.id == paymentMethodId);
    final methodName =
        matchedMethod.isNotEmpty ? matchedMethod.first.name : 'Tunai';

    String? customerName = selectedCustomer?.name;
    if (customerId != null) {
      final foundCust = customers.where((c) => c.id == customerId);
      if (foundCust.isNotEmpty) customerName = foundCust.first.name;
    }

    final payload = <String, dynamic>{
      'client_ref': clientRef,
      'items': cartSnapshot
          .map((item) => {
                'product_id': item.product.id,
                if (item.variant != null)
                  'product_variant_id': item.variant!.id,
                'quantity': item.quantity,
              })
          .toList(),
      'tax_amount': taxSnapshot,
      'discount_amount': discountSnapshot,
      'paid_amount': paidAmount,
      'payment_method_id': paymentMethodId,
      'order_type': 'direct',
      if (customerId != null) 'customer_id': customerId,
      if (selectedVoucher != null &&
          selectedVoucher!.isEligible(voucherEligibleAmount))
        'voucher_id': selectedVoucher!.id,
      if (isKasbon) 'is_kasbon': true,
      if (isKasbon && dueDate != null && dueDate.trim().isNotEmpty)
        'due_date': dueDate.trim(),
      if (isKasbon && kasbonNotes != null && kasbonNotes.trim().isNotEmpty)
        'kasbon_notes': kasbonNotes.trim(),
    };

    try {
      final res = await api.post('/pos/transactions', data: payload);
      isOffline = false;

      final trx = TransactionItem.fromJson(
        res['transaction'] as Map<String, dynamic>,
      );

      transactionRevision++;
      clearCart();
      loadBootstrap(silent: true);

      return trx;
    } on ApiException catch (e) {
      if (!e.isNetworkError) rethrow;

      // Mode Offline Kasir: simpan transaksi ke antrean lokal + cetak struk lokal.
      isOffline = true;
      final now = DateTime.now();
      final entry = OfflineTransactionEntry(
        clientRef: clientRef,
        createdAt: now,
        payload: payload,
        totalAmount: totalSnapshot,
        paidAmount: paidAmount,
        itemCount: itemCountSnapshot,
        paymentMethodName: methodName,
        isKasbon: isKasbon,
        customerName: customerName,
      );
      pendingOfflineTransactions = await _offlineQueue.enqueue(entry);
      _deductLocalStockFromCart(cartSnapshot);

      final offlineTrx = TransactionItem(
        id: -now.millisecondsSinceEpoch,
        transactionCode: clientRef,
        subtotalAmount: subtotalSnapshot,
        taxAmount: taxSnapshot,
        discountAmount: discountSnapshot,
        totalAmount: totalSnapshot,
        paidAmount: paidAmount,
        changeAmount: isKasbon
            ? 0
            : (paidAmount - totalSnapshot).clamp(0, double.infinity),
        status: 'offline_queued',
        paymentMethodName: '$methodName (Offline)',
        cashierName: 'Kasir',
        customerName: customerName,
        createdAt: now.toIso8601String(),
        items: cartSnapshot
            .map(
              (c) => TransactionDetailItem(
                productId: c.product.id,
                productName: c.product.name,
                variantName: c.variant?.name,
                quantity: c.quantity,
                price: c.unitPrice,
                subtotal: c.subtotal,
              ),
            )
            .toList(),
      );

      transactionRevision++;
      clearCart();
      return offlineTrx;
    } finally {
      submitting = false;
      notifyListeners();
    }
  }
}

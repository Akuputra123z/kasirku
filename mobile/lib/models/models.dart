class StoreInfo {
  final int id;
  final String slug;
  final String name;
  final String businessCategory;
  final String address;
  final String phone;
  final String? logoUrl;
  final String receiptFooter;
  final int paperSize;
  final bool qrisConfigured;
  final String? qrisMerchantName;
  final String? qrisMerchantCity;

  const StoreInfo({
    required this.id,
    required this.slug,
    required this.name,
    this.businessCategory = 'retail',
    required this.address,
    required this.phone,
    this.logoUrl,
    required this.receiptFooter,
    required this.paperSize,
    required this.qrisConfigured,
    this.qrisMerchantName,
    this.qrisMerchantCity,
  });

  factory StoreInfo.fromJson(Map<String, dynamic> json) => StoreInfo(
        id: (json['id'] as num).toInt(),
        slug: (json['slug'] ?? '') as String,
        name: (json['name'] ?? '') as String,
        businessCategory: (json['business_category'] ?? 'retail') as String,
        address: (json['address'] ?? '') as String,
        phone: (json['phone'] ?? '') as String,
        logoUrl: json['logo_url'] as String?,
        receiptFooter: (json['receipt_footer'] ?? 'TERIMA KASIH') as String,
        paperSize: (json['paper_size'] as num?)?.toInt() ?? 58,
        qrisConfigured: json['qris_configured'] == true,
        qrisMerchantName: json['qris_merchant_name'] as String?,
        qrisMerchantCity: json['qris_merchant_city'] as String?,
      );

  StoreInfo copyWith({
    String? businessCategory,
    bool? qrisConfigured,
    String? qrisMerchantName,
    String? qrisMerchantCity,
  }) =>
      StoreInfo(
        id: id,
        slug: slug,
        name: name,
        businessCategory: businessCategory ?? this.businessCategory,
        address: address,
        phone: phone,
        logoUrl: logoUrl,
        receiptFooter: receiptFooter,
        paperSize: paperSize,
        qrisConfigured: qrisConfigured ?? this.qrisConfigured,
        qrisMerchantName: qrisMerchantName ?? this.qrisMerchantName,
        qrisMerchantCity: qrisMerchantCity ?? this.qrisMerchantCity,
      );
}

class UserProfile {
  final int id;
  final String name;
  final String email;
  final String storeRole;

  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.storeRole,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: (json['id'] as num).toInt(),
        name: (json['name'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        storeRole: (json['store_role'] ?? 'staff') as String,
      );
}

class CategoryItem {
  final int id;
  final String name;

  const CategoryItem({required this.id, required this.name});

  factory CategoryItem.fromJson(Map<String, dynamic> json) => CategoryItem(
        id: (json['id'] as num).toInt(),
        name: (json['name'] ?? '') as String,
      );
}

class ProductVariantItem {
  final int id;
  final String name;
  final String? sku;
  final double additionalPrice;
  final int stock;

  const ProductVariantItem({
    required this.id,
    required this.name,
    this.sku,
    required this.additionalPrice,
    required this.stock,
  });

  factory ProductVariantItem.fromJson(Map<String, dynamic> json) =>
      ProductVariantItem(
        id: (json['id'] as num).toInt(),
        name: (json['name'] ?? '') as String,
        sku: json['sku'] as String?,
        additionalPrice: (json['additional_price'] as num?)?.toDouble() ?? 0,
        stock: (json['stock'] as num?)?.toInt() ?? 0,
      );
}

class ProductItem {
  final int id;
  final String? sku;
  final String? barcode;
  final String name;
  final double price;
  final int stock;
  final String unit;
  final int? categoryId;
  final String categoryName;
  final String? imageUrl;
  final List<ProductVariantItem> variants;

  const ProductItem({
    required this.id,
    this.sku,
    this.barcode,
    required this.name,
    required this.price,
    required this.stock,
    this.unit = 'pcs',
    this.categoryId,
    required this.categoryName,
    this.imageUrl,
    required this.variants,
  });

  factory ProductItem.fromJson(Map<String, dynamic> json) => ProductItem(
        id: (json['id'] as num).toInt(),
        sku: json['sku'] as String?,
        barcode: json['barcode'] as String?,
        name: (json['name'] ?? '') as String,
        price: (json['price'] as num?)?.toDouble() ?? 0,
        stock: (json['stock'] as num?)?.toInt() ?? 0,
        unit: ((json['unit'] as String?)?.trim().isNotEmpty == true)
            ? (json['unit'] as String).trim()
            : 'pcs',
        categoryId: (json['category_id'] as num?)?.toInt(),
        categoryName: (json['category_name'] ?? 'Umum') as String,
        imageUrl: json['image_url'] as String?,
        variants: ((json['variants'] as List?) ?? [])
            .map((e) => ProductVariantItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class CartItem {
  final ProductItem product;
  final ProductVariantItem? variant;
  int quantity;

  CartItem({
    required this.product,
    this.variant,
    this.quantity = 1,
  });

  String get key => '${product.id}_${variant?.id ?? 0}';
  double get unitPrice => product.price + (variant?.additionalPrice ?? 0);
  double get subtotal => unitPrice * quantity;
  int get maxStock => variant != null
      ? (variant!.stock < product.stock ? variant!.stock : product.stock)
      : product.stock;
}

class PaymentMethodItem {
  final int id;
  final String name;
  final String type;

  const PaymentMethodItem({
    required this.id,
    required this.name,
    required this.type,
  });

  bool get isQris =>
      type.toLowerCase() == 'qris' || name.toLowerCase().contains('qris');

  bool get isCash =>
      type.toLowerCase() == 'cash' || name.toLowerCase().contains('tunai');

  factory PaymentMethodItem.fromJson(Map<String, dynamic> json) =>
      PaymentMethodItem(
        id: (json['id'] as num).toInt(),
        name: (json['name'] ?? '') as String,
        type: (json['type'] ?? '') as String,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PaymentMethodItem &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class ShiftItem {
  final int id;
  final String cashierName;
  final String? startTime;
  final String? endTime;
  final double startingCash;
  final double? expectedCash;
  final double? actualCash;
  final String? notes;
  final int transactionsCount;
  final double transactionsTotal;
  final bool isOpen;

  const ShiftItem({
    required this.id,
    required this.cashierName,
    this.startTime,
    this.endTime,
    required this.startingCash,
    this.expectedCash,
    this.actualCash,
    this.notes,
    required this.transactionsCount,
    required this.transactionsTotal,
    required this.isOpen,
  });

  factory ShiftItem.fromJson(Map<String, dynamic> json) => ShiftItem(
        id: (json['id'] as num).toInt(),
        cashierName: (json['cashier_name'] ?? '-') as String,
        startTime: json['start_time'] as String?,
        endTime: json['end_time'] as String?,
        startingCash: (json['starting_cash'] as num?)?.toDouble() ?? 0,
        expectedCash: (json['expected_cash'] as num?)?.toDouble(),
        actualCash: (json['actual_cash'] as num?)?.toDouble(),
        notes: json['notes'] as String?,
        transactionsCount: (json['transactions_count'] as num?)?.toInt() ?? 0,
        transactionsTotal: (json['transactions_total'] as num?)?.toDouble() ?? 0,
        isOpen: json['is_open'] ?? (json['end_time'] == null),
      );
}

class TransactionDetailItem {
  final int? productId;
  final String productName;
  final String? variantName;
  final int quantity;
  final double price;
  final double subtotal;

  const TransactionDetailItem({
    this.productId,
    required this.productName,
    this.variantName,
    required this.quantity,
    required this.price,
    required this.subtotal,
  });

  factory TransactionDetailItem.fromJson(Map<String, dynamic> json) =>
      TransactionDetailItem(
        productId: (json['product_id'] as num?)?.toInt(),
        productName: (json['product_name'] ?? '') as String,
        variantName: json['variant_name'] as String?,
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        price: (json['price'] as num?)?.toDouble() ?? 0,
        subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      );
}

class TransactionItem {
  final int id;
  final String transactionCode;
  final double subtotalAmount;
  final double taxAmount;
  final double discountAmount;
  final double totalAmount;
  final double paidAmount;
  final double changeAmount;
  final String status;
  final String paymentMethodName;
  final String cashierName;
  final String? customerName;
  final String? createdAt;
  final List<TransactionDetailItem> items;

  const TransactionItem({
    required this.id,
    required this.transactionCode,
    required this.subtotalAmount,
    required this.taxAmount,
    required this.discountAmount,
    required this.totalAmount,
    required this.paidAmount,
    required this.changeAmount,
    required this.status,
    required this.paymentMethodName,
    required this.cashierName,
    this.customerName,
    this.createdAt,
    required this.items,
  });

  factory TransactionItem.fromJson(Map<String, dynamic> json) =>
      TransactionItem(
        id: (json['id'] as num).toInt(),
        transactionCode: (json['transaction_code'] ?? '') as String,
        subtotalAmount: (json['subtotal_amount'] as num?)?.toDouble() ?? 0,
        taxAmount: (json['tax_amount'] as num?)?.toDouble() ?? 0,
        discountAmount: (json['discount_amount'] as num?)?.toDouble() ?? 0,
        totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
        paidAmount: (json['paid_amount'] as num?)?.toDouble() ?? 0,
        changeAmount: (json['change_amount'] as num?)?.toDouble() ?? 0,
        status: (json['status'] ?? 'completed') as String,
        paymentMethodName:
            (json['payment_method'] as Map<String, dynamic>?)?['name']
                    as String? ??
                '-',
        cashierName: (json['cashier_name'] ?? '-') as String,
        customerName: json['customer_name'] as String?,
        createdAt: json['created_at'] as String?,
        items: ((json['items'] as List?) ?? [])
            .map((e) =>
                TransactionDetailItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class CustomerItem {
  final int id;
  final String name;
  final String? phone;
  final int loyaltyPoints;

  const CustomerItem({
    required this.id,
    required this.name,
    this.phone,
    required this.loyaltyPoints,
  });

  factory CustomerItem.fromJson(Map<String, dynamic> json) => CustomerItem(
        id: (json['id'] as num).toInt(),
        name: (json['name'] ?? '') as String,
        phone: json['phone'] as String?,
        loyaltyPoints: (json['loyalty_points'] as num?)?.toInt() ?? 0,
      );
}

class HeldOrder {
  final String orderCode;
  final List<CartItem> items;
  final CustomerItem? customer;
  final bool memberPromoActive;
  final DateTime heldAt;

  const HeldOrder({
    required this.orderCode,
    required this.items,
    this.customer,
    required this.memberPromoActive,
    required this.heldAt,
  });

  int get totalItems => items.fold(0, (s, i) => s + i.quantity);
  double get subtotal => items.fold(0, (s, i) => s + i.subtotal);
  double get total =>
      memberPromoActive ? (subtotal * 0.85).roundToDouble() : subtotal;
}

class DynamicQrisData {
  final String payload;
  final String merchantName;
  final String merchantCity;
  final int amount;

  const DynamicQrisData({
    required this.payload,
    required this.merchantName,
    required this.merchantCity,
    required this.amount,
  });

  factory DynamicQrisData.fromJson(Map<String, dynamic> json) => DynamicQrisData(
        payload: (json['payload'] ?? '') as String,
        merchantName: (json['merchant_name'] ?? 'Merchant QRIS') as String,
        merchantCity: (json['merchant_city'] ?? '') as String,
        amount: (json['amount'] as num?)?.toInt() ?? 0,
      );
}

class VoucherItem {
  final int id;
  final String code;
  final String name;
  final String type; // 'percentage' | 'fixed'
  final double value;
  final double minOrderAmount;
  final double? maxDiscount;
  final int? maxUses;
  final int usedCount;

  const VoucherItem({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.value,
    this.minOrderAmount = 0,
    this.maxDiscount,
    this.maxUses,
    this.usedCount = 0,
  });

  bool get isPercentage => type == 'percentage';

  bool isEligible(double eligibleAmount) => eligibleAmount >= minOrderAmount;

  double calculateDiscount(double eligibleAmount) {
    if (!isEligible(eligibleAmount) || eligibleAmount <= 0) return 0;
    double raw = isPercentage ? (eligibleAmount * value / 100.0) : value;
    if (maxDiscount != null && maxDiscount! > 0 && raw > maxDiscount!) {
      raw = maxDiscount!;
    }
    return raw.clamp(0, eligibleAmount).roundToDouble();
  }

  factory VoucherItem.fromJson(Map<String, dynamic> json) => VoucherItem(
        id: (json['id'] as num).toInt(),
        code: (json['code'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        type: (json['type'] ?? 'fixed').toString(),
        value: (json['value'] as num?)?.toDouble() ?? 0,
        minOrderAmount: (json['min_order_amount'] as num?)?.toDouble() ?? 0,
        maxDiscount: (json['max_discount'] as num?)?.toDouble(),
        maxUses: (json['max_uses'] as num?)?.toInt(),
        usedCount: (json['used_count'] as num?)?.toInt() ?? 0,
      );
}

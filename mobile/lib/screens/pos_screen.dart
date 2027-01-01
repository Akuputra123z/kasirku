import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../widgets/ai_scan_sheet.dart';
import '../widgets/offline_queue_sheet.dart';
import '../widgets/pos_checkout_sheet.dart';
import '../widgets/pos_widgets.dart';
import 'scanner_screen.dart';

class PosScreen extends StatefulWidget {
  final VoidCallback? onOpenActiveOrderTab;
  final VoidCallback? onOpenShiftTab;
  final VoidCallback? onOpenProfileTab;
  final bool hideFloatingCartBar;

  const PosScreen({
    super.key,
    this.onOpenActiveOrderTab,
    this.onOpenShiftTab,
    this.onOpenProfileTab,
    this.hideFloatingCartBar = false,
  });

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  int? _selectedCategoryId;

  // Memoized filter cache agar tidak scan ulang daftar produk setiap build.
  List<ProductItem>? _lastProductsRef;
  String? _lastSearch;
  int? _lastCategoryId;
  List<ProductItem> _cachedFiltered = const [];

  List<ProductItem> _getFilteredProducts(List<ProductItem> products) {
    if (identical(products, _lastProductsRef) &&
        _search == _lastSearch &&
        _selectedCategoryId == _lastCategoryId) {
      return _cachedFiltered;
    }
    final query = _search.trim().toLowerCase();
    final result = products.where((p) {
      final matchesCat =
          _selectedCategoryId == null || p.categoryId == _selectedCategoryId;
      if (!matchesCat) return false;
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) ||
          (p.sku?.toLowerCase().contains(query) ?? false) ||
          (p.barcode?.toLowerCase().contains(query) ?? false);
    }).toList(growable: false);

    _lastProductsRef = products;
    _lastSearch = _search;
    _lastCategoryId = _selectedCategoryId;
    _cachedFiltered = result;
    return result;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showToast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: isError ? AppColors.danger : AppColors.navy,
        ),
      );
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const ScannerScreen(
          title: 'Scan Barcode Produk',
          subtitle: 'Arahkan kamera ke barcode atau SKU produk',
        ),
      ),
    );
    if (code == null || !mounted) return;

    final pos = context.read<PosProvider>();
    final match = await pos.findByBarcodeWithVariant(code);
    if (!mounted) return;

    if (match == null) {
      _showToast('Produk dengan barcode "$code" tidak ditemukan.', isError: true);
      return;
    }

    if (match.variant != null) {
      final err = pos.addToCart(match.product, variant: match.variant);
      if (err != null) {
        _showToast(err, isError: true);
      } else {
        HapticFeedback.lightImpact();
        _showToast(
          '${match.product.name} (${match.variant!.name}) masuk keranjang',
        );
      }
      return;
    }

    _onAddProduct(match.product);
  }

  Future<void> _scanWithAi() async {
    await runAiProductScanFlow(context, onToast: _showToast);
  }

  void _onAddProduct(ProductItem product) {
    if (product.variants.isNotEmpty) {
      _showVariantSheet(product);
      return;
    }
    final err = context.read<PosProvider>().addToCart(product);
    if (err != null) {
      _showToast(err, isError: true);
    }
  }

  void _showVariantSheet(ProductItem product) {
    final pos = context.read<PosProvider>();
    final initialQty = <int, int>{
      for (final v in product.variants)
        v.id: pos.quantityForVariant(product.id, v.id),
    };

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _PosVariantPickerSheet(
        product: product,
        initialQuantities: initialQty,
        onSave: (selections) {
          Navigator.pop(ctx);
          final warning = pos.setVariantQuantities(product, selections);
          if (warning != null && mounted) {
            _showToast(warning, isError: true);
          }
        },
      ),
    );
  }

  void _resetSearch() {
    _searchCtrl.clear();
    setState(() {
      _search = '';
      _selectedCategoryId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Selective subscriptions: perubahan keranjang TIDAK me-rebuild seluruh grid.
    final isLoading = context.select<PosProvider, bool>((p) => p.loading);
    final error = context.select<PosProvider, String?>((p) => p.error);
    final products =
        context.select<PosProvider, List<ProductItem>>((p) => p.products);
    final categories =
        context.select<PosProvider, List<CategoryItem>>((p) => p.categories);
    final hasActiveShift =
        context.select<PosProvider, bool>((p) => p.activeShift != null);
    final posStore = context.select<PosProvider, StoreInfo?>((p) => p.store);
    final authStore = context.select<AuthProvider, StoreInfo?>((a) => a.store);
    final userName =
        context.select<AuthProvider, String>((a) => a.user?.name ?? '');

    final store = posStore ?? authStore;
    final userInitial =
        (userName.trim().isNotEmpty ? userName.trim()[0] : 'K').toUpperCase();

    final filtered = _getFilteredProducts(products);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Stack(
            children: [
              Column(
                children: [
                  PosHeader(
                    storeName: store?.name ?? AppColors.brandName,
                    storeLogoUrl: store?.logoUrl,
                    userInitial: userInitial,
                    hasActiveShift: hasActiveShift,
                    onScanTap: _scanBarcode,
                    onAiScanTap: _scanWithAi,
                    onProfileTap: () => widget.onOpenProfileTab?.call(),
                  ),
                  if (!hasActiveShift && !isLoading)
                    Material(
                      color: AppColors.orangeSoft,
                      child: InkWell(
                        onTap: widget.onOpenShiftTab,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 960),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 16,
                                    color: AppColors.orange,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Shift belum dibuka — ketuk untuk buka shift kasir',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: AppColors.orange,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final contentWidth = constraints.maxWidth > 960
                            ? 960.0
                            : constraints.maxWidth;
                        final crossAxisCount = contentWidth >= 840
                            ? 4
                            : contentWidth >= 580
                                ? 3
                                : 2;
                        const spacing = 12.0;
                        const horizontalPad = 16.0;
                        final gridWidth = contentWidth - (horizontalPad * 2);
                        final cardWidth = (gridWidth -
                                (crossAxisCount - 1) * spacing) /
                            crossAxisCount;
                        final imageHeight = (cardWidth - 20) * 0.75;
                        // Tinggi pasti yang anti-overflow di HP 320px hingga desktop
                        final mainAxisExtent = imageHeight + 138;

                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 960),
                            child: RefreshIndicator(
                              color: AppColors.orange,
                              onRefresh: () =>
                                  context.read<PosProvider>().loadBootstrap(),
                              child: CustomScrollView(
                                cacheExtent: 600,
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                slivers: [
                                  const SliverToBoxAdapter(
                                    child: OfflineQueueBanner(),
                                  ),
                                  SliverToBoxAdapter(
                                    child: PosSearchBar(
                                      controller: _searchCtrl,
                                      onChanged: (v) =>
                                          setState(() => _search = v),
                                      onClear: () {
                                        _searchCtrl.clear();
                                        setState(() => _search = '');
                                      },
                                      onScanTap: _scanBarcode,
                                    ),
                                  ),
                                  SliverToBoxAdapter(
                                    child: PosCategoryBar(
                                      categories: categories,
                                      selectedCategoryId: _selectedCategoryId,
                                      onSelect: (id) => setState(
                                        () => _selectedCategoryId = id,
                                      ),
                                      onTogglePromo: () => context
                                          .read<PosProvider>()
                                          .toggleMemberPromo(),
                                    ),
                                  ),
                                  if (isLoading && products.isEmpty)
                                    SliverPadding(
                                      padding: const EdgeInsets.fromLTRB(
                                        horizontalPad,
                                        8,
                                        horizontalPad,
                                        24,
                                      ),
                                      sliver: SliverGrid.builder(
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: crossAxisCount,
                                          mainAxisExtent: mainAxisExtent,
                                          crossAxisSpacing: spacing,
                                          mainAxisSpacing: spacing,
                                        ),
                                        itemCount: crossAxisCount * 3,
                                        itemBuilder: (_, __) =>
                                            const _PosProductSkeletonCard(),
                                      ),
                                    )
                                  else if (error != null && products.isEmpty)
                                    SliverFillRemaining(
                                      hasScrollBody: false,
                                      child: Center(
                                        child: Padding(
                                          padding: const EdgeInsets.all(24),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                error,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: AppColors.slate600,
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              FilledButton(
                                                onPressed: () => context
                                                    .read<PosProvider>()
                                                    .loadBootstrap(),
                                                child: const Text('Coba Lagi'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (filtered.isEmpty)
                                    SliverToBoxAdapter(
                                      child:
                                          PosEmptyState(onReset: _resetSearch),
                                    )
                                  else
                                    SliverPadding(
                                      padding: EdgeInsets.fromLTRB(
                                        horizontalPad,
                                        8,
                                        horizontalPad,
                                        110 +
                                            MediaQuery.paddingOf(context)
                                                .bottom,
                                      ),
                                      sliver: SliverGrid.builder(
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: crossAxisCount,
                                          mainAxisExtent: mainAxisExtent,
                                          crossAxisSpacing: spacing,
                                          mainAxisSpacing: spacing,
                                        ),
                                        itemCount: filtered.length,
                                        itemBuilder: (_, index) {
                                          final product = filtered[index];
                                          return PosProductCard(
                                            product: product,
                                            onAddTap: () =>
                                                _onAddProduct(product),
                                            onIncrement: () {
                                              final err = context
                                                  .read<PosProvider>()
                                                  .addToCart(product);
                                              if (err != null) {
                                                _showToast(err, isError: true);
                                              }
                                            },
                                            onDecrement: () => context
                                                .read<PosProvider>()
                                                .updateQuantity(
                                                  '${product.id}_0',
                                                  -1,
                                                ),
                                          );
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              if (!widget.hideFloatingCartBar)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: MediaQuery.paddingOf(context).bottom,
                  child: PosFloatingCartBar(
                  onCheckoutTap: () {
                    if (widget.onOpenActiveOrderTab != null) {
                      widget.onOpenActiveOrderTab!();
                    } else {
                      showPosCheckoutSheet(
                        context,
                        onOpenShiftTab: widget.onOpenShiftTab,
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PosProductSkeletonCard extends StatelessWidget {
  const _PosProductSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.slate100,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 13,
            decoration: BoxDecoration(
              color: AppColors.slate100,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 6),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: 0.6,
            child: Container(
              height: 13,
              decoration: BoxDecoration(
                color: AppColors.slate100,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
          const Spacer(),
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.slate50,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fast Multi-Variant Picker untuk Kasir POS:
/// - Kasir bisa memilih beberapa varian sekaligus dalam 1x buka sheet
/// - Sinkron dengan qty keranjang yang sudah ada
/// - Menampilkan stok per varian + satuan + selisih harga + subtotal live
class _PosVariantPickerSheet extends StatefulWidget {
  final ProductItem product;
  final Map<int, int> initialQuantities;
  final ValueChanged<Map<int, int>> onSave;

  const _PosVariantPickerSheet({
    required this.product,
    required this.initialQuantities,
    required this.onSave,
  });

  @override
  State<_PosVariantPickerSheet> createState() => _PosVariantPickerSheetState();
}

class _PosVariantPickerSheetState extends State<_PosVariantPickerSheet> {
  late final Map<int, int> _qtyByVariantId;
  late final bool _hadInitialSelection;

  @override
  void initState() {
    super.initState();
    _qtyByVariantId = Map<int, int>.from(widget.initialQuantities);
    _hadInitialSelection = _qtyByVariantId.values.any((q) => q > 0);
  }

  int _maxStockFor(ProductVariantItem v) =>
      v.stock < widget.product.stock ? v.stock : widget.product.stock;

  int get _totalSelectedQty =>
      _qtyByVariantId.values.fold<int>(0, (sum, q) => sum + q);

  double get _totalSelectedAmount {
    var total = 0.0;
    for (final v in widget.product.variants) {
      final q = _qtyByVariantId[v.id] ?? 0;
      if (q > 0) {
        total += (widget.product.price + v.additionalPrice) * q;
      }
    }
    return total;
  }

  void _setQty(ProductVariantItem variant, int nextQty) {
    final maxStock = _maxStockFor(variant);
    final clamped = nextQty.clamp(0, maxStock);
    if ((_qtyByVariantId[variant.id] ?? 0) == clamped) return;
    HapticFeedback.selectionClick();
    setState(() => _qtyByVariantId[variant.id] = clamped);
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final totalQty = _totalSelectedQty;
    final totalAmount = _totalSelectedAmount;
    final maxListHeight = MediaQuery.sizeOf(context).height * 0.48;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Product Header
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 52,
                    height: 52,
                    color: AppColors.slate100,
                    child: product.imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: product.imageUrl!,
                            fit: BoxFit.cover,
                            memCacheWidth: 160,
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.inventory_2_outlined,
                              color: AppColors.slate400,
                            ),
                          )
                        : const Icon(
                            Icons.inventory_2_outlined,
                            color: AppColors.slate400,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Mulai ${formatRupiah(product.price)}/${product.unit}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.slate100,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${product.variants.length} varian',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (totalQty > 0)
                  TextButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        for (final v in product.variants) {
                          _qtyByVariantId[v.id] = 0;
                        }
                      });
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text(
                      'Reset',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 10),

            // Scrollable Variant List
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxListHeight),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: product.variants.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final variant = product.variants[index];
                  final maxStock = _maxStockFor(variant);
                  final available = maxStock > 0;
                  final qty = _qtyByVariantId[variant.id] ?? 0;
                  final unitPrice = product.price + variant.additionalPrice;

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: qty > 0
                          ? AppColors.navy.withValues(alpha: 0.04)
                          : (available ? Colors.white : AppColors.slate50),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: qty > 0 ? AppColors.navy : AppColors.border,
                        width: qty > 0 ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      variant.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: available
                                            ? AppColors.navy
                                            : AppColors.slate400,
                                      ),
                                    ),
                                  ),
                                  if (variant.additionalPrice > 0) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.orangeSoft,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '+${formatRupiah(variant.additionalPrice)}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Text(
                                    formatRupiah(unitPrice),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: available
                                          ? AppColors.navy
                                          : AppColors.slate400,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    available
                                        ? '• Stok $maxStock ${product.unit}'
                                        : '• HABIS',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: !available
                                          ? AppColors.danger
                                          : (maxStock <= 5
                                              ? AppColors.orange
                                              : AppColors.slate500),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (!available)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.slate100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Habis',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate400,
                              ),
                            ),
                          )
                        else if (qty == 0)
                          Material(
                            color: AppColors.navy,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _setQty(variant, 1),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Text(
                                  '+ Tambah',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.navy.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _VariantStepBtn(
                                  icon: Icons.remove_rounded,
                                  onTap: () => _setQty(variant, qty - 1),
                                ),
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '$qty',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.navy,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                _VariantStepBtn(
                                  icon: Icons.add_rounded,
                                  filled: true,
                                  enabled: qty < maxStock,
                                  onTap: () => _setQty(variant, qty + 1),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 14),

            // Primary Save / Confirm Button
            FilledButton(
              onPressed: (totalQty == 0 && !_hadInitialSelection)
                  ? null
                  : () => widget.onSave(_qtyByVariantId),
              style: FilledButton.styleFrom(
                backgroundColor:
                    totalQty == 0 ? AppColors.danger : AppColors.navy,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.slate200,
                disabledForegroundColor: AppColors.slate400,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                totalQty == 0
                    ? (_hadInitialSelection
                        ? 'Hapus dari Keranjang'
                        : 'Pilih minimal 1 varian')
                    : 'Simpan ($totalQty ${product.unit} • ${formatRupiah(totalAmount)})',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VariantStepBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;
  final bool enabled;

  const _VariantStepBtn({
    required this.icon,
    required this.onTap,
    this.filled = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: !enabled
          ? AppColors.slate100
          : (filled ? AppColors.navy : AppColors.slate50),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(
            icon,
            size: 16,
            color: !enabled
                ? AppColors.slate300
                : (filled ? Colors.white : AppColors.navy),
          ),
        ),
      ),
    );
  }
}

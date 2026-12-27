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
    final product = await pos.findByBarcode(code);
    if (!mounted) return;

    if (product == null) {
      _showToast('Produk dengan barcode "$code" tidak ditemukan.', isError: true);
      return;
    }

    _onAddProduct(product);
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
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pilih Varian — ${product.name}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 12),
              ...product.variants.map((variant) {
                final price = product.price + variant.additionalPrice;
                final available = variant.stock > 0 && product.stock > 0;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    variant.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.navy,
                    ),
                  ),
                  subtitle: Text(
                    'Stok: ${variant.stock}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Text(
                    formatRupiah(price),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.orange,
                    ),
                  ),
                  enabled: available,
                  onTap: () {
                    Navigator.pop(ctx);
                    final err = context
                        .read<PosProvider>()
                        .addToCart(product, variant: variant);
                    if (err != null && mounted) {
                      _showToast(err, isError: true);
                    }
                  },
                );
              }),
            ],
          ),
        ),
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

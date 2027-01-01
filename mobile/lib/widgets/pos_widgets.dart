import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';

class PosHeader extends StatelessWidget {
  final String storeName;
  final String? storeLogoUrl;
  final String userInitial;
  final bool hasActiveShift;
  final VoidCallback onScanTap;
  final VoidCallback? onAiScanTap;
  final VoidCallback onProfileTap;

  const PosHeader({
    super.key,
    required this.storeName,
    this.storeLogoUrl,
    required this.userInitial,
    required this.hasActiveShift,
    required this.onScanTap,
    this.onAiScanTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: SizedBox(
              height: 58,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.navy,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            clipBehavior: Clip.antiAlias,
                            alignment: Alignment.center,
                            child: storeLogoUrl != null &&
                                    storeLogoUrl!.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: storeLogoUrl!,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 96,
                                    placeholder: (_, __) => const Icon(
                                      Icons.point_of_sale_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    errorWidget: (_, __, ___) => const Icon(
                                      Icons.point_of_sale_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  )
                                : const Icon(
                                    Icons.point_of_sale_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Kasir',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: AppColors.navy,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: hasActiveShift
                                            ? AppColors.green
                                            : AppColors.amber,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        storeName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.slate500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onAiScanTap != null) ...[
                          Tooltip(
                            message: 'AI Kamera Foto Barang',
                            child: Material(
                              color: AppColors.navy,
                              shape: const StadiumBorder(),
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: onAiScanTap,
                                child: const SizedBox(
                                  height: 40,
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 16,
                                          color: AppColors.amber,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'AI Foto',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Material(
                          color: AppColors.slate100,
                          shape: const CircleBorder(
                            side: BorderSide(color: AppColors.border),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onProfileTap,
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Center(
                                child: Text(
                                  userInitial,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PosSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onScanTap;

  const PosSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.onScanTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: const TextStyle(
          fontSize: 14,
          color: AppColors.navy,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: 'Cari produk, SKU, atau scan barcode...',
          hintStyle: const TextStyle(fontSize: 13.5, color: AppColors.slate400),
          isDense: true,
          filled: true,
          fillColor: AppColors.slate50,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 11,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.slate500,
          ),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (controller.text.isNotEmpty)
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.slate400,
                  ),
                  onPressed: onClear,
                  splashRadius: 20,
                ),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: IconButton(
                  tooltip: 'Pindai Barcode',
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 21,
                    color: AppColors.navy,
                  ),
                  onPressed: onScanTap,
                  splashRadius: 22,
                ),
              ),
            ],
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.navy, width: 1.5),
          ),
        ),
      ),
    );
  }
}

class PosCategoryBar extends StatelessWidget {
  final List<CategoryItem> categories;
  final int? selectedCategoryId;
  final ValueChanged<int?> onSelect;
  final VoidCallback? onTogglePromo;

  const PosCategoryBar({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelect,
    this.onTogglePromo,
  });

  static IconData _iconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('kopi') ||
        lower.contains('minum') ||
        lower.contains('tea') ||
        lower.contains('drink')) {
      return Icons.local_cafe_outlined;
    }
    if (lower.contains('makan') ||
        lower.contains('snack') ||
        lower.contains('pastry') ||
        lower.contains('kuliner')) {
      return Icons.restaurant_outlined;
    }
    if (lower.contains('buah') || lower.contains('sayur')) {
      return Icons.eco_outlined;
    }
    if (lower.contains('elektronik') ||
        lower.contains('gadget') ||
        lower.contains('laptop') ||
        lower.contains('keyboard')) {
      return Icons.devices_outlined;
    }
    if (lower.contains('fashion') ||
        lower.contains('baju') ||
        lower.contains('batik') ||
        lower.contains('tas')) {
      return Icons.checkroom_outlined;
    }
    return Icons.category_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final promoActive = onTogglePromo != null
        ? context.select<PosProvider, bool>((p) => p.memberPromoActive)
        : false;
    final hasPromoChip = onTogglePromo != null;
    final totalCount = categories.length + 1 + (hasPromoChip ? 1 : 0);

    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        itemCount: totalCount,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          if (hasPromoChip && index == 0) {
            return Material(
              color: promoActive
                  ? AppColors.green
                  : AppColors.amber.withValues(alpha: 0.14),
              shape: StadiumBorder(
                side: BorderSide(
                  color: promoActive
                      ? AppColors.green
                      : AppColors.amber.withValues(alpha: 0.55),
                  width: 1,
                ),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onTogglePromo,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        promoActive
                            ? Icons.check_circle_rounded
                            : Icons.loyalty_outlined,
                        size: 15,
                        color: promoActive ? Colors.white : AppColors.navy,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        promoActive ? 'Member 15% Aktif' : 'Member 15%',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: promoActive ? Colors.white : AppColors.navy,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final catIndex = hasPromoChip ? index - 1 : index;
          final isAll = catIndex == 0;
          final cat = isAll ? null : categories[catIndex - 1];
          final selected = isAll
              ? selectedCategoryId == null
              : selectedCategoryId == cat!.id;

          return Material(
            color: selected ? AppColors.navy : Colors.white,
            shape: StadiumBorder(
              side: selected
                  ? BorderSide.none
                  : const BorderSide(color: AppColors.border, width: 1),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onSelect(isAll ? null : cat!.id),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isAll
                          ? Icons.apps_rounded
                          : _iconForCategory(cat!.name),
                      size: 15,
                      color: selected ? AppColors.amber : AppColors.slate500,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAll ? 'Semua' : cat!.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? Colors.white : AppColors.slate600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class PosPromoStrip extends StatelessWidget {
  final VoidCallback onTogglePromo;

  const PosPromoStrip({super.key, required this.onTogglePromo});

  @override
  Widget build(BuildContext context) {
    final isActive =
        context.select<PosProvider, bool>((p) => p.memberPromoActive);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? AppColors.greenSoft : AppColors.orangeSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive
                ? AppColors.green.withValues(alpha: 0.25)
                : AppColors.orangeBorder,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.loyalty_outlined,
              size: 18,
              color: isActive ? AppColors.green : AppColors.orange,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Diskon Member 15%',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.navy,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: isActive ? AppColors.green : AppColors.orange,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onTogglePromo,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isActive ? 'Aktif' : 'Terapkan',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PosProductCard extends StatelessWidget {
  final ProductItem product;
  final VoidCallback onAddTap;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  const PosProductCard({
    super.key,
    required this.product,
    required this.onAddTap,
    required this.onIncrement,
    required this.onDecrement,
  });

  @override
  Widget build(BuildContext context) {
    // Granular rebuild: kartu ini HANYA rebuild jika jumlah item produk ini berubah.
    final qty = context.select<PosProvider, int>(
      (p) => p.quantityForProduct(product.id),
    );
    final outOfStock = product.stock <= 0;
    final hasVariants = product.variants.isNotEmpty;

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: qty > 0 ? AppColors.navy : AppColors.border,
          width: qty > 0 ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: outOfStock ? null : onAddTap,
        splashColor: AppColors.navy.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        color: AppColors.slate50,
                        child: product.imageUrl != null
                            ? CachedNetworkImage(
                                imageUrl: product.imageUrl!,
                                fit: BoxFit.cover,
                                memCacheWidth: 320,
                                maxWidthDiskCache: 400,
                                fadeInDuration:
                                    const Duration(milliseconds: 120),
                                fadeOutDuration: Duration.zero,
                                placeholder: (_, __) => const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 28,
                                  color: AppColors.slate300,
                                ),
                                errorWidget: (_, __, ___) => const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 30,
                                  color: AppColors.slate300,
                                ),
                              )
                            : const Icon(
                                Icons.inventory_2_outlined,
                                size: 30,
                                color: AppColors.slate300,
                              ),
                      ),
                    ),
                    if (qty > 0 && !outOfStock)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 24),
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          decoration: BoxDecoration(
                            color: AppColors.navy,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$qty',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    if (outOfStock)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Text(
                              'HABIS',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        color: AppColors.navy,
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            formatRupiah(product.price),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.navy,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          hasVariants
                              ? '• ${product.variants.length} varian'
                              : '• ${product.stock} ${product.unit}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: !hasVariants && product.stock <= 5
                                ? AppColors.orange
                                : AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (outOfStock)
                Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.slate100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Stok Habis',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate400,
                    ),
                  ),
                )
              else if (qty == 0 || hasVariants)
                Material(
                  color: qty > 0
                      ? AppColors.amber.withValues(alpha: 0.16)
                      : AppColors.slate50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: qty > 0 ? AppColors.amber : AppColors.border,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onAddTap,
                    child: SizedBox(
                      height: 40,
                      child: Center(
                        child: Text(
                          qty > 0
                              ? '$qty dipilih • Varian'
                              : (hasVariants ? '+ Varian' : '+ Tambah'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.navy.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _StepperCircleButton(
                        icon: Icons.remove_rounded,
                        backgroundColor: Colors.white,
                        iconColor: AppColors.navy,
                        onTap: onDecrement,
                      ),
                      Text(
                        '$qty',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      _StepperCircleButton(
                        icon: Icons.add_rounded,
                        backgroundColor: AppColors.navy,
                        iconColor: Colors.white,
                        onTap: onIncrement,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperCircleButton extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _StepperCircleButton({
    required this.icon,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 18, color: iconColor),
        ),
      ),
    );
  }
}

class PosFloatingCartBar extends StatelessWidget {
  final VoidCallback onCheckoutTap;

  const PosFloatingCartBar({super.key, required this.onCheckoutTap});

  @override
  Widget build(BuildContext context) {
    final totalItems = context.select<PosProvider, int>((p) => p.totalItems);
    final total = context.select<PosProvider, double>((p) => p.total);
    final visible = totalItems > 0;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        offset: visible ? Offset.zero : const Offset(0, 1.4),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: visible ? 1 : 0,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Material(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(18),
                  elevation: 8,
                  shadowColor: const Color(0x33131A38),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: onCheckoutTap,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                      child: Row(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.shopping_bag_outlined,
                                  color: AppColors.amber,
                                  size: 20,
                                ),
                              ),
                              Positioned(
                                top: -5,
                                right: -5,
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minWidth: 19),
                                  height: 19,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 5),
                                  decoration: BoxDecoration(
                                    color: AppColors.amber,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '$totalItems',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$totalItems Item dipilih',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.slate300,
                                  ),
                                ),
                                Text(
                                  formatRupiah(total),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                    color: Colors.white,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: AppColors.amber,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Bayar',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navy,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                  color: AppColors.navy,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PosEmptyState extends StatelessWidget {
  final VoidCallback onReset;

  const PosEmptyState({super.key, required this.onReset});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.slate100,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              size: 24,
              color: AppColors.slate400,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Produk tidak ditemukan',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Periksa kata kunci pencarian atau pindai barcode.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.slate500),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onReset,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            child: const Text('Tampilkan Semua'),
          ),
        ],
      ),
    );
  }
}

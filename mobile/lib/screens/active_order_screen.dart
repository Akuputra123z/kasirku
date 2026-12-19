import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../widgets/pos_checkout_sheet.dart';
import 'scanner_screen.dart';

class ActiveOrderScreen extends StatelessWidget {
  final VoidCallback onOpenCatalogTab;
  final VoidCallback onOpenShiftTab;
  final VoidCallback onOpenProfile;

  const ActiveOrderScreen({
    super.key,
    required this.onOpenCatalogTab,
    required this.onOpenShiftTab,
    required this.onOpenProfile,
  });

  void _showToast(BuildContext context, String message,
      {bool isError = false}) {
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

  Future<void> _scanAndAdd(BuildContext context) async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const ScannerScreen(
          title: 'Scan Barcode Produk',
          subtitle: 'Tambahkan produk langsung ke pesanan aktif',
        ),
      ),
    );
    if (code == null || !context.mounted) return;

    final pos = context.read<PosProvider>();
    final product = await pos.findByBarcode(code);
    if (!context.mounted) return;

    if (product == null) {
      _showToast(
        context,
        'Produk dengan barcode "$code" tidak ditemukan.',
        isError: true,
      );
      return;
    }

    final err = pos.addToCart(product);
    if (err != null) {
      _showToast(context, err, isError: true);
    } else {
      _showToast(context, '${product.name} ditambahkan ke keranjang.');
    }
  }

  void _openCustomerPicker(BuildContext context) {
    final pos = context.read<PosProvider>();

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          initialChildSize: 0.55,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          expand: false,
          builder: (_, scrollCtrl) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pilih Pelanggan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(
                    controller: scrollCtrl,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: AppColors.slate100,
                          child: Icon(
                            Icons.person_outline,
                            color: AppColors.slate600,
                          ),
                        ),
                        title: const Text(
                          'Pelanggan Umum',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text('Walk-in Counter'),
                        trailing: pos.selectedCustomer == null
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppColors.orange,
                              )
                            : null,
                        onTap: () {
                          pos.selectCustomer(null);
                          Navigator.pop(ctx);
                        },
                      ),
                      if (pos.customers.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'Belum ada member pelanggan terdaftar di toko ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.slate500,
                            ),
                          ),
                        )
                      else
                        ...pos.customers.map((customer) {
                          final selected =
                              pos.selectedCustomer?.id == customer.id;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: AppColors.orangeSoft,
                              child: Text(
                                (customer.name.isNotEmpty
                                        ? customer.name[0]
                                        : 'P')
                                    .toUpperCase(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orange,
                                ),
                              ),
                            ),
                            title: Text(
                              customer.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${customer.phone ?? 'Member'} • ${customer.loyaltyPoints} pts',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: selected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.orange,
                                  )
                                : null,
                            onTap: () {
                              pos.selectCustomer(customer);
                              Navigator.pop(ctx);
                            },
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClearCart(BuildContext context) async {
    final pos = context.read<PosProvider>();
    if (pos.cart.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Kosongkan Keranjang?',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Semua item pada pesanan aktif saat ini akan dihapus.',
          style: TextStyle(color: AppColors.slate600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      pos.clearCart();
      _showToast(context, 'Keranjang berhasil dikosongkan.');
    }
  }

  void _holdOrder(BuildContext context) {
    final pos = context.read<PosProvider>();
    final code = pos.holdCurrentOrder();
    if (code != null) {
      _showToast(
        context,
        'Pesanan #$code ditahan sementara. Ketuk antrean di atas untuk melanjutkan.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pos = context.watch<PosProvider>();
    final auth = context.watch<AuthProvider>();
    final userInitial = (auth.user?.name.trim().isNotEmpty == true
            ? auth.user!.name.trim()[0]
            : 'K')
        .toUpperCase();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(65),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 64,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ORDER #${pos.activeOrderCode}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                                color: AppColors.slate500,
                              ),
                            ),
                            const Text(
                              'Pesanan Aktif',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            color: Colors.white,
                            shape: const CircleBorder(
                              side: BorderSide(color: AppColors.border),
                            ),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _scanAndAdd(context),
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 20,
                                  color: AppColors.navy,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: onOpenProfile,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: AppColors.orangeSoft,
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: AppColors.orangeBorder),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                userInitial,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.orange,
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
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Antrean Pesanan Ditahan (Hold Orders)
                  if (pos.heldOrders.isNotEmpty) ...[
                    _HeldOrdersStrip(
                      orders: pos.heldOrders,
                      onResume: (idx) {
                        pos.resumeHeldOrder(idx);
                        _showToast(context, 'Pesanan ditahan dibuka kembali.');
                      },
                      onDelete: (idx) => pos.deleteHeldOrder(idx),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Compact Customer Row
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 20,
                          color: AppColors.slate500,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pos.selectedCustomer != null
                                    ? '${pos.selectedCustomer!.name} (Member)'
                                    : 'Pelanggan Umum',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                pos.selectedCustomer != null
                                    ? 'Walk-in Counter • ${pos.selectedCustomer!.loyaltyPoints} pts'
                                    : 'Walk-in Counter',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.slate500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => _openCustomerPicker(context),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.orange,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Ganti',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Cart Section Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Keranjang Belanja',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.slate100,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${pos.totalItems}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (pos.cart.isNotEmpty)
                        TextButton(
                          onPressed: () => _confirmClearCart(context),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFBA1A1A),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Kosongkan',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Clean List-Style Cart Items
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: pos.cart.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 42,
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.remove_shopping_cart_outlined,
                                  size: 40,
                                  color: AppColors.slate300,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Keranjang Bersih',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Siap untuk transaksi selanjutnya. Pindai barcode atau pilih dari katalog.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.slate500,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: onOpenCatalogTab,
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 10,
                                    ),
                                  ),
                                  child: const Text('Pilih dari Katalog'),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: pos.cart.length,
                            separatorBuilder: (_, __) => const Divider(
                              height: 1,
                              color: AppColors.border,
                            ),
                            itemBuilder: (_, index) {
                              final item = pos.cart[index];
                              return Dismissible(
                                key: ValueKey(item.key),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  color: const Color(0xFFBA1A1A),
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  child: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: Colors.white,
                                  ),
                                ),
                                onDismissed: (_) => pos.removeItem(item.key),
                                child: _CartItemRow(
                                  item: item,
                                  onDecrement: () =>
                                      pos.updateQuantity(item.key, -1),
                                  onIncrement: () {
                                    if (item.quantity >= item.maxStock) {
                                      _showToast(
                                        context,
                                        'Stok maksimal tersisa ${item.maxStock}.',
                                        isError: true,
                                      );
                                      return;
                                    }
                                    pos.updateQuantity(item.key, 1);
                                  },
                                ),
                              );
                            },
                          ),
                  ),

                  if (pos.cart.isNotEmpty) ...[
                    const SizedBox(height: 18),

                    // Minimal Summary Section
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Subtotal (${pos.totalItems} Item)',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.slate500,
                                ),
                              ),
                              Text(
                                formatRupiah(pos.subtotal),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.navy,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: pos.toggleMemberPromo,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Diskon Member (15%)',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: pos.memberPromoActive
                                            ? AppColors.green
                                            : AppColors.slate500,
                                        fontWeight: pos.memberPromoActive
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pos.memberPromoActive
                                            ? AppColors.greenSoft
                                            : AppColors.orangeSoft,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        pos.memberPromoActive
                                            ? 'Aktif'
                                            : 'Terapkan',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: pos.memberPromoActive
                                              ? AppColors.green
                                              : AppColors.orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  pos.discount > 0
                                      ? '-${formatRupiah(pos.discount)}'
                                      : 'Rp 0',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: pos.discount > 0
                                        ? AppColors.green
                                        : AppColors.slate400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Divider(height: 1, color: AppColors.border),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              const Text(
                                'Total Akhir',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy,
                                ),
                              ),
                              Text(
                                formatRupiah(pos.total),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navy,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Clean Action Buttons
                    OutlinedButton(
                      onPressed: () => _holdOrder(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.navy,
                        side: const BorderSide(color: AppColors.border),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Tahan Pesanan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: () => showPosCheckoutSheet(
                        context,
                        onOpenShiftTab: onOpenShiftTab,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.orange,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Lanjut ke Pembayaran • ${formatRupiah(pos.total)}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CartItemRow extends StatelessWidget {
  final CartItem item;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _CartItemRow({
    required this.item,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.slate50,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: item.product.imageUrl != null
                  ? CachedNetworkImage(
                      imageUrl: item.product.imageUrl!,
                      fit: BoxFit.cover,
                      memCacheWidth: 160,
                      placeholder: (_, __) => const Icon(
                        Icons.inventory_2_outlined,
                        size: 22,
                        color: AppColors.slate300,
                      ),
                      errorWidget: (_, __, ___) => const Icon(
                        Icons.inventory_2_outlined,
                        size: 22,
                        color: AppColors.slate300,
                      ),
                    )
                  : const Icon(
                      Icons.inventory_2_outlined,
                      size: 22,
                      color: AppColors.slate300,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.variant != null
                      ? '${item.variant!.name} • ${formatRupiah(item.unitPrice)}'
                      : formatRupiah(item.unitPrice),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.slate500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatRupiah(item.subtotal),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: Colors.white,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.border),
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onDecrement,
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: Icon(
                      Icons.remove_rounded,
                      size: 15,
                      color: AppColors.navy,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 28,
                child: Text(
                  '${item.quantity}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ),
              Material(
                color: AppColors.orange,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onIncrement,
                  child: const SizedBox(
                    width: 28,
                    height: 28,
                    child: Icon(
                      Icons.add_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeldOrdersStrip extends StatelessWidget {
  final List<HeldOrder> orders;
  final ValueChanged<int> onResume;
  final ValueChanged<int> onDelete;

  const _HeldOrdersStrip({
    required this.orders,
    required this.onResume,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.orangeSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.orangeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.pause_circle_outline_rounded,
                size: 18,
                color: AppColors.orange,
              ),
              const SizedBox(width: 6),
              Text(
                'Pesanan Ditahan (${orders.length})',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final held = orders[i];
                return InkWell(
                  onTap: () => onResume(i),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.orangeBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '#${held.orderCode} • ${held.totalItems} item',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                            Text(
                              formatRupiah(held.total),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.orange,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => onDelete(i),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: AppColors.slate400,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

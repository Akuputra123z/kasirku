import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/business_category.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../utils/form_feedback.dart';
import 'scanner_screen.dart';

class _CatalogVariant {
  final int? id;
  final String name;
  final String? sku;
  final double additionalPrice;
  final int stock;

  const _CatalogVariant({
    this.id,
    required this.name,
    this.sku,
    required this.additionalPrice,
    required this.stock,
  });

  factory _CatalogVariant.fromJson(Map<String, dynamic> j) => _CatalogVariant(
        id: (j['id'] as num?)?.toInt(),
        name: (j['name'] ?? '') as String,
        sku: j['sku'] as String?,
        additionalPrice: (j['additional_price'] as num?)?.toDouble() ?? 0,
        stock: (j['stock'] as num?)?.toInt() ?? 0,
      );
}

class _StockMovementSummary {
  final int id;
  final String type;
  final int quantity;
  final int stockBefore;
  final int stockAfter;
  final String reason;
  final String notes;
  final String userName;
  final String? createdAt;

  const _StockMovementSummary({
    required this.id,
    required this.type,
    required this.quantity,
    required this.stockBefore,
    required this.stockAfter,
    required this.reason,
    required this.notes,
    required this.userName,
    this.createdAt,
  });

  factory _StockMovementSummary.fromJson(Map<String, dynamic> j) =>
      _StockMovementSummary(
        id: (j['id'] as num).toInt(),
        type: (j['type'] ?? 'in') as String,
        quantity: (j['quantity'] as num?)?.toInt() ?? 0,
        stockBefore: (j['stock_before'] as num?)?.toInt() ?? 0,
        stockAfter: (j['stock_after'] as num?)?.toInt() ?? 0,
        reason: (j['reason'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        userName: (j['user_name'] ?? 'Sistem') as String,
        createdAt: j['created_at'] as String?,
      );
}

class _VariantDraft {
  final int? id;
  final TextEditingController nameCtrl;
  final TextEditingController addPriceCtrl;
  final TextEditingController stockCtrl;

  _VariantDraft({
    this.id,
    String name = '',
    double additionalPrice = 0,
    int stock = 0,
  })  : nameCtrl = TextEditingController(text: name),
        addPriceCtrl = TextEditingController(
          text: additionalPrice > 0 ? additionalPrice.toStringAsFixed(0) : '',
        ),
        stockCtrl = TextEditingController(text: '$stock');

  void dispose() {
    nameCtrl.dispose();
    addPriceCtrl.dispose();
    stockCtrl.dispose();
  }
}

class _CatalogProduct {
  final int id;
  final String name;
  final String sku;
  final String? barcode;
  final String description;
  final double price;
  final double costPrice;
  final int stock;
  final String unit;
  final int? categoryId;
  final String categoryName;
  final int? brandId;
  final String brandName;
  final String status;
  final String? imageUrl;
  final List<_CatalogVariant> variants;

  const _CatalogProduct({
    required this.id,
    required this.name,
    required this.sku,
    this.barcode,
    required this.description,
    required this.price,
    required this.costPrice,
    required this.stock,
    this.unit = 'pcs',
    this.categoryId,
    required this.categoryName,
    this.brandId,
    required this.brandName,
    required this.status,
    this.imageUrl,
    this.variants = const [],
  });

  factory _CatalogProduct.fromJson(Map<String, dynamic> j) => _CatalogProduct(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '') as String,
        sku: (j['sku'] ?? '') as String,
        barcode: j['barcode'] as String?,
        description: (j['description'] ?? '') as String,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        costPrice: (j['cost_price'] as num?)?.toDouble() ?? 0,
        stock: (j['stock'] as num?)?.toInt() ?? 0,
        unit: ((j['unit'] as String?)?.trim().isNotEmpty == true)
            ? (j['unit'] as String).trim()
            : 'pcs',
        categoryId: (j['category_id'] as num?)?.toInt(),
        categoryName: (j['category_name'] ?? 'Tanpa Kategori') as String,
        brandId: (j['brand_id'] as num?)?.toInt(),
        brandName: (j['brand_name'] ?? 'Tanpa Brand') as String,
        status: (j['status'] ?? 'active') as String,
        imageUrl: j['image_url'] as String?,
        variants: ((j['variants'] as List?) ?? [])
            .map((e) => _CatalogVariant.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class _CatalogTaxonomy {
  final int id;
  final String name;
  final String description;
  final int productsCount;

  const _CatalogTaxonomy({
    required this.id,
    required this.name,
    required this.description,
    required this.productsCount,
  });

  factory _CatalogTaxonomy.fromJson(Map<String, dynamic> j) => _CatalogTaxonomy(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        productsCount: (j['products_count'] as num?)?.toInt() ?? 0,
      );
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  static const _ink = AppColors.ink;
  static const _forest = AppColors.navy;
  static const _paper = AppColors.paper;

  late int _tab = widget.initialTab;
  bool _loading = true;
  String? _error;
  String _query = '';
  int? _filterCategoryId;
  final _searchCtrl = TextEditingController();

  List<_CatalogProduct> _products = [];
  List<_CatalogTaxonomy> _categories = [];
  List<_CatalogTaxonomy> _brands = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool syncPos = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await context.read<AuthProvider>().api.get('/catalog');
      if (!mounted) return;
      setState(() {
        _products = ((res['products'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(_CatalogProduct.fromJson)
            .toList();
        _categories = ((res['categories'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(_CatalogTaxonomy.fromJson)
            .toList();
        _brands = ((res['brands'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(_CatalogTaxonomy.fromJson)
            .toList();
        _loading = false;
      });
      if (syncPos && mounted) {
        context.read<PosProvider>().loadBootstrap();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: isError ? AppColors.danger : _ink,
        ),
      );
  }

  List<_CatalogProduct> get _filteredProducts {
    final q = _query.trim().toLowerCase();
    return _products.where((p) {
      if (_filterCategoryId != null && p.categoryId != _filterCategoryId) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q) ||
          (p.barcode?.toLowerCase().contains(q) ?? false) ||
          p.categoryName.toLowerCase().contains(q) ||
          p.brandName.toLowerCase().contains(q);
    }).toList();
  }

  List<_CatalogTaxonomy> get _filteredCategories {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _categories;
    return _categories
        .where((c) => c.name.toLowerCase().contains(q))
        .toList();
  }

  List<_CatalogTaxonomy> get _filteredBrands {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _brands;
    return _brands.where((b) => b.name.toLowerCase().contains(q)).toList();
  }

  void _onPrimaryAdd() {
    if (_tab == 0) {
      _openProductForm();
    } else if (_tab == 1) {
      _openTaxonomyForm(isBrand: false);
    } else {
      _openTaxonomyForm(isBrand: true);
    }
  }

  Future<void> _openProductForm({_CatalogProduct? editing}) async {
    final store =
        context.read<PosProvider>().store ?? context.read<AuthProvider>().store;
    final bizCat = BusinessCategories.byKey(store?.businessCategory);

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final priceCtrl = TextEditingController(
      text: editing != null ? editing.price.toStringAsFixed(0) : '',
    );
    final costCtrl = TextEditingController(
      text: editing != null && editing.costPrice > 0
          ? editing.costPrice.toStringAsFixed(0)
          : '',
    );
    final stockCtrl = TextEditingController(
      text: editing != null
          ? '${editing.stock}'
          : (bizCat.isServiceBased ? '999' : '0'),
    );
    final unitCtrl = TextEditingController(
      text: editing?.unit ?? bizCat.defaultUnits.first,
    );
    final skuCtrl = TextEditingController(text: editing?.sku ?? '');
    final barcodeCtrl = TextEditingController(text: editing?.barcode ?? '');
    final descCtrl = TextEditingController(text: editing?.description ?? '');
    final variantDrafts = <_VariantDraft>[
      if (editing != null)
        for (final v in editing.variants)
          _VariantDraft(
            id: v.id,
            name: v.name,
            additionalPrice: v.additionalPrice,
            stock: v.stock,
          ),
    ];
    final disposedVariantDrafts = <_VariantDraft>[];

    int? selectedCatId = editing?.categoryId;
    int? selectedBrandId = editing?.brandId;
    bool isActive = (editing?.status ?? 'active') == 'active';
    bool saving = false;
    String? submitError;
    final imagePicker = ImagePicker();
    Uint8List? pickedImageBytes;
    String? pickedImageName;
    bool removeImage = false;
    bool addingNewCategory = false;
    bool addingNewBrand = false;
    bool creatingTaxonomy = false;
    final newCatCtrl = TextEditingController();
    final newBrandCtrl = TextEditingController();

    if (selectedCatId != null &&
        !_categories.any((c) => c.id == selectedCatId)) {
      selectedCatId = null;
    }
    if (selectedBrandId != null &&
        !_brands.any((b) => b.id == selectedBrandId)) {
      selectedBrandId = null;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<int?> createInlineCategory() async {
            final name = newCatCtrl.text.trim();
            if (name.length < 2) {
              _toast('Nama kategori minimal 2 karakter.', isError: true);
              return null;
            }
            setSheetState(() => creatingTaxonomy = true);
            try {
              final res = await context.read<AuthProvider>().api.post(
                '/catalog/categories',
                data: {'name': name},
              );
              final raw = res['category'] as Map<String, dynamic>?;
              if (raw != null) {
                final created = _CatalogTaxonomy.fromJson(raw);
                if (mounted) {
                  setState(() => _categories = [..._categories, created]);
                }
                setSheetState(() {
                  selectedCatId = created.id;
                  addingNewCategory = false;
                  newCatCtrl.clear();
                });
                _toast('Kategori "${created.name}" ditambahkan.');
                return created.id;
              }
            } catch (e) {
              _toast(e.toString(), isError: true);
            } finally {
              if (ctx.mounted) setSheetState(() => creatingTaxonomy = false);
            }
            return null;
          }

          Future<int?> createInlineBrand() async {
            final name = newBrandCtrl.text.trim();
            if (name.length < 2) {
              _toast('Nama brand minimal 2 karakter.', isError: true);
              return null;
            }
            setSheetState(() => creatingTaxonomy = true);
            try {
              final res = await context.read<AuthProvider>().api.post(
                '/catalog/brands',
                data: {'name': name},
              );
              final raw = res['brand'] as Map<String, dynamic>?;
              if (raw != null) {
                final created = _CatalogTaxonomy.fromJson(raw);
                if (mounted) {
                  setState(() => _brands = [..._brands, created]);
                }
                setSheetState(() {
                  selectedBrandId = created.id;
                  addingNewBrand = false;
                  newBrandCtrl.clear();
                });
                _toast('Brand "${created.name}" ditambahkan.');
                return created.id;
              }
            } catch (e) {
              _toast(e.toString(), isError: true);
            } finally {
              if (ctx.mounted) setSheetState(() => creatingTaxonomy = false);
            }
            return null;
          }

          Future<void> submit() async {
            if (saving) return;
            if (!(formKey.currentState?.validate() ?? false)) {
              setSheetState(() {
                submitError =
                    'Periksa kembali kolom wajib produk (nama, harga, stok) yang bertanda merah.';
              });
              showFormValidationAlert(
                context,
                submitError!,
              );
              return;
            }
            setSheetState(() {
              saving = true;
              submitError = null;
            });
            try {
              if (addingNewCategory && newCatCtrl.text.trim().isNotEmpty) {
                final cid = await createInlineCategory();
                if (cid == null) {
                  if (ctx.mounted) setSheetState(() => saving = false);
                  return;
                }
              }
              if (addingNewBrand && newBrandCtrl.text.trim().isNotEmpty) {
                final bid = await createInlineBrand();
                if (bid == null) {
                  if (ctx.mounted) setSheetState(() => saving = false);
                  return;
                }
              }

              if (!mounted) return;
              final api = context.read<AuthProvider>().api;
              final variantsPayload = variantDrafts
                  .where((d) => d.nameCtrl.text.trim().isNotEmpty)
                  .map((d) => <String, dynamic>{
                        if (d.id != null) 'id': d.id,
                        'name': d.nameCtrl.text.trim(),
                        'additional_price':
                            double.tryParse(d.addPriceCtrl.text.trim()) ?? 0,
                        'stock': int.tryParse(d.stockCtrl.text.trim()) ?? 0,
                      })
                  .toList();
              final resolvedStock = variantsPayload.isNotEmpty
                  ? variantsPayload.fold<int>(
                      0,
                      (sum, v) => sum + ((v['stock'] as int?) ?? 0),
                    )
                  : (int.tryParse(stockCtrl.text.trim()) ?? 0);
              final resolvedUnit = unitCtrl.text.trim().isEmpty
                  ? bizCat.defaultUnits.first
                  : unitCtrl.text.trim();

              final payload = <String, dynamic>{
                'name': nameCtrl.text.trim(),
                'price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                'cost_price': double.tryParse(costCtrl.text.trim()) ?? 0,
                'stock': resolvedStock,
                'unit': resolvedUnit,
                'category_id': selectedCatId,
                'brand_id': selectedBrandId,
                'sku': skuCtrl.text.trim(),
                'barcode': barcodeCtrl.text.trim(),
                'description': descCtrl.text.trim(),
                'status': isActive ? 'active' : 'inactive',
              };
              if (editing == null) {
                if (pickedImageBytes != null) {
                  await api.postMultipart(
                    '/catalog/products',
                    fields: {
                      ...payload,
                      'variants': jsonEncode(variantsPayload),
                    },
                    fileBytes: pickedImageBytes,
                    fileName: pickedImageName,
                  );
                } else {
                  await api.post(
                    '/catalog/products',
                    data: {
                      ...payload,
                      'variants': variantsPayload,
                    },
                  );
                }
              } else {
                if (pickedImageBytes != null || removeImage) {
                  await api.postMultipart(
                    '/catalog/products/${editing.id}',
                    fields: {
                      ...payload,
                      'variants': jsonEncode(variantsPayload),
                      if (removeImage && pickedImageBytes == null)
                        'remove_image': '1',
                    },
                    fileBytes: pickedImageBytes,
                    fileName: pickedImageName,
                  );
                } else {
                  await api.put(
                    '/catalog/products/${editing.id}',
                    data: {
                      ...payload,
                      'variants': variantsPayload,
                    },
                  );
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
              await _load(syncPos: true);
              _toast(
                editing == null
                    ? 'Produk berhasil ditambahkan.'
                    : 'Produk berhasil diperbarui.',
              );
            } catch (e) {
              final errMsg = e.toString().replaceFirst('Exception: ', '');
              if (ctx.mounted) {
                setSheetState(() {
                  saving = false;
                  submitError = errMsg;
                });
              }
              _toast(errMsg, isError: true);
            }
          }

          Future<void> pickProductImage(ImageSource source) async {
            FocusScope.of(ctx).unfocus();
            try {
              final file = await imagePicker.pickImage(
                source: source,
                maxWidth: 1200,
                maxHeight: 1200,
                imageQuality: 85,
              );
              if (!ctx.mounted || file == null) return;
              final bytes = await file.readAsBytes();
              if (!ctx.mounted || bytes.isEmpty) return;
              setSheetState(() {
                pickedImageBytes = bytes;
                pickedImageName =
                    file.name.isNotEmpty ? file.name : 'product.jpg';
                removeImage = false;
              });
            } catch (e) {
              _toast('Gagal memilih gambar: $e', isError: true);
            }
          }

          Future<void> scanBarcode() async {
            FocusScope.of(ctx).unfocus();
            final scanned = await Navigator.of(ctx, rootNavigator: true).push<String>(
              MaterialPageRoute(
                builder: (_) => const ScannerScreen(
                  title: 'Scan Barcode Produk',
                  subtitle: 'Arahkan kamera ke barcode kemasan produk',
                ),
              ),
            );
            if (!ctx.mounted) return;
            if (scanned != null && scanned.isNotEmpty) {
              setSheetState(() => barcodeCtrl.text = scanned);
            }
          }

          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 560,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.92,
              ),
              child: Material(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.slate300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              editing == null
                                  ? 'Tambah ${bizCat.productNoun}'
                                  : 'Edit ${bizCat.productNoun}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          if (editing != null)
                            IconButton(
                              tooltip: 'Hapus Produk',
                              onPressed: saving
                                  ? null
                                  : () async {
                                      Navigator.pop(ctx);
                                      await _confirmDeleteProduct(editing);
                                    },
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.danger,
                                size: 21,
                              ),
                            ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: AppColors.slate500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          16,
                          20,
                          MediaQuery.of(ctx).viewInsets.bottom + 20,
                        ),
                        child: Form(
                          key: formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _FieldLabel('Foto Produk (Opsional)'),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _paper,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        width: 72,
                                        height: 72,
                                        color: Colors.white,
                                        child: pickedImageBytes != null
                                            ? Image.memory(
                                                pickedImageBytes!,
                                                fit: BoxFit.cover,
                                              )
                                            : (!removeImage &&
                                                    editing?.imageUrl != null &&
                                                    editing!.imageUrl!
                                                        .isNotEmpty)
                                                ? CachedNetworkImage(
                                                    imageUrl: editing.imageUrl!,
                                                    fit: BoxFit.cover,
                                                    memCacheWidth: 200,
                                                    placeholder: (_, __) =>
                                                        const Icon(
                                                      Icons.image_outlined,
                                                      color: AppColors.slate300,
                                                    ),
                                                    errorWidget: (_, __, ___) =>
                                                        const Icon(
                                                      Icons
                                                          .broken_image_outlined,
                                                      color: AppColors.slate400,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons
                                                        .add_photo_alternate_outlined,
                                                    color: AppColors.slate400,
                                                    size: 28,
                                                  ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: [
                                              OutlinedButton.icon(
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                onPressed: () =>
                                                    pickProductImage(
                                                  ImageSource.camera,
                                                ),
                                                icon: const Icon(
                                                  Icons.camera_alt_outlined,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'Kamera',
                                                  style: TextStyle(fontSize: 12),
                                                ),
                                              ),
                                              OutlinedButton.icon(
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                onPressed: () =>
                                                    pickProductImage(
                                                  ImageSource.gallery,
                                                ),
                                                icon: const Icon(
                                                  Icons.photo_library_outlined,
                                                  size: 16,
                                                ),
                                                label: const Text(
                                                  'Galeri',
                                                  style: TextStyle(fontSize: 12),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (pickedImageBytes != null ||
                                              (!removeImage &&
                                                  editing?.imageUrl != null &&
                                                  editing!
                                                      .imageUrl!.isNotEmpty)) ...[
                                            const SizedBox(height: 4),
                                            GestureDetector(
                                              onTap: () => setSheetState(() {
                                                pickedImageBytes = null;
                                                pickedImageName = null;
                                                removeImage = true;
                                              }),
                                              child: const Text(
                                                'Hapus foto',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.danger,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel('Nama ${bizCat.productNoun} *'),
                              TextFormField(
                                controller: nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: _inputDec(bizCat.productNameHint),
                                validator: (v) {
                                  if (v == null || v.trim().length < 2) {
                                    return 'Nama ${bizCat.productNoun.toLowerCase()} minimal 2 karakter';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _FieldLabel('Harga Jual (Rp) *'),
                                        TextFormField(
                                          controller: priceCtrl,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onChanged: (_) => setSheetState(() {}),
                                          decoration: _inputDec('15000'),
                                          validator: (v) {
                                            final n =
                                                double.tryParse(v?.trim() ?? '');
                                            if (n == null || n < 0) {
                                              return 'Harga tidak valid';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _FieldLabel(bizCat.stockLabel),
                                        TextFormField(
                                          controller: stockCtrl,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          decoration: _inputDec('0'),
                                          validator: (v) {
                                            final hasNamedVariants = variantDrafts
                                                .any((d) =>
                                                    d.nameCtrl.text
                                                        .trim()
                                                        .isNotEmpty);
                                            if (hasNamedVariants) {
                                              return null;
                                            }
                                            final n =
                                                int.tryParse(v?.trim() ?? '');
                                            if (n == null || n < 0) {
                                              return 'Stok tidak valid';
                                            }
                                            return null;
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const _FieldLabel('Kategori'),
                                            GestureDetector(
                                              onTap: creatingTaxonomy
                                                  ? null
                                                  : () => setSheetState(() {
                                                        addingNewCategory =
                                                            !addingNewCategory;
                                                        newCatCtrl.clear();
                                                      }),
                                              child: Text(
                                                addingNewCategory
                                                    ? 'Batal'
                                                    : '+ Baru',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: addingNewCategory
                                                      ? AppColors.danger
                                                      : AppColors.navy,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (addingNewCategory)
                                          TextField(
                                            controller: newCatCtrl,
                                            enabled: !creatingTaxonomy,
                                            textCapitalization:
                                                TextCapitalization.words,
                                            onSubmitted: (_) =>
                                                createInlineCategory(),
                                            decoration: _inputDec(
                                              'Nama kategori baru',
                                            ).copyWith(
                                              suffixIcon: IconButton(
                                                tooltip: 'Simpan kategori',
                                                icon: const Icon(
                                                  Icons.check_circle_rounded,
                                                  color: AppColors.green,
                                                  size: 20,
                                                ),
                                                onPressed: creatingTaxonomy
                                                    ? null
                                                    : createInlineCategory,
                                              ),
                                            ),
                                          )
                                        else
                                          DropdownButtonFormField<int?>(
                                            key: ValueKey(
                                              'cat_${selectedCatId}_${_categories.length}',
                                            ),
                                            initialValue: selectedCatId,
                                            isExpanded: true,
                                            decoration:
                                                _inputDec('Pilih kategori'),
                                            items: [
                                              const DropdownMenuItem<int?>(
                                                value: null,
                                                child: Text('Tanpa Kategori'),
                                              ),
                                              ..._categories.map(
                                                (c) => DropdownMenuItem<int?>(
                                                  value: c.id,
                                                  child: Text(
                                                    c.name,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            onChanged: (v) => setSheetState(
                                              () => selectedCatId = v,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            const _FieldLabel('Brand'),
                                            GestureDetector(
                                              onTap: creatingTaxonomy
                                                  ? null
                                                  : () => setSheetState(() {
                                                        addingNewBrand =
                                                            !addingNewBrand;
                                                        newBrandCtrl.clear();
                                                      }),
                                              child: Text(
                                                addingNewBrand
                                                    ? 'Batal'
                                                    : '+ Baru',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: addingNewBrand
                                                      ? AppColors.danger
                                                      : AppColors.navy,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (addingNewBrand)
                                          TextField(
                                            controller: newBrandCtrl,
                                            enabled: !creatingTaxonomy,
                                            textCapitalization:
                                                TextCapitalization.words,
                                            onSubmitted: (_) =>
                                                createInlineBrand(),
                                            decoration: _inputDec(
                                              'Nama brand baru',
                                            ).copyWith(
                                              suffixIcon: IconButton(
                                                tooltip: 'Simpan brand',
                                                icon: const Icon(
                                                  Icons.check_circle_rounded,
                                                  color: AppColors.green,
                                                  size: 20,
                                                ),
                                                onPressed: creatingTaxonomy
                                                    ? null
                                                    : createInlineBrand,
                                              ),
                                            ),
                                          )
                                        else
                                          DropdownButtonFormField<int?>(
                                            key: ValueKey(
                                              'brand_${selectedBrandId}_${_brands.length}',
                                            ),
                                            initialValue: selectedBrandId,
                                            isExpanded: true,
                                            decoration: _inputDec('Pilih brand'),
                                            items: [
                                              const DropdownMenuItem<int?>(
                                                value: null,
                                                child: Text('Tanpa Brand'),
                                              ),
                                              ..._brands.map(
                                                (b) => DropdownMenuItem<int?>(
                                                  value: b.id,
                                                  child: Text(
                                                    b.name,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            onChanged: (v) => setSheetState(
                                              () => selectedBrandId = v,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _FieldLabel('Harga Modal / HPP (Opsional)'),
                                        TextFormField(
                                          controller: costCtrl,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onChanged: (_) => setSheetState(() {}),
                                          decoration: _inputDec('0'),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _FieldLabel(bizCat.skuLabel),
                                        TextFormField(
                                          controller: skuCtrl,
                                          textCapitalization:
                                              TextCapitalization.characters,
                                          decoration: _inputDec('Otomatis'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Builder(
                                builder: (_) {
                                  final sell =
                                      double.tryParse(priceCtrl.text.trim()) ??
                                          0;
                                  final cost =
                                      double.tryParse(costCtrl.text.trim()) ??
                                          0;
                                  if (sell <= 0 || cost <= 0) {
                                    return const SizedBox.shrink();
                                  }
                                  final profit = sell - cost;
                                  final marginPct = (profit / sell) * 100;
                                  final isLoss = profit < 0;
                                  return Container(
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isLoss
                                          ? const Color(0xFFFEF2F2)
                                          : AppColors.greenSoft,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: isLoss
                                            ? const Color(0xFFFECACA)
                                            : AppColors.green
                                                .withValues(alpha: 0.25),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isLoss
                                              ? Icons.trending_down_rounded
                                              : Icons.trending_up_rounded,
                                          size: 16,
                                          color: isLoss
                                              ? AppColors.danger
                                              : AppColors.green,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            isLoss
                                                ? 'Rugi ${formatRupiah(profit.abs())} (${marginPct.toStringAsFixed(1)}%)'
                                                : 'Estimasi Laba: ${formatRupiah(profit)} (${marginPct.toStringAsFixed(1)}%)',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: isLoss
                                                  ? AppColors.danger
                                                  : AppColors.green,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel(bizCat.barcodeLabel),
                              TextFormField(
                                controller: barcodeCtrl,
                                decoration: _inputDec(
                                  'Scan atau ketik kode barcode',
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    tooltip: 'Scan Barcode',
                                    onPressed: scanBarcode,
                                    icon: const Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 20,
                                      color: AppColors.orange,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel('Satuan (${bizCat.shortLabel})'),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: bizCat.defaultUnits.map((u) {
                                  final selected =
                                      unitCtrl.text.trim().toLowerCase() ==
                                          u.toLowerCase();
                                  return ChoiceChip(
                                    label: Text(u),
                                    selected: selected,
                                    showCheckmark: false,
                                    visualDensity: VisualDensity.compact,
                                    selectedColor: AppColors.navy,
                                    backgroundColor: _paper,
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? Colors.white
                                          : AppColors.ink,
                                    ),
                                    onSelected: (_) => setSheetState(
                                      () => unitCtrl.text = u,
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: unitCtrl,
                                onChanged: (_) => setSheetState(() {}),
                                decoration: _inputDec(
                                  'Ketik satuan lain (pcs, cup, kg, dus...)',
                                ),
                              ),
                              const SizedBox(height: 14),
                              // ── Varian Produk (Auto-sync Stok Induk) ────────
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: _paper,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Varian Produk (Opsional)',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: _ink,
                                          ),
                                        ),
                                        TextButton.icon(
                                          onPressed: () => setSheetState(() {
                                            variantDrafts.add(_VariantDraft());
                                          }),
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          icon: const Icon(
                                            Icons.add_rounded,
                                            size: 16,
                                          ),
                                          label: const Text(
                                            'Tambah Varian',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (variantDrafts.isEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Preset cepat (${bizCat.shortLabel}):',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.slate500,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: bizCat.variantPresets
                                            .map(
                                              (preset) => ActionChip(
                                                label: Text('+ $preset'),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                backgroundColor: Colors.white,
                                                labelStyle: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.navy,
                                                ),
                                                onPressed: () =>
                                                    setSheetState(() {
                                                  variantDrafts.add(
                                                    _VariantDraft(
                                                      name: preset,
                                                      stock: bizCat
                                                              .isServiceBased
                                                          ? 999
                                                          : 10,
                                                    ),
                                                  );
                                                }),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Total stok otomatis mengikuti jumlah stok semua varian (${variantDrafts.fold<int>(0, (s, d) => s + (int.tryParse(d.stockCtrl.text.trim()) ?? 0))} ${unitCtrl.text.trim().isEmpty ? 'pcs' : unitCtrl.text.trim()}).',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.slate600,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      ...List.generate(variantDrafts.length,
                                          (i) {
                                        final d = variantDrafts[i];
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 10),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                flex: 4,
                                                child: TextFormField(
                                                  controller: d.nameCtrl,
                                                  textCapitalization:
                                                      TextCapitalization.words,
                                                  decoration:
                                                      _inputDec('Varian')
                                                          .copyWith(
                                                    fillColor: Colors.white,
                                                    contentPadding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      horizontal: 10,
                                                      vertical: 10,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                flex: 3,
                                                child: TextFormField(
                                                  controller: d.addPriceCtrl,
                                                  keyboardType:
                                                      TextInputType.number,
                                                  inputFormatters: [
                                                    FilteringTextInputFormatter
                                                        .digitsOnly,
                                                  ],
                                                  decoration:
                                                      _inputDec('+Harga')
                                                          .copyWith(
                                                    fillColor: Colors.white,
                                                    contentPadding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      horizontal: 10,
                                                      vertical: 10,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                flex: 2,
                                                child: TextFormField(
                                                  controller: d.stockCtrl,
                                                  keyboardType:
                                                      TextInputType.number,
                                                  inputFormatters: [
                                                    FilteringTextInputFormatter
                                                        .digitsOnly,
                                                  ],
                                                  onChanged: (_) =>
                                                      setSheetState(() {}),
                                                  decoration:
                                                      _inputDec('Stok')
                                                          .copyWith(
                                                    fillColor: Colors.white,
                                                    contentPadding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      horizontal: 8,
                                                      vertical: 10,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              IconButton(
                                                onPressed: () =>
                                                    setSheetState(() {
                                                  final removed = variantDrafts
                                                      .removeAt(i);
                                                  disposedVariantDrafts
                                                      .add(removed);
                                                }),
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints(
                                                  minWidth: 32,
                                                  minHeight: 32,
                                                ),
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 18,
                                                  color: AppColors.danger,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel('Catatan / Deskripsi'),
                              TextFormField(
                                controller: descCtrl,
                                maxLines: 2,
                                decoration: _inputDec(bizCat.descriptionHint),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _paper,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Tampilkan di Kasir',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: _ink,
                                            ),
                                          ),
                                          Text(
                                            'Nonaktifkan bila produk sedang tidak dijual',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.slate500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: isActive,
                                      activeThumbColor: _forest,
                                      onChanged: (v) =>
                                          setSheetState(() => isActive = v),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              if (submitError != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF2F2),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.danger
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        size: 18,
                                        color: AppColors.danger,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          submitError!,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.danger,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              SizedBox(
                                height: 50,
                                child: FilledButton(
                                  onPressed: saving ? null : submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _forest,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: saving
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          editing == null
                                              ? 'Simpan Produk'
                                              : 'Simpan Perubahan',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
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

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      nameCtrl.dispose();
      priceCtrl.dispose();
      costCtrl.dispose();
      stockCtrl.dispose();
      unitCtrl.dispose();
      skuCtrl.dispose();
      barcodeCtrl.dispose();
      descCtrl.dispose();
      newCatCtrl.dispose();
      newBrandCtrl.dispose();
      for (final d in variantDrafts) {
        d.dispose();
      }
      for (final d in disposedVariantDrafts) {
        d.dispose();
      }
    });
  }

  /// Halaman Detail Produk (`Show`) lengkap: Foto, Harga + HPP & Margin,
  /// Identitas (SKU/Barcode/Satuan), Daftar Varian, dan 10 Riwayat Stok terakhir.
  Future<void> _openProductDetail(_CatalogProduct initial) async {
    _CatalogProduct detail = initial;
    List<_StockMovementSummary> movements = const [];
    bool loadingDetail = true;
    bool canViewHpp = initial.costPrice > 0;
    bool fetchedOnce = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!fetchedOnce) {
            fetchedOnce = true;
            final api = context.read<AuthProvider>().api;
            Future<void>.microtask(() async {
              try {
                final res = await api.get('/catalog/products/${initial.id}');
                if (!ctx.mounted) return;
                setSheetState(() {
                  if (res['product'] is Map<String, dynamic>) {
                    detail = _CatalogProduct.fromJson(
                      res['product'] as Map<String, dynamic>,
                    );
                  }
                  canViewHpp = res['can_view_hpp'] == true;
                  movements = ((res['stock_movements'] as List?) ?? [])
                      .map((e) => _StockMovementSummary.fromJson(
                            e as Map<String, dynamic>,
                          ))
                      .toList();
                  loadingDetail = false;
                });
              } catch (_) {
                if (ctx.mounted) {
                  setSheetState(() => loadingDetail = false);
                }
              }
            });
          }

          final hasHpp = canViewHpp && detail.costPrice > 0;
          final profit = detail.price - detail.costPrice;
          final marginPct =
              detail.price > 0 ? (profit / detail.price) * 100 : 0.0;
          final isInactive = detail.status != 'active';

          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 560,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              child: Material(
                color: Colors.white,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.slate300,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 10),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Detail Produk',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 20,
                              color: AppColors.slate500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header: Photo + Name + Badges
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    width: 74,
                                    height: 74,
                                    decoration: BoxDecoration(
                                      color: _paper,
                                      border:
                                          Border.all(color: AppColors.border),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: detail.imageUrl != null &&
                                            detail.imageUrl!.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: detail.imageUrl!,
                                            fit: BoxFit.cover,
                                            memCacheWidth: 200,
                                          )
                                        : const Icon(
                                            Icons.inventory_2_outlined,
                                            size: 28,
                                            color: AppColors.slate300,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        detail.name,
                                        style: const TextStyle(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w700,
                                          color: _ink,
                                          height: 1.25,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          _DetailBadge(
                                            text: isInactive
                                                ? 'Nonaktif'
                                                : 'Aktif',
                                            bg: isInactive
                                                ? AppColors.slate100
                                                : AppColors.greenSoft,
                                            fg: isInactive
                                                ? AppColors.slate500
                                                : AppColors.green,
                                          ),
                                          _DetailBadge(
                                            text: detail.categoryName,
                                            bg: _paper,
                                            fg: AppColors.slate600,
                                          ),
                                          _DetailBadge(
                                            text: 'Satuan: ${detail.unit}',
                                            bg: const Color(0xFFEFF6FF),
                                            fg: AppColors.navy,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Kartu Harga, Stok & HPP/Margin (Owner/Admin)
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _paper,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _DetailMetric(
                                          label: 'Harga Jual / ${detail.unit}',
                                          value: formatRupiah(detail.price),
                                          valueColor: AppColors.navy,
                                        ),
                                      ),
                                      Expanded(
                                        child: _DetailMetric(
                                          label: 'Stok Tersedia',
                                          value:
                                              '${detail.stock} ${detail.unit}',
                                          valueColor: detail.stock <= 0
                                              ? AppColors.danger
                                              : detail.stock <= 5
                                                  ? AppColors.orange
                                                  : _ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (hasHpp) ...[
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 10),
                                      child: Divider(
                                        height: 1,
                                        color: AppColors.border,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _DetailMetric(
                                            label: 'Harga Modal (HPP)',
                                            value:
                                                formatRupiah(detail.costPrice),
                                            valueColor: AppColors.slate600,
                                          ),
                                        ),
                                        Expanded(
                                          child: _DetailMetric(
                                            label: 'Laba / Margin',
                                            value:
                                                '${formatRupiah(profit)} (${marginPct.toStringAsFixed(1)}%)',
                                            valueColor: profit < 0
                                                ? AppColors.danger
                                                : AppColors.green,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // SKU & Barcode (1-ketuk salin)
                            Row(
                              children: [
                                Expanded(
                                  child: _CopyableMetaTile(
                                    label: 'SKU',
                                    value:
                                        detail.sku.isEmpty ? '-' : detail.sku,
                                    onCopy: detail.sku.isEmpty
                                        ? null
                                        : () {
                                            Clipboard.setData(
                                              ClipboardData(text: detail.sku),
                                            );
                                            _toast('SKU disalin');
                                          },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _CopyableMetaTile(
                                    label: 'Barcode',
                                    value: (detail.barcode == null ||
                                            detail.barcode!.isEmpty)
                                        ? '-'
                                        : detail.barcode!,
                                    onCopy: (detail.barcode == null ||
                                            detail.barcode!.isEmpty)
                                        ? null
                                        : () {
                                            Clipboard.setData(
                                              ClipboardData(
                                                text: detail.barcode!,
                                              ),
                                            );
                                            _toast('Barcode disalin');
                                          },
                                  ),
                                ),
                              ],
                            ),

                            if (detail.description.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              const _FieldLabel('Deskripsi'),
                              Text(
                                detail.description,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.slate600,
                                  height: 1.45,
                                ),
                              ),
                            ],

                            // Daftar Varian
                            if (detail.variants.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _FieldLabel(
                                'Varian (${detail.variants.length})',
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  children: List.generate(
                                    detail.variants.length,
                                    (i) {
                                      final v = detail.variants[i];
                                      final finalPrice =
                                          detail.price + v.additionalPrice;
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          border: i == 0
                                              ? null
                                              : const Border(
                                                  top: BorderSide(
                                                    color: AppColors.border,
                                                  ),
                                                ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    v.name,
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: _ink,
                                                    ),
                                                  ),
                                                  if (v.additionalPrice > 0)
                                                    Text(
                                                      '+${formatRupiah(v.additionalPrice)}',
                                                      style: const TextStyle(
                                                        fontSize: 11.5,
                                                        color:
                                                            AppColors.slate500,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  formatRupiah(finalPrice),
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.navy,
                                                  ),
                                                ),
                                                Text(
                                                  'Stok ${v.stock} ${detail.unit}',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: v.stock <= 0
                                                        ? AppColors.danger
                                                        : AppColors.slate500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],

                            // Riwayat Pergerakan Stok (10 terakhir)
                            const SizedBox(height: 16),
                            const _FieldLabel('Riwayat Stok Terakhir'),
                            if (loadingDetail)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 14),
                                child: Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              )
                            else if (movements.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: _paper,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'Belum ada riwayat pergerakan stok.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.slate500,
                                  ),
                                ),
                              )
                            else
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  children: List.generate(movements.length, (i) {
                                    final m = movements[i];
                                    final isIn = m.type == 'in';
                                    final isOut = m.type == 'out';
                                    final color = isIn
                                        ? AppColors.green
                                        : isOut
                                            ? AppColors.danger
                                            : AppColors.navy;
                                    final sign = isIn
                                        ? '+'
                                        : isOut
                                            ? '-'
                                            : '';
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        border: i == 0
                                            ? null
                                            : const Border(
                                                top: BorderSide(
                                                  color: AppColors.border,
                                                ),
                                              ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  m.notes.isNotEmpty
                                                      ? m.notes
                                                      : (m.reason.isNotEmpty
                                                          ? m.reason
                                                          : 'Perubahan stok'),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: _ink,
                                                  ),
                                                ),
                                                Text(
                                                  '${m.userName} · ${m.stockBefore} → ${m.stockAfter} ${detail.unit}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.slate500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            '$sign${m.quantity} ${detail.unit}',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: color,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    // Bottom Action Bar: Edit & Hapus
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(
                          top: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _confirmDeleteProduct(detail);
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              minimumSize: const Size(0, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Hapus',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _openProductForm(editing: detail);
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.navy,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text(
                                'Edit Produk & Varian',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ],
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

  Future<void> _openTaxonomyForm({
    required bool isBrand,
    _CatalogTaxonomy? editing,
  }) async {
    final label = isBrand ? 'Brand' : 'Kategori';
    final endpoint = isBrand ? '/catalog/brands' : '/catalog/categories';
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final descCtrl = TextEditingController(text: editing?.description ?? '');
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Future<void> submit() async {
            if (saving) return;
            if (!(formKey.currentState?.validate() ?? false)) {
              showFormValidationAlert(
                context,
                'Nama ${label.toLowerCase()} wajib diisi.',
              );
              return;
            }
            setSheetState(() => saving = true);
            try {
              final api = context.read<AuthProvider>().api;
              final payload = {
                'name': nameCtrl.text.trim(),
                'description': descCtrl.text.trim(),
              };
              if (editing == null) {
                await api.post(endpoint, data: payload);
              } else {
                await api.put('$endpoint/${editing.id}', data: payload);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              await _load(syncPos: true);
              _toast(
                editing == null
                    ? '$label berhasil ditambahkan.'
                    : '$label berhasil diperbarui.',
              );
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Material(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    MediaQuery.of(ctx).viewInsets.bottom + 24,
                  ),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppColors.slate300,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                editing == null
                                    ? 'Tambah $label'
                                    : 'Edit $label',
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(ctx),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: AppColors.slate500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _FieldLabel('Nama $label *'),
                        TextFormField(
                          controller: nameCtrl,
                          autofocus: true,
                          textCapitalization: TextCapitalization.words,
                          decoration: _inputDec(
                            isBrand
                                ? 'Contoh: Kapal Api, Indofood'
                                : 'Contoh: Minuman, Makanan Ringan',
                          ),
                          validator: (v) {
                            if (v == null || v.trim().length < 2) {
                              return 'Nama $label minimal 2 karakter';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        _FieldLabel('Deskripsi (Opsional)'),
                        TextFormField(
                          controller: descCtrl,
                          maxLines: 2,
                          decoration: _inputDec('Catatan singkat (opsional)'),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: saving ? null : submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: _forest,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: saving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    editing == null
                                        ? 'Simpan $label'
                                        : 'Simpan Perubahan',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      nameCtrl.dispose();
      descCtrl.dispose();
    });
  }

  Future<void> _confirmDeleteProduct(_CatalogProduct product) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Hapus Produk?',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Produk "${product.name}" akan dihapus dari daftar katalog aktif.',
          style: const TextStyle(fontSize: 13.5, color: AppColors.slate600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context
          .read<AuthProvider>()
          .api
          .delete('/catalog/products/${product.id}');
      await _load(syncPos: true);
      _toast('Produk "${product.name}" dihapus.');
    } catch (e) {
      _toast(e.toString(), isError: true);
    }
  }

  Future<void> _confirmDeleteTaxonomy(
    _CatalogTaxonomy item, {
    required bool isBrand,
  }) async {
    final label = isBrand ? 'Brand' : 'Kategori';
    final endpoint = isBrand ? '/catalog/brands' : '/catalog/categories';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Hapus $label?',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        content: Text(
          '$label "${item.name}" akan dihapus.',
          style: const TextStyle(fontSize: 13.5, color: AppColors.slate600),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<AuthProvider>().api.delete('$endpoint/${item.id}');
      await _load(syncPos: true);
      _toast('$label "${item.name}" dihapus.');
    } catch (e) {
      _toast(e.toString(), isError: true);
    }
  }

  InputDecoration _inputDec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.slate400, fontSize: 13.5),
        filled: true,
        fillColor: _paper,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _forest, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final addLabel = _tab == 0
        ? 'Tambah Produk'
        : _tab == 1
            ? 'Tambah Kategori'
            : 'Tambah Brand';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Kelola Produk',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _ink,
            letterSpacing: -0.3,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
        actions: [
          IconButton(
            tooltip: 'Segarkan',
            icon: const Icon(Icons.refresh_rounded, size: 20, color: _ink),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onPrimaryAdd,
        backgroundColor: _forest,
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: Text(
          addLabel,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            children: [
              // Clean 3-way segmented control
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _paper,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      _SegmentBtn(
                        label: 'Produk',
                        count: _products.length,
                        selected: _tab == 0,
                        onTap: () => setState(() => _tab = 0),
                      ),
                      _SegmentBtn(
                        label: 'Kategori',
                        count: _categories.length,
                        selected: _tab == 1,
                        onTap: () => setState(() => _tab = 1),
                      ),
                      _SegmentBtn(
                        label: 'Brand',
                        count: _brands.length,
                        selected: _tab == 2,
                        onTap: () => setState(() => _tab = 2),
                      ),
                    ],
                  ),
                ),
              ),
              // Search bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: _tab == 0
                        ? 'Cari nama produk, SKU, barcode...'
                        : _tab == 1
                            ? 'Cari kategori...'
                            : 'Cari brand...',
                    hintStyle: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.slate400,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: AppColors.slate500,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.slate500,
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: _paper,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _forest, width: 1.4),
                    ),
                  ),
                ),
              ),
              // Optional category filter strip on Produk tab
              if (_tab == 0 && _categories.isNotEmpty)
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    itemCount: _categories.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final isAll = idx == 0;
                      final cat = isAll ? null : _categories[idx - 1];
                      final selected = _filterCategoryId == cat?.id;
                      return ChoiceChip(
                        label: Text(isAll ? 'Semua' : cat!.name),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _filterCategoryId = cat?.id),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? Colors.white : AppColors.slate600,
                        ),
                        selectedColor: _ink,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: selected ? _ink : AppColors.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      );
                    },
                  ),
                ),
              const Divider(height: 1, color: AppColors.border),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: _forest),
                      )
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.slate600,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton(
                                    onPressed: _load,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _forest,
                                    ),
                                    child: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            color: _forest,
                            onRefresh: _load,
                            child: _tab == 0
                                ? _buildProductsList()
                                : _tab == 1
                                    ? _buildTaxonomyList(
                                        _filteredCategories,
                                        isBrand: false,
                                      )
                                    : _buildTaxonomyList(
                                        _filteredBrands,
                                        isBrand: true,
                                      ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductsList() {
    final list = _filteredProducts;
    if (list.isEmpty) {
      return _EmptyState(
        icon: Icons.inventory_2_outlined,
        title: _query.isNotEmpty
            ? 'Produk tidak ditemukan'
            : 'Belum ada produk',
        subtitle: _query.isNotEmpty
            ? 'Coba kata kunci lain atau hapus filter kategori.'
            : 'Ketuk tombol "Tambah Produk" di bawah untuk menambahkan produk pertama Anda.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 92),
      itemCount: list.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.border),
      itemBuilder: (_, idx) {
        final p = list[idx];
        final isLow = p.stock <= 5;
        final isOut = p.stock <= 0;
        final isInactive = p.status != 'active';

        return InkWell(
          onTap: () => _openProductDetail(p),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: _paper,
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: p.imageUrl != null && p.imageUrl!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: p.imageUrl!,
                            fit: BoxFit.cover,
                            memCacheWidth: 160,
                            placeholder: (_, __) => const Icon(
                              Icons.image_outlined,
                              size: 22,
                              color: AppColors.slate300,
                            ),
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              size: 22,
                              color: AppColors.slate400,
                            ),
                          )
                        : const Icon(
                            Icons.inventory_2_outlined,
                            size: 22,
                            color: AppColors.slate300,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(right: 7),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isInactive
                                  ? AppColors.slate400
                                  : _forest,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: isInactive
                                    ? AppColors.slate500
                                    : _ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.categoryName} · ${p.brandName}${p.sku.isNotEmpty ? ' · ${p.sku}' : ''}',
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
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatRupiah(p.price),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isOut
                          ? 'Habis'
                          : 'Stok ${p.stock} ${p.unit}${p.variants.isNotEmpty ? ' · ${p.variants.length} var' : ''}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isOut
                            ? AppColors.danger
                            : isLow
                                ? AppColors.orange
                                : AppColors.slate500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTaxonomyList(
    List<_CatalogTaxonomy> items, {
    required bool isBrand,
  }) {
    final label = isBrand ? 'brand' : 'kategori';
    if (items.isEmpty) {
      return _EmptyState(
        icon: isBrand ? Icons.sell_outlined : Icons.category_outlined,
        title: _query.isNotEmpty ? '$label tidak ditemukan' : 'Belum ada $label',
        subtitle:
            'Tambahkan $label agar katalog produk Anda lebih tertata dan mudah dicari di kasir.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 92),
      itemCount: items.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.border),
      itemBuilder: (_, idx) {
        final item = items[idx];
        return InkWell(
          onTap: () => _openTaxonomyForm(isBrand: isBrand, editing: item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: _ink,
                        ),
                      ),
                      if (item.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _paper,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    '${item.productsCount} produk',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Hapus',
                  onPressed: () =>
                      _confirmDeleteTaxonomy(item, isBrand: isBrand),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: AppColors.slate400,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SegmentBtn extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentBtn({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x10000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? AppColors.ink
                      : AppColors.slate500,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? AppColors.navy
                      : AppColors.slate400,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 64),
        Icon(icon, size: 40, color: AppColors.slate300),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.slate500,
              height: 1.45,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge({
    required this.text,
    required this.bg,
    required this.fg,
  });

  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _DetailMetric extends StatelessWidget {
  const _DetailMetric({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.slate500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CopyableMetaTile extends StatelessWidget {
  const _CopyableMetaTile({
    required this.label,
    required this.value,
    this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onCopy,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.slate500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            if (onCopy != null)
              const Icon(
                Icons.copy_rounded,
                size: 15,
                color: AppColors.slate400,
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../utils/form_feedback.dart';

class _PromoRecord {
  final int id;
  final String code;
  final String name;
  final String type; // percentage | fixed
  final double value;
  final double minOrderAmount;
  final double? maxDiscount;
  final int? maxUses;
  final int usedCount;
  final String? validUntil;
  final bool isActive;

  const _PromoRecord({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.value,
    required this.minOrderAmount,
    this.maxDiscount,
    this.maxUses,
    required this.usedCount,
    this.validUntil,
    required this.isActive,
  });

  factory _PromoRecord.fromJson(Map<String, dynamic> j) => _PromoRecord(
        id: (j['id'] as num).toInt(),
        code: (j['code'] ?? '') as String,
        name: (j['name'] ?? '') as String,
        type: (j['type'] ?? 'percentage') as String,
        value: (j['value'] as num?)?.toDouble() ?? 0,
        minOrderAmount: (j['min_order_amount'] as num?)?.toDouble() ?? 0,
        maxDiscount: (j['max_discount'] as num?)?.toDouble(),
        maxUses: (j['max_uses'] as num?)?.toInt(),
        usedCount: (j['used_count'] as num?)?.toInt() ?? 0,
        validUntil: j['valid_until'] as String?,
        isActive: j['is_active'] == true,
      );
}

class PromoScreen extends StatefulWidget {
  const PromoScreen({super.key});

  @override
  State<PromoScreen> createState() => _PromoScreenState();
}

class _PromoScreenState extends State<PromoScreen> {
  static const _tabular = [FontFeature.tabularFigures()];

  bool _loading = true;
  String? _error;
  String _query = '';
  int _statusFilter = 0; // 0: Semua, 1: Aktif, 2: Nonaktif
  List<_PromoRecord> _promos = [];

  final _searchCtrl = TextEditingController();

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

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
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

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final api = context.read<AuthProvider>().api;
      final res = await api.get('/promos');
      final list = ((res['promos'] as List?) ?? [])
          .map((e) => _PromoRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _promos = list;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  List<_PromoRecord> get _filteredPromos {
    final q = _query.trim().toLowerCase();
    return _promos.where((p) {
      if (_statusFilter == 1 && !p.isActive) return false;
      if (_statusFilter == 2 && p.isActive) return false;
      if (q.isEmpty) return true;
      return p.code.toLowerCase().contains(q) ||
          p.name.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _toggleActive(_PromoRecord promo, bool next) async {
    try {
      await context.read<AuthProvider>().api.put(
        '/promos/${promo.id}',
        data: {'is_active': next},
      );
      await _load(silent: true);
      _toast(next ? 'Promo diaktifkan.' : 'Promo dinonaktifkan.');
    } catch (e) {
      _toast(e.toString(), isError: true);
    }
  }

  InputDecoration _inputDec(String label, {String? hint, String? prefixText}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefixText,
      filled: true,
      fillColor: AppColors.paper,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.navy, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Future<void> _openPromoForm({_PromoRecord? editing}) async {
    final formKey = GlobalKey<FormState>();
    final codeCtrl = TextEditingController(text: editing?.code ?? '');
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final valueCtrl = TextEditingController(
      text: editing != null ? editing.value.toStringAsFixed(0) : '',
    );
    final minOrderCtrl = TextEditingController(
      text: editing != null && editing.minOrderAmount > 0
          ? editing.minOrderAmount.toStringAsFixed(0)
          : '',
    );
    final maxDiscCtrl = TextEditingController(
      text: editing?.maxDiscount != null
          ? editing!.maxDiscount!.toStringAsFixed(0)
          : '',
    );
    final maxUsesCtrl = TextEditingController(
      text: editing?.maxUses != null ? '${editing!.maxUses}' : '',
    );

    String type = editing?.type ?? 'percentage';
    bool isActive = editing?.isActive ?? true;
    DateTime? validUntil = editing?.validUntil != null
        ? DateTime.tryParse(editing!.validUntil!)
        : null;
    bool saving = false;
    String? formError;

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
              setSheetState(() {
                formError =
                    'Periksa kembali kode promo, nama, dan nilai diskon yang bertanda merah.';
              });
              showFormValidationAlert(
                context,
                'Periksa kembali kode promo, nama, dan nilai diskon yang bertanda merah.',
              );
              return;
            }
            setSheetState(() {
              saving = true;
              formError = null;
            });
            try {
              final api = context.read<AuthProvider>().api;
              final payload = <String, dynamic>{
                'code': codeCtrl.text.trim().toUpperCase(),
                'name': nameCtrl.text.trim(),
                'type': type,
                'value': double.tryParse(valueCtrl.text.trim()) ?? 0,
                'min_order_amount':
                    double.tryParse(minOrderCtrl.text.trim()) ?? 0,
                'max_discount': type == 'percentage' &&
                        maxDiscCtrl.text.trim().isNotEmpty
                    ? double.tryParse(maxDiscCtrl.text.trim())
                    : null,
                'max_uses': maxUsesCtrl.text.trim().isNotEmpty
                    ? int.tryParse(maxUsesCtrl.text.trim())
                    : 0,
                if (validUntil != null)
                  'valid_until':
                      '${validUntil!.year.toString().padLeft(4, '0')}-${validUntil!.month.toString().padLeft(2, '0')}-${validUntil!.day.toString().padLeft(2, '0')} 23:59:59',
                'is_active': isActive,
              };
              if (editing == null) {
                await api.post('/promos', data: payload);
              } else {
                await api.put('/promos/${editing.id}', data: payload);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              await _load(silent: true);
              if (mounted) {
                context.read<PosProvider>().loadBootstrap(silent: true);
              }
              _toast(
                editing == null
                    ? 'Promo berhasil ditambahkan.'
                    : 'Promo berhasil diperbarui.',
              );
            } catch (e) {
              final msg = e.toString().replaceFirst('Exception: ', '');
              if (ctx.mounted) {
                setSheetState(() {
                  saving = false;
                  formError = msg;
                });
              }
              if (mounted) {
                showFormValidationAlert(context, msg, 'Gagal Menyimpan');
              }
            }
          }

          Future<void> deletePromo() async {
            if (editing == null || saving) return;
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (dCtx) => AlertDialog(
                title: const Text('Hapus Promo?'),
                content: Text('Kode promo "${editing.code}" akan dihapus.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dCtx, false),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                    ),
                    onPressed: () => Navigator.pop(dCtx, true),
                    child: const Text('Hapus'),
                  ),
                ],
              ),
            );
            if (ok != true || !ctx.mounted) return;
            setSheetState(() => saving = true);
            try {
              await context
                  .read<AuthProvider>()
                  .api
                  .delete('/promos/${editing.id}');
              if (ctx.mounted) Navigator.pop(ctx);
              await _load(silent: true);
              if (mounted) {
                context.read<PosProvider>().loadBootstrap(silent: true);
              }
              _toast('Promo berhasil dihapus.');
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          return Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 540,
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.92,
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
                      padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              editing == null ? 'Buat Promo Baru' : 'Edit Promo',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (editing != null)
                            IconButton(
                              tooltip: 'Hapus Promo',
                              onPressed: saving ? null : deletePromo,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.danger,
                                size: 20,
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
                          18,
                          20,
                          MediaQuery.of(ctx).viewInsets.bottom + 24,
                        ),
                        child: Form(
                          key: formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: codeCtrl,
                                textCapitalization:
                                    TextCapitalization.characters,
                                decoration: _inputDec(
                                  'Kode Promo',
                                  hint: 'Contoh: HEMAT20',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().length < 2)
                                        ? 'Kode promo wajib diisi'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: _inputDec(
                                  'Nama Promo',
                                  hint: 'Contoh: Diskon Akhir Pekan',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().length < 2)
                                        ? 'Nama promo minimal 2 karakter'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => setSheetState(
                                        () => type = 'percentage',
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: type == 'percentage'
                                              ? AppColors.navy
                                              : AppColors.paper,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: type == 'percentage'
                                                ? AppColors.navy
                                                : AppColors.border,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          'Persentase (%)',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: type == 'percentage'
                                                ? Colors.white
                                                : AppColors.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () =>
                                          setSheetState(() => type = 'fixed'),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: type == 'fixed'
                                              ? AppColors.navy
                                              : AppColors.paper,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: type == 'fixed'
                                                ? AppColors.navy
                                                : AppColors.border,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          'Nominal (Rp)',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: type == 'fixed'
                                                ? Colors.white
                                                : AppColors.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: valueCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                decoration: _inputDec(
                                  type == 'percentage'
                                      ? 'Besar Diskon (%)'
                                      : 'Potongan Harga',
                                  prefixText: type == 'fixed' ? 'Rp ' : null,
                                  hint: type == 'percentage' ? '20' : '15000',
                                ),
                                validator: (v) {
                                  final n = double.tryParse(v?.trim() ?? '');
                                  if (n == null || n <= 0) {
                                    return 'Masukkan nilai diskon valid';
                                  }
                                  if (type == 'percentage' && n > 100) {
                                    return 'Persentase maksimal 100%';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: minOrderCtrl,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      decoration: _inputDec(
                                        'Min. Belanja',
                                        prefixText: 'Rp ',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextFormField(
                                      controller: maxUsesCtrl,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      decoration: _inputDec(
                                        'Kuota (Opsional)',
                                        hint: 'Tanpa batas',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (type == 'percentage') ...[
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: maxDiscCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: _inputDec(
                                    'Maksimal Potongan (Opsional)',
                                    prefixText: 'Rp ',
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Berlaku Sampai (Opsional)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                  ),
                                  if (validUntil != null)
                                    GestureDetector(
                                      onTap: () => setSheetState(
                                        () => validUntil = null,
                                      ),
                                      child: Text(
                                        '${validUntil!.day}/${validUntil!.month}/${validUntil!.year} ✕',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.danger,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final days in [7, 30, 90])
                                    ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text('+$days hari'),
                                      backgroundColor: AppColors.paper,
                                      onPressed: () => setSheetState(
                                        () => validUntil = DateTime.now()
                                            .add(Duration(days: days)),
                                      ),
                                    ),
                                  ActionChip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: const Icon(
                                      Icons.calendar_today_rounded,
                                      size: 13,
                                    ),
                                    label: const Text('Pilih'),
                                    backgroundColor: AppColors.paper,
                                    onPressed: () async {
                                      final picked = await showDatePicker(
                                        context: ctx,
                                        initialDate: validUntil ??
                                            DateTime.now().add(
                                              const Duration(days: 30),
                                            ),
                                        firstDate: DateTime.now(),
                                        lastDate: DateTime.now().add(
                                          const Duration(days: 730),
                                        ),
                                      );
                                      if (picked != null && ctx.mounted) {
                                        setSheetState(
                                          () => validUntil = picked,
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                activeThumbColor: AppColors.navy,
                                title: const Text(
                                  'Aktifkan Promo',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                value: isActive,
                                onChanged: (v) =>
                                    setSheetState(() => isActive = v),
                              ),
                              const SizedBox(height: 12),
                              if (formError != null)
                                FormErrorBanner(message: formError!),
                              SizedBox(
                                height: 48,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.navy,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  onPressed: saving ? null : submit,
                                  child: saving
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          editing == null
                                              ? 'Simpan Promo'
                                              : 'Simpan Perubahan',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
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
      codeCtrl.dispose();
      nameCtrl.dispose();
      valueCtrl.dispose();
      minOrderCtrl.dispose();
      maxDiscCtrl.dispose();
      maxUsesCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredPromos;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        title: const Text(
          'Promo & Voucher',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: const Size(0, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _openPromoForm(),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text(
                'Buat',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Cari kode atau nama promo...',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: AppColors.slate400,
                        ),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: AppColors.navy,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _FilterChipBtn(
                          label: 'Semua (${_promos.length})',
                          selected: _statusFilter == 0,
                          onTap: () => setState(() => _statusFilter = 0),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipBtn(
                          label: 'Aktif',
                          selected: _statusFilter == 1,
                          onTap: () => setState(() => _statusFilter = 1),
                        ),
                        const SizedBox(width: 8),
                        _FilterChipBtn(
                          label: 'Nonaktif',
                          selected: _statusFilter == 2,
                          onTap: () => setState(() => _statusFilter = 2),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.navy),
                  )
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _load,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: AppColors.navy,
                        onRefresh: _load,
                        child: items.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  32,
                                  20,
                                  32,
                                ),
                                children: [
                                  Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 680),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 36,
                                          horizontal: 20,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Column(
                                          children: [
                                            const Icon(
                                              Icons.local_offer_outlined,
                                              size: 34,
                                              color: AppColors.slate400,
                                            ),
                                            const SizedBox(height: 10),
                                            const Text(
                                              'Belum ada promo',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            const Text(
                                              'Buat kode diskon atau voucher untuk menarik pelanggan.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                color: AppColors.slate500,
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: AppColors.navy,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                              onPressed: () =>
                                                  _openPromoForm(),
                                              icon: const Icon(
                                                Icons.add_rounded,
                                                size: 18,
                                              ),
                                              label: const Text('Buat Promo'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  32,
                                ),
                                itemCount: items.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) => Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 680),
                                    child: _buildPromoCard(items[i]),
                                  ),
                                ),
                              ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoCard(_PromoRecord p) {
    final discountLabel = p.type == 'percentage'
        ? '${p.value.toStringAsFixed(0)}%'
        : formatRupiah(p.value);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openPromoForm(editing: p),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.isActive ? AppColors.navy : AppColors.slate200,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      p.code,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: p.isActive ? Colors.white : AppColors.slate600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Diskon $discountLabel',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      fontFeatures: _tabular,
                    ),
                  ),
                  const Spacer(),
                  Switch(
                    value: p.isActive,
                    activeThumbColor: AppColors.navy,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (v) => _toggleActive(p, v),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                p.name,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (p.minOrderAmount > 0)
                    _PromoMetaChip(
                      'Min. ${formatRupiah(p.minOrderAmount)}',
                    ),
                  if (p.maxDiscount != null && p.maxDiscount! > 0)
                    _PromoMetaChip(
                      'Maks. ${formatRupiah(p.maxDiscount!)}',
                    ),
                  _PromoMetaChip(
                    p.maxUses != null
                        ? 'Terpakai ${p.usedCount}/${p.maxUses}'
                        : 'Terpakai ${p.usedCount}x',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.navy : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.slate600,
          ),
        ),
      ),
    );
  }
}

class _PromoMetaChip extends StatelessWidget {
  final String text;
  const _PromoMetaChip(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.slate600,
        ),
      ),
    );
  }
}

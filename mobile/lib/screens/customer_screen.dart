import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency.dart';
import '../utils/form_feedback.dart';
import '../widgets/customer_kasbon_sheet.dart';
import 'receipt_screen.dart';

class _CustomerRecord {
  final int id;
  final String name;
  final String phone;
  final String email;
  final String address;
  final int loyaltyPoints;
  final double totalSpent;
  final int transactionsCount;
  final double receivableBalance;
  final int openReceivablesCount;

  const _CustomerRecord({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    required this.loyaltyPoints,
    required this.totalSpent,
    required this.transactionsCount,
    this.receivableBalance = 0,
    this.openReceivablesCount = 0,
  });

  factory _CustomerRecord.fromJson(Map<String, dynamic> j) => _CustomerRecord(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '-') as String,
        phone: (j['phone'] ?? '') as String,
        email: (j['email'] ?? '') as String,
        address: (j['address'] ?? '') as String,
        loyaltyPoints: (j['loyalty_points'] as num?)?.toInt() ?? 0,
        totalSpent: (j['total_spent'] as num?)?.toDouble() ?? 0,
        transactionsCount: (j['transactions_count'] as num?)?.toInt() ?? 0,
        receivableBalance: (j['receivable_balance'] as num?)?.toDouble() ?? 0,
        openReceivablesCount: (j['open_receivables_count'] as num?)?.toInt() ?? 0,
      );
}

class CustomerScreen extends StatefulWidget {
  const CustomerScreen({super.key, this.initialOnlyKasbon = false});

  final bool initialOnlyKasbon;

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  static const _tabular = [FontFeature.tabularFigures()];

  int _tab = 0; // 0: Daftar Pelanggan, 1: Transaksi Pelanggan
  bool _loading = true;
  String? _error;
  String _query = '';

  List<_CustomerRecord> _customers = [];
  List<TransactionItem> _transactions = [];
  _CustomerRecord? _filterCustomer;
  double _totalReceivables = 0;
  late bool _onlyKasbon = widget.initialOnlyKasbon;

  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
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

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final api = context.read<AuthProvider>().api;
      final results = await Future.wait([
        api.get('/customers'),
        api.get(
          '/customers/transactions',
          query: _filterCustomer != null
              ? {'customer_id': _filterCustomer!.id}
              : null,
        ),
      ]);

      final customers = ((results[0]['customers'] as List?) ?? [])
          .map((e) => _CustomerRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      final totalRec =
          (results[0]['total_receivables'] as num?)?.toDouble() ?? 0;
      final transactions = ((results[1]['transactions'] as List?) ?? [])
          .map((e) => TransactionItem.fromJson(e as Map<String, dynamic>))
          .toList();

      if (!mounted) return;
      setState(() {
        _customers = customers;
        _totalReceivables = totalRec;
        _transactions = transactions;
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

  List<_CustomerRecord> get _filteredCustomers {
    final q = _query.trim().toLowerCase();
    return _customers.where((c) {
      if (_onlyKasbon && c.receivableBalance <= 0) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q) ||
          c.email.toLowerCase().contains(q);
    }).toList();
  }

  List<TransactionItem> get _filteredTransactions {
    final q = _query.trim().toLowerCase();
    return _transactions.where((t) {
      if (q.isEmpty) return true;
      return t.transactionCode.toLowerCase().contains(q) ||
          (t.customerName?.toLowerCase().contains(q) ?? false) ||
          t.paymentMethodName.toLowerCase().contains(q);
    }).toList();
  }

  InputDecoration _inputDec(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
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

  Future<void> _openCustomerForm({_CustomerRecord? editing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final phoneCtrl = TextEditingController(text: editing?.phone ?? '');
    final emailCtrl = TextEditingController(text: editing?.email ?? '');
    final addressCtrl = TextEditingController(text: editing?.address ?? '');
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
                'Periksa kembali data pelanggan yang wajib diisi.',
              );
              return;
            }
            setSheetState(() => saving = true);
            try {
              final api = context.read<AuthProvider>().api;
              final payload = {
                'name': nameCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'email': emailCtrl.text.trim(),
                'address': addressCtrl.text.trim(),
              };
              if (editing == null) {
                await api.post('/customers', data: payload);
              } else {
                await api.put('/customers/${editing.id}', data: payload);
              }
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadAll(silent: true);
              _toast(
                editing == null
                    ? 'Pelanggan berhasil ditambahkan.'
                    : 'Data pelanggan diperbarui.',
              );
            } catch (e) {
              if (ctx.mounted) setSheetState(() => saving = false);
              _toast(e.toString(), isError: true);
            }
          }

          Future<void> deleteCustomer() async {
            if (editing == null || saving) return;
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (dCtx) => AlertDialog(
                title: const Text('Hapus Pelanggan?'),
                content: Text(
                  'Pelanggan "${editing.name}" akan dihapus dari daftar toko.',
                ),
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
                  .delete('/customers/${editing.id}');
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadAll(silent: true);
              _toast('Pelanggan berhasil dihapus.');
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
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.9,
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
                              editing == null
                                  ? 'Tambah Pelanggan'
                                  : 'Edit Pelanggan',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (editing != null)
                            IconButton(
                              tooltip: 'Hapus Pelanggan',
                              onPressed: saving ? null : deleteCustomer,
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
                                controller: nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                decoration: _inputDec('Nama Pelanggan'),
                                validator: (v) =>
                                    (v == null || v.trim().length < 2)
                                        ? 'Nama minimal 2 karakter'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: phoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: _inputDec(
                                  'No. Telepon / WhatsApp',
                                  hint: '0812xxxxxxxx',
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: _inputDec(
                                  'Email (Opsional)',
                                  hint: 'pelanggan@email.com',
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: addressCtrl,
                                maxLines: 2,
                                decoration: _inputDec('Alamat (Opsional)'),
                              ),
                              const SizedBox(height: 20),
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
                                              ? 'Simpan Pelanggan'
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
      nameCtrl.dispose();
      phoneCtrl.dispose();
      emailCtrl.dispose();
      addressCtrl.dispose();
    });
  }

  Future<void> _openKasbonSheet(_CustomerRecord customer) async {
    final storeName = context.read<AuthProvider>().store?.name ?? 'MejaKas';
    final changed = await showCustomerKasbonSheet(
      context,
      customerId: customer.id,
      customerName: customer.name,
      customerPhone: customer.phone,
      storeName: storeName,
    );
    if (changed && mounted) {
      await _loadAll(silent: true);
    }
  }

  void _viewCustomerTransactions(_CustomerRecord customer) {
    setState(() {
      _filterCustomer = customer;
      _tab = 1;
    });
    _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<PosProvider>().store ??
        context.read<AuthProvider>().store;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        title: const Text(
          'Pelanggan',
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
              onPressed: () => _openCustomerForm(),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text(
                'Tambah',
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
          // ── Segmented Tabs + Search Bar ────────────────────────────────────
          Container(
            color: AppColors.paper,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          _TabPill(
                            label: 'Daftar Pelanggan',
                            count: _customers.length,
                            selected: _tab == 0,
                            onTap: () => setState(() => _tab = 0),
                          ),
                          _TabPill(
                            label: 'Transaksi Pelanggan',
                            count: _transactions.length,
                            selected: _tab == 1,
                            onTap: () => setState(() => _tab = 1),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: _tab == 0
                            ? 'Cari nama, nomor HP, atau email...'
                            : 'Cari kode struk atau nama pelanggan...',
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
                    if (_tab == 1 && _filterCustomer != null) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: InputChip(
                          label: Text(
                            'Pelanggan: ${_filterCustomer!.name}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                          backgroundColor: AppColors.orangeSoft,
                          side: const BorderSide(color: AppColors.orangeBorder),
                          onDeleted: () {
                            setState(() => _filterCustomer = null);
                            _loadAll();
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // ── Content List ───────────────────────────────────────────────────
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
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.slate600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _loadAll,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: AppColors.navy,
                        onRefresh: _loadAll,
                        child: _tab == 0
                            ? _buildCustomerList()
                            : _buildTransactionList(store),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerList() {
    final items = _filteredCustomers;
    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 36,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.people_outline_rounded,
                      size: 34,
                      color: AppColors.slate400,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Belum ada pelanggan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Tambahkan data pelanggan untuk mencatat poin & riwayat belanja.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: AppColors.slate500),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.navy,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _openCustomerForm(),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Tambah Pelanggan'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        if (_totalReceivables > 0) ...[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 20,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Kasbon Belum Lunas',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate600,
                            ),
                          ),
                          Text(
                            formatRupiah(_totalReceivables),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.danger,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilterChip(
                      label: const Text(
                        'Kasbon',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      selected: _onlyKasbon,
                      selectedColor: AppColors.danger.withValues(alpha: 0.16),
                      checkmarkColor: AppColors.danger,
                      onSelected: (v) => setState(() => _onlyKasbon = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        indent: 68,
                        endIndent: 16,
                        color: AppColors.border,
                      ),
                    _buildCustomerRow(items[i]),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCustomerRow(_CustomerRecord c) {
    final initial =
        (c.name.isNotEmpty ? c.name[0] : 'P').toUpperCase();

    return InkWell(
      onTap: () => _openCustomerForm(editing: c),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.paper,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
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
                      Flexible(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      if (c.receivableBalance > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            'Kasbon ${formatRupiah(c.receivableBalance)}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.danger,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ),
                      ],
                      if (c.loyaltyPoints > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.orangeSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${c.loyaltyPoints} poin',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.amberDeep,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (c.phone.isNotEmpty) c.phone,
                      if (c.email.isNotEmpty) c.email,
                      if (c.phone.isEmpty && c.email.isEmpty)
                        'Belum ada kontak',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${c.transactionsCount} transaksi · ${formatRupiah(c.totalSpent)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.slate600,
                      fontFeatures: _tabular,
                    ),
                  ),
                  if (c.receivableBalance > 0) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        SizedBox(
                          height: 30,
                          child: FilledButton.icon(
                            onPressed: () => _openKasbonSheet(c),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.navy,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              Icons.payments_outlined,
                              size: 14,
                            ),
                            label: const Text(
                              'Bayar / Detail',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 30,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final storeName =
                                  context.read<AuthProvider>().store?.name ??
                                      'MejaKas';
                              launchKasbonWhatsAppReminder(
                                storeName: storeName,
                                customerName: c.name,
                                customerPhone: c.phone,
                                totalBalance: c.receivableBalance,
                                onNotice: _toast,
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.green,
                              side: BorderSide(
                                color: AppColors.green.withValues(alpha: 0.45),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(
                              Icons.chat_rounded,
                              size: 14,
                              color: AppColors.green,
                            ),
                            label: const Text(
                              'Tagih WA',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Buku Kasbon',
              onPressed: () => _openKasbonSheet(c),
              icon: Icon(
                Icons.account_balance_wallet_outlined,
                size: 19,
                color: c.receivableBalance > 0
                    ? AppColors.danger
                    : AppColors.slate500,
              ),
            ),
            IconButton(
              tooltip: 'Lihat Transaksi',
              onPressed: () => _viewCustomerTransactions(c),
              icon: const Icon(
                Icons.receipt_long_outlined,
                size: 19,
                color: AppColors.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionList(StoreInfo? store) {
    final items = _filteredTransactions;
    if (items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 36,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.receipt_long_outlined,
                      size: 34,
                      color: AppColors.slate400,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _filterCustomer != null
                          ? 'Belum ada transaksi untuk ${_filterCustomer!.name}'
                          : 'Belum ada transaksi pelanggan',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Transaksi kasir yang memilih pelanggan akan tercatat di sini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: AppColors.slate500),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        if (_totalReceivables > 0) ...[
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.danger.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 20,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Kasbon Belum Lunas',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate600,
                            ),
                          ),
                          Text(
                            formatRupiah(_totalReceivables),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.danger,
                              fontFeatures: _tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilterChip(
                      label: const Text(
                        'Kasbon',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                      selected: _onlyKasbon,
                      selectedColor: AppColors.danger.withValues(alpha: 0.16),
                      checkmarkColor: AppColors.danger,
                      onSelected: (v) => setState(() => _onlyKasbon = v),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: AppColors.border,
                      ),
                    InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ReceiptScreen(
                            store: store,
                            transaction: items[i],
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    items[i].customerName ?? 'Pelanggan',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${items[i].transactionCode} · ${items[i].paymentMethodName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.slate500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    formatDateTime(items[i].createdAt),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.slate400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  formatRupiah(items[i].totalAmount),
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                    fontFeatures: _tabular,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${items[i].items.length} item',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.slate500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: AppColors.slate400,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _TabPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.navy : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            '$label ($count)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.slate600,
            ),
          ),
        ),
      ),
    );
  }
}

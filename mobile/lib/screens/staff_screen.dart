import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../utils/form_feedback.dart';

class _StaffRecord {
  final int id;
  final String name;
  final String email;
  final String role;
  final bool isActive;
  final bool isCurrentUser;

  const _StaffRecord({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
    required this.isCurrentUser,
  });

  factory _StaffRecord.fromJson(Map<String, dynamic> j) => _StaffRecord(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '-') as String,
        email: (j['email'] ?? '') as String,
        role: (j['role'] ?? 'staff') as String,
        isActive: j['is_active'] != false,
        isCurrentUser: j['is_current_user'] == true,
      );
}

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  bool _loading = true;
  String? _error;
  String _query = '';
  bool _canManage = false;
  int? _maxStaff;
  List<_StaffRecord> _staff = [];
  List<String> _roles = const ['admin', 'cashier', 'staff'];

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
      final res = await api.get('/staff');
      final list = ((res['staff'] as List?) ?? [])
          .map((e) => _StaffRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      final roles = ((res['roles'] as List?) ?? [])
          .map((e) => e.toString())
          .where((r) => r.isNotEmpty)
          .toList();

      if (!mounted) return;
      setState(() {
        _staff = list;
        if (roles.isNotEmpty) _roles = roles;
        _canManage = res['can_manage'] == true;
        _maxStaff = (res['max_staff'] as num?)?.toInt();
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

  List<_StaffRecord> get _filteredStaff {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _staff;
    return _staff
        .where(
          (s) =>
              s.name.toLowerCase().contains(q) ||
              s.email.toLowerCase().contains(q) ||
              s.role.toLowerCase().contains(q),
        )
        .toList();
  }

  String _roleLabel(String role) {
    switch (role.toLowerCase()) {
      case 'owner':
        return 'Pemilik';
      case 'admin':
        return 'Admin';
      case 'cashier':
      case 'kasir':
        return 'Kasir';
      default:
        return role.isNotEmpty
            ? '${role[0].toUpperCase()}${role.substring(1)}'
            : 'Staf';
    }
  }

  InputDecoration _inputDec(String label, {String? hint, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffix,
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

  Future<void> _openStaffForm({_StaffRecord? editing}) async {
    if (!_canManage) {
      _toast(
        'Hanya pemilik atau admin toko yang dapat mengelola karyawan.',
        isError: true,
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final emailCtrl = TextEditingController(text: editing?.email ?? '');
    final passCtrl = TextEditingController();

    final availableRoles = <String>{
      ..._roles,
      if (editing != null) editing.role,
    }.toList();

    String selectedRole = editing?.role ??
        (availableRoles.contains('cashier')
            ? 'cashier'
            : availableRoles.first);
    bool isActive = editing?.isActive ?? true;
    bool obscurePass = true;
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
                    'Periksa kembali nama, email, dan kata sandi karyawan yang bertanda merah.';
              });
              showFormValidationAlert(
                context,
                'Periksa kembali nama, email, dan kata sandi karyawan yang wajib diisi.',
              );
              return;
            }
            setSheetState(() {
              saving = true;
              formError = null;
            });
            try {
              final api = context.read<AuthProvider>().api;
              if (editing == null) {
                await api.post(
                  '/staff',
                  data: {
                    'name': nameCtrl.text.trim(),
                    'email': emailCtrl.text.trim().toLowerCase(),
                    'password': passCtrl.text,
                    'role': selectedRole,
                  },
                );
              } else {
                await api.put(
                  '/staff/${editing.id}',
                  data: {
                    'name': nameCtrl.text.trim(),
                    'email': emailCtrl.text.trim().toLowerCase(),
                    if (passCtrl.text.isNotEmpty) 'password': passCtrl.text,
                    'role': selectedRole,
                    if (!editing.isCurrentUser) 'is_active': isActive,
                  },
                );
              }
              if (ctx.mounted) Navigator.pop(ctx);
              await _load(silent: true);
              _toast(
                editing == null
                    ? 'Karyawan berhasil ditambahkan.'
                    : 'Data karyawan diperbarui.',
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

          Future<void> deleteStaff() async {
            if (editing == null || editing.isCurrentUser || saving) return;
            final ok = await showDialog<bool>(
              context: ctx,
              builder: (dCtx) => AlertDialog(
                title: const Text('Hapus Karyawan?'),
                content: Text(
                  'Akses "${editing.name}" ke toko ini akan langsung dicabut.',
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
              final api = context.read<AuthProvider>().api;
              await api.delete('/staff/${editing.id}');
              if (ctx.mounted) Navigator.pop(ctx);
              await _load(silent: true);
              _toast('Karyawan berhasil dihapus.');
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
                              editing == null
                                  ? 'Tambah Karyawan'
                                  : 'Edit Karyawan',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (editing != null && !editing.isCurrentUser)
                            IconButton(
                              tooltip: 'Hapus Karyawan',
                              onPressed: saving ? null : deleteStaff,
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
                                decoration: _inputDec('Nama Karyawan'),
                                validator: (v) =>
                                    (v == null || v.trim().length < 2)
                                        ? 'Nama minimal 2 karakter'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: _inputDec(
                                  'Email Login',
                                  hint: 'kasir@toko.com',
                                ),
                                validator: (v) =>
                                    (v == null || !v.contains('@'))
                                        ? 'Masukkan email yang valid'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: passCtrl,
                                obscureText: obscurePass,
                                decoration: _inputDec(
                                  editing == null
                                      ? 'Kata Sandi'
                                      : 'Kata Sandi Baru (Opsional)',
                                  hint: editing == null
                                      ? 'Minimal 8 karakter'
                                      : 'Kosongkan jika tidak diubah',
                                  suffix: IconButton(
                                    icon: Icon(
                                      obscurePass
                                          ? Icons.visibility_off_outlined
                                          : Icons.visibility_outlined,
                                      size: 19,
                                      color: AppColors.slate500,
                                    ),
                                    onPressed: () => setSheetState(
                                      () => obscurePass = !obscurePass,
                                    ),
                                  ),
                                ),
                                validator: (v) {
                                  if (editing == null &&
                                      (v == null || v.length < 8)) {
                                    return 'Kata sandi minimal 8 karakter';
                                  }
                                  if (editing != null &&
                                      v != null &&
                                      v.isNotEmpty &&
                                      v.length < 8) {
                                    return 'Kata sandi minimal 8 karakter';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: selectedRole,
                                decoration: _inputDec('Jabatan / Role'),
                                items: availableRoles
                                    .map(
                                      (r) => DropdownMenuItem(
                                        value: r,
                                        child: Text(_roleLabel(r)),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setSheetState(() => selectedRole = v);
                                  }
                                },
                              ),
                              if (editing != null && !editing.isCurrentUser) ...[
                                const SizedBox(height: 10),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  activeThumbColor: AppColors.navy,
                                  title: const Text(
                                    'Status Aktif',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'Nonaktifkan untuk mencabut akses login',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.slate500,
                                    ),
                                  ),
                                  value: isActive,
                                  onChanged: (v) =>
                                      setSheetState(() => isActive = v),
                                ),
                              ],
                              const SizedBox(height: 16),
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
                                              ? 'Simpan Karyawan'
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
      emailCtrl.dispose();
      passCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredStaff;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        title: const Text(
          'Karyawan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        actions: [
          if (_canManage)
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
                onPressed: () => _openStaffForm(),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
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
                        hintText: 'Cari nama, email, atau jabatan...',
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
                    if (_maxStaff != null && _maxStaff! > 0) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Total anggota: ${_staff.length} orang (kuota paket: $_maxStaff)',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.slate500,
                          ),
                        ),
                      ),
                    ],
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
                                        child: const Column(
                                          children: [
                                            Icon(
                                              Icons.badge_outlined,
                                              size: 34,
                                              color: AppColors.slate400,
                                            ),
                                            SizedBox(height: 10),
                                            Text(
                                              'Belum ada data karyawan',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  32,
                                ),
                                children: [
                                  Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 680),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Column(
                                          children: [
                                            for (var i = 0;
                                                i < items.length;
                                                i++) ...[
                                              if (i > 0)
                                                const Divider(
                                                  height: 1,
                                                  indent: 68,
                                                  endIndent: 16,
                                                  color: AppColors.border,
                                                ),
                                              _buildStaffRow(items[i]),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaffRow(_StaffRecord s) {
    final initial = (s.name.isNotEmpty ? s.name[0] : 'K').toUpperCase();

    return InkWell(
      onTap: _canManage ? () => _openStaffForm(editing: s) : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: s.isActive ? AppColors.navy : AppColors.slate200,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: s.isActive ? Colors.white : AppColors.slate500,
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
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      if (s.isCurrentUser) ...[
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
                          child: const Text(
                            'Anda',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.amberDeep,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate500,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Text(
                          _roleLabel(s.role),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: s.isActive
                              ? AppColors.greenSoft
                              : const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          s.isActive ? 'Aktif' : 'Nonaktif',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color:
                                s.isActive ? AppColors.green : AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_canManage)
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.slate400,
              ),
          ],
        ),
      ),
    );
  }
}

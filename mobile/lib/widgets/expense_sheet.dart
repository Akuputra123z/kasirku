import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';

const List<String> kExpenseCategories = [
  'Operasional',
  'Belanja Bahan',
  'Listrik & Air',
  'Gaji',
  'Sewa',
  'Lainnya',
];

/// Bottom sheet modern (keyboard-safe) untuk mencatat Kas Keluar / Pengeluaran
/// Operasional. Mengembalikan `true` jika berhasil disimpan ke server.
Future<bool> showAddExpenseSheet(
  BuildContext context, {
  bool attachToActiveShift = true,
  String title = 'Catat Kas Keluar',
  String subtitle = 'Pengeluaran laci otomatis memotong kas shift aktif.',
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AddExpenseSheetBody(
      attachToActiveShift: attachToActiveShift,
      title: title,
      subtitle: subtitle,
    ),
  );
  return result == true;
}

class _AddExpenseSheetBody extends StatefulWidget {
  const _AddExpenseSheetBody({
    required this.attachToActiveShift,
    required this.title,
    required this.subtitle,
  });

  final bool attachToActiveShift;
  final String title;
  final String subtitle;

  @override
  State<_AddExpenseSheetBody> createState() => _AddExpenseSheetBodyState();
}

class _AddExpenseSheetBodyState extends State<_AddExpenseSheetBody> {
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _category = kExpenseCategories.first;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final amount = double.tryParse(
          _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    final notes = _notesCtrl.text.trim();

    if (amount < 100) {
      setState(() => _error = 'Masukkan nominal pengeluaran minimal Rp 100.');
      return;
    }
    if (notes.length < 2) {
      setState(() => _error = 'Tulis keterangan pengeluaran (mis. Beli es batu).');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await context.read<AuthProvider>().api.post(
        '/shifts/expenses',
        data: {
          'category': _category,
          'amount': amount,
          'notes': notes,
          'attach_to_active_shift': widget.attachToActiveShift,
        },
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          22,
          4,
          22,
          MediaQuery.of(context).viewInsets.bottom + 22,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.slate500,
              ),
            ),
            const SizedBox(height: 16),

            // Category selector chips
            const Text(
              'Kategori',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: kExpenseCategories.map((cat) {
                final selected = cat == _category;
                return ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: AppColors.navy,
                  backgroundColor: AppColors.slate50,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.ink,
                  ),
                  side: BorderSide(
                    color: selected ? AppColors.navy : AppColors.border,
                  ),
                  onSelected: _saving
                      ? null
                      : (_) => setState(() => _category = cat),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Amount
            TextField(
              controller: _amountCtrl,
              enabled: !_saving,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
              decoration: const InputDecoration(
                labelText: 'Nominal Pengeluaran',
                prefixText: 'Rp ',
                hintText: '15000',
              ),
            ),
            const SizedBox(height: 12),

            // Notes
            TextField(
              controller: _notesCtrl,
              enabled: !_saving,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Keterangan',
                hintText: 'Contoh: Beli es batu / plastik / token listrik',
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.danger,
                ),
              ),
            ],
            const SizedBox(height: 18),

            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: _saving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.navy,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Simpan Pengeluaran',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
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

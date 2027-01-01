/// Validasi ketat, normalisasi nomor HP (+628 -> 08), format preview 4-digit,
/// dan deduplikasi SKU pascabayar untuk PPOB Mobile agar 100% sinkron dengan Web.
enum PpobTargetStatus { empty, incomplete, invalid, valid }

class PpobTargetValidation {
  final bool valid;
  final PpobTargetStatus status;
  final String message;
  final String? detectedOperator;

  const PpobTargetValidation({
    required this.valid,
    required this.status,
    required this.message,
    this.detectedOperator,
  });
}

const Map<String, List<String>> _kIndoOperatorPrefixes = {
  'Telkomsel': ['0811', '0812', '0813', '0821', '0822', '0823', '0851', '0852', '0853'],
  'Indosat': ['0814', '0815', '0816', '0855', '0856', '0857', '0858'],
  'XL': ['0817', '0818', '0819', '0859', '0877', '0878'],
  'Axis': ['0831', '0832', '0833', '0838'],
  'Tri': ['0895', '0896', '0897', '0898', '0899'],
  'Smartfren': ['0881', '0882', '0883', '0884', '0885', '0886', '0887', '0888', '0889'],
};

String? detectPpobOperator(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D+'), '');
  if (digits.length < 4) return null;
  final prefix = digits.substring(0, 4);
  for (final entry in _kIndoOperatorPrefixes.entries) {
    if (entry.value.contains(prefix)) return entry.key;
  }
  return null;
}

/// Menormalkan nomor HP Indonesia berawalan +628 / 628 -> 08 saat kasir menempel dari WhatsApp.
String normalizePpobTargetInput(
  String raw, {
  required bool digitsOnly,
  bool normalizeIndoPhone = false,
  int maxLength = 30,
}) {
  var cleaned = digitsOnly
      ? raw.replaceAll(RegExp(r'\D+'), '')
      : raw.replaceAll(RegExp(r'[^a-zA-Z0-9._@-]'), '');

  if (normalizeIndoPhone && cleaned.startsWith('628')) {
    cleaned = '0${cleaned.substring(2)}';
  }
  if (cleaned.length > maxLength) {
    cleaned = cleaned.substring(0, maxLength);
  }
  return cleaned;
}

bool _passesLuhn(String digits) {
  var sum = 0;
  var shouldDouble = false;
  for (var i = digits.length - 1; i >= 0; i--) {
    final d = int.tryParse(digits[i]);
    if (d == null) return false;
    var val = d;
    if (shouldDouble) {
      val *= 2;
      if (val > 9) val -= 9;
    }
    sum += val;
    shouldDouble = !shouldDouble;
  }
  return sum % 10 == 0;
}

/// Validasi format nomor tujuan per kategori PPOB.
PpobTargetValidation validatePpobTarget({
  required String category,
  required String rawValue,
  bool isBpjsKetenagakerjaan = false,
}) {
  final value = rawValue.trim();
  if (value.isEmpty) {
    return const PpobTargetValidation(
      valid: false,
      status: PpobTargetStatus.empty,
      message: '',
    );
  }

  final key = category.trim().toLowerCase();

  // Pulsa & Paket Data
  if (key.contains('pulsa') || key.contains('data')) {
    if (!value.startsWith('08')) {
      return const PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.invalid,
        message: 'Nomor HP Indonesia harus diawali 08 (contoh: 081234567890).',
      );
    }
    final op = detectPpobOperator(value);
    if (value.length >= 4 && op == null) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.invalid,
        message:
            'Prefix "${value.substring(0, 4)}" tidak dikenali sebagai operator Indonesia.',
      );
    }
    if (value.length < 10) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.incomplete,
        message:
            'Nomor HP minimal 10 digit (${value.length}/10)${op != null ? ' · Operator: $op' : ''}.',
        detectedOperator: op,
      );
    }
    if (value.length > 13) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.invalid,
        message: 'Nomor HP maksimal 13 digit. Periksa kelebihan angka.',
        detectedOperator: op,
      );
    }
    return PpobTargetValidation(
      valid: true,
      status: PpobTargetStatus.valid,
      message: 'Nomor ${op ?? 'HP'} valid (${value.length} digit).',
      detectedOperator: op,
    );
  }

  // Listrik PLN
  if (key.contains('pln') || key.contains('listrik')) {
    if (value.length < 11) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.incomplete,
        message:
            'Nomor Meter / ID Pelanggan PLN harus 11–12 digit (${value.length}/11).',
      );
    }
    if (value.length > 12) {
      return const PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.invalid,
        message: 'Nomor Meter / ID Pelanggan PLN maksimal 12 digit.',
      );
    }
    return PpobTargetValidation(
      valid: true,
      status: PpobTargetStatus.valid,
      message:
          'Format ${value.length == 11 ? 'Nomor Meter' : 'ID Pelanggan'} PLN valid (${value.length} digit). Klik "Cek ID" untuk verifikasi nama.',
    );
  }

  // Uang Elektronik / E-Money
  if (key.contains('e-money') ||
      key.contains('emoney') ||
      key.contains('uang elektronik') ||
      key.contains('wallet') ||
      key.contains('tol')) {
    if (value.startsWith('08')) {
      final op = detectPpobOperator(value);
      if (value.length >= 4 && op == null) {
        return PpobTargetValidation(
          valid: false,
          status: PpobTargetStatus.invalid,
          message: 'Prefix nomor HP "${value.substring(0, 4)}" tidak valid.',
        );
      }
      if (value.length < 10) {
        return PpobTargetValidation(
          valid: false,
          status: PpobTargetStatus.incomplete,
          message: 'Nomor HP e-wallet minimal 10 digit (${value.length}/10).',
        );
      }
      if (value.length <= 13) {
        return PpobTargetValidation(
          valid: true,
          status: PpobTargetStatus.valid,
          message: 'Nomor HP e-wallet valid (${value.length} digit).',
          detectedOperator: op,
        );
      }
      return const PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.invalid,
        message: 'Nomor HP maksimal 13 digit (atau 16 digit kartu e-money).',
      );
    }
    if (value.length == 16) {
      return const PpobTargetValidation(
        valid: true,
        status: PpobTargetStatus.valid,
        message: 'Nomor kartu e-money valid (16 digit).',
      );
    }
    if (value.length < 16) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.incomplete,
        message:
            'Masukkan nomor HP awalan 08 (10–13 digit) atau 16 digit kartu e-money (${value.length}/16).',
      );
    }
    return const PpobTargetValidation(
      valid: false,
      status: PpobTargetStatus.invalid,
      message: 'Nomor kartu e-money harus tepat 16 digit.',
    );
  }

  // BPJS Kesehatan & Ketenagakerjaan
  if (key.contains('bpjs')) {
    if (value.length < 11) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.incomplete,
        message: isBpjsKetenagakerjaan
            ? 'NIK / No. KPJ minimal 11–16 digit (${value.length}/16).'
            : 'Nomor kartu BPJS Kesehatan minimal 11–16 digit (${value.length}/13).',
      );
    }
    if (value.length > 16) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.invalid,
        message: isBpjsKetenagakerjaan
            ? 'NIK / No. KPJ maksimal 16 digit.'
            : 'Nomor kartu BPJS Kesehatan maksimal 16 digit.',
      );
    }
    return PpobTargetValidation(
      valid: true,
      status: PpobTargetStatus.valid,
      message: isBpjsKetenagakerjaan
          ? 'Format ${value.length == 16 ? 'NIK' : 'No. KPJ'} valid (${value.length} digit).'
          : 'Format nomor BPJS Kesehatan valid (${value.length} digit).',
    );
  }

  // Kartu Kredit (Luhn checksum)
  if (key.contains('kartu kredit')) {
    if (value.length < 16) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.incomplete,
        message: 'Nomor kartu kredit harus 16 digit (${value.length}/16).',
      );
    }
    if (value.length > 16 || !_passesLuhn(value)) {
      return const PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.invalid,
        message: 'Nomor kartu kredit tidak valid (gagal checksum). Periksa salah ketik.',
      );
    }
    return const PpobTargetValidation(
      valid: true,
      status: PpobTargetStatus.valid,
      message: 'Format 16 digit kartu kredit valid.',
    );
  }

  // Pajak PBB
  if (key.contains('pbb')) {
    if (value.length < 10) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.incomplete,
        message: 'NOP PBB minimal 10–18 digit (${value.length}/18).',
      );
    }
    return PpobTargetValidation(
      valid: true,
      status: PpobTargetStatus.valid,
      message: 'Format NOP PBB valid (${value.length} digit).',
    );
  }

  // Games
  if (key.contains('game')) {
    if (value.length < 4) {
      return PpobTargetValidation(
        valid: false,
        status: PpobTargetStatus.incomplete,
        message: 'User ID game minimal 4 karakter (${value.length}/4).',
      );
    }
    return PpobTargetValidation(
      valid: true,
      status: PpobTargetStatus.valid,
      message: 'User ID game valid (${value.length} karakter).',
    );
  }

  // PDAM / Internet / Pascabayar / Voucher / lainnya
  final minLen = key.contains('pdam') || key.contains('air') ? 5 : 6;
  if (value.length < minLen) {
    return PpobTargetValidation(
      valid: false,
      status: PpobTargetStatus.incomplete,
      message: 'Minimal $minLen karakter (${value.length}/$minLen).',
    );
  }
  return PpobTargetValidation(
    valid: true,
    status: PpobTargetStatus.valid,
    message: 'Format nomor tujuan valid (${value.length} karakter).',
  );
}

/// Memformat nomor tujuan per 4 digit (mis. 0812-3456-7890) agar mudah cek salah ketik.
String formatPpobTargetPreview(String raw, {required bool numericOnly}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '-';
  if (!numericOnly || !RegExp(r'^\d+$').hasMatch(trimmed)) return trimmed;
  final buf = StringBuffer();
  for (var i = 0; i < trimmed.length; i++) {
    if (i > 0 && i % 4 == 0) buf.write('-');
    buf.write(trimmed[i]);
  }
  return buf.toString();
}

/// Deduplikasi produk pascabayar dengan nama sama (mis. 2 SKU "Bpjs Kesehatan"),
/// mempertahankan SKU dengan modal (`costOf`) paling murah untuk toko.
List<T> deduplicatePpobByName<T>(
  List<T> items, {
  required String Function(T item) nameOf,
  required double Function(T item) costOf,
}) {
  final map = <String, T>{};
  for (final item in items) {
    final key = nameOf(item).trim().toLowerCase();
    final existing = map[key];
    if (existing == null || costOf(item) < costOf(existing)) {
      map[key] = item;
    }
  }
  final result = map.values.toList();
  result.sort((a, b) => nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase()));
  return result;
}

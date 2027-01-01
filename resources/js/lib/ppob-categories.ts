export type PpobInputKind =
    | 'phone'
    | 'pln'
    | 'emoney'
    | 'game'
    | 'voucher'
    | 'bpjs'
    | 'pdam'
    | 'postpaid_bill'
    | 'generic';

export interface PpobCategoryMeta {
    /** Canonical key untuk deduplikasi kategori */
    key: string;
    /** Label bersih yang ditampilkan di Grid Ikon */
    label: string;
    /** Path ikon PNG di /images/ppob/ */
    icon: string;
    /** Urutan prioritas tampilan di grid */
    priority: number;
    /** Jenis form dinamis yang ditampilkan saat kategori diklik */
    inputKind: PpobInputKind;
    /** Label input utama */
    inputLabel: string;
    /** Placeholder input utama */
    inputPlaceholder: string;
    /** Teks bantuan singkat di bawah input */
    helperText: string;
    /** Apakah input hanya menerima angka */
    numericOnly: boolean;
    /** Panjang minimum nomor/ID tujuan */
    minLength: number;
    /** Panjang maksimum nomor/ID tujuan */
    maxLength: number;
    /** Apakah menampilkan input tambahan Zone/Server ID (khusus Game) */
    hasZoneId?: boolean;
    /** Apakah mendukung Cek Tagihan Pascabayar (inq-pasca) */
    supportsBillInquiry?: boolean;
    /** Apakah mendukung Cek Nama/Daya PLN (inquiry-pln) */
    supportsPlnInquiry?: boolean;
    /** Apakah kategori ini menampilkan pemilih BPJS Kesehatan vs Ketenagakerjaan */
    isBpjs?: boolean;
    /** Semua nilai raw category dari backend yang tergabung dalam kategori ini */
    rawCategories: string[];
}

interface CategoryRule {
    key: string;
    label: string;
    icon: string;
    priority: number;
    inputKind: PpobInputKind;
    inputLabel: string;
    inputPlaceholder: string;
    helperText: string;
    numericOnly: boolean;
    minLength: number;
    maxLength: number;
    hasZoneId?: boolean;
    supportsBillInquiry?: boolean;
    supportsPlnInquiry?: boolean;
    isBpjs?: boolean;
    match: (lower: string) => boolean;
}

const CATEGORY_RULES: CategoryRule[] = [
    {
        key: 'pulsa',
        label: 'Pulsa',
        icon: '/images/ppob/pulsa.png',
        priority: 1,
        inputKind: 'phone',
        inputLabel: 'Nomor HP Tujuan',
        inputPlaceholder: 'Contoh: 081234567890',
        helperText: 'Operator (Telkomsel, Indosat, XL, Tri, dll.) otomatis terdeteksi dari nomor HP.',
        numericOnly: true,
        minLength: 9,
        maxLength: 15,
        match: (c) => c === 'pulsa' || c.includes('pulsa'),
    },
    {
        key: 'paket-data',
        label: 'Paket Data',
        icon: '/images/ppob/paket-data.png',
        priority: 2,
        inputKind: 'phone',
        inputLabel: 'Nomor HP Tujuan Paket Data',
        inputPlaceholder: 'Contoh: 081234567890',
        helperText: 'Masukkan nomor HP pelanggan untuk menampilkan paket kuota sesuai operator.',
        numericOnly: true,
        minLength: 9,
        maxLength: 15,
        match: (c) => c === 'data' || c.includes('paket data') || c.includes('kuota'),
    },
    {
        key: 'listrik-pln',
        label: 'Listrik PLN',
        icon: '/images/ppob/listrik-pln.png',
        priority: 3,
        inputKind: 'pln',
        inputLabel: 'Nomor Meter / ID Pelanggan PLN',
        inputPlaceholder: 'Contoh: 32121533296',
        helperText: 'Klik "Cek PLN" untuk memastikan nama pelanggan & daya meteran sebelum bayar.',
        numericOnly: true,
        minLength: 10,
        maxLength: 14,
        supportsPlnInquiry: true,
        supportsBillInquiry: true,
        match: (c) => c === 'pln' || c.includes('listrik') || c.includes('pln'),
    },
    {
        key: 'uang-elektronik',
        label: 'Uang Elektronik',
        icon: '/images/ppob/uang-elektronik.png',
        priority: 4,
        inputKind: 'emoney',
        inputLabel: 'Nomor HP Akun E-Wallet',
        inputPlaceholder: 'Contoh: 081234567890',
        helperText: 'Pastikan nomor HP terdaftar di DANA, GoPay, OVO, ShopeePay, atau LinkAja.',
        numericOnly: true,
        minLength: 9,
        maxLength: 15,
        match: (c) =>
            c.includes('e-money') ||
            c.includes('emoney') ||
            c.includes('uang elektronik') ||
            c.includes('e-wallet') ||
            c.includes('dompet'),
    },
    {
        key: 'air-pdam',
        label: 'Air PDAM',
        icon: '/images/ppob/air-pdam.png',
        priority: 5,
        inputKind: 'pdam',
        inputLabel: 'Nomor Pelanggan / Sambungan PDAM',
        inputPlaceholder: 'Contoh: 55733110812205',
        helperText: 'Pilih wilayah PDAM, masukkan nomor pelanggan, lalu klik "Cek Tagihan".',
        numericOnly: true,
        minLength: 5,
        maxLength: 24,
        supportsBillInquiry: true,
        match: (c) => c.includes('pdam') || c.includes('air'),
    },
    {
        key: 'bpjs',
        label: 'BPJS',
        icon: '/images/ppob/bpjs.png',
        priority: 6,
        inputKind: 'bpjs',
        inputLabel: 'Nomor Kartu / Virtual Account BPJS',
        inputPlaceholder: 'Contoh: 0001234567890',
        helperText: 'Pilih jenis BPJS Kesehatan atau Ketenagakerjaan, lalu klik "Cek Tagihan".',
        numericOnly: true,
        minLength: 11,
        maxLength: 20,
        supportsBillInquiry: true,
        isBpjs: true,
        match: (c) => c.includes('bpjs'),
    },
    {
        key: 'game',
        label: 'Games',
        icon: '/images/ppob/game.png',
        priority: 7,
        inputKind: 'game',
        inputLabel: 'User ID Game',
        inputPlaceholder: 'Contoh: 123456789',
        helperText: 'Masukkan User ID game (dan Zone/Server ID jika diminta oleh game, mis. Mobile Legends).',
        numericOnly: false,
        minLength: 3,
        maxLength: 40,
        hasZoneId: true,
        match: (c) => c.includes('game'),
    },
    {
        key: 'voucher',
        label: 'Voucher',
        icon: '/images/ppob/voucher.png',
        priority: 8,
        inputKind: 'voucher',
        inputLabel: 'Nomor HP / ID Tujuan Voucher',
        inputPlaceholder: 'Contoh: 081234567890 atau ID Akun',
        helperText: 'Kode voucher akan muncul di struk setelah transaksi berhasil.',
        numericOnly: false,
        minLength: 4,
        maxLength: 40,
        match: (c) => c.includes('voucher') || c.includes('streaming') || c.includes('masa aktif'),
    },
    {
        key: 'internet-tv',
        label: 'Internet & TV',
        icon: '/images/ppob/internet-tv.png',
        priority: 9,
        inputKind: 'postpaid_bill',
        inputLabel: 'Nomor Pelanggan Internet / TV Kabel',
        inputPlaceholder: 'Contoh: 122345678901',
        helperText: 'Masukkan nomor pelanggan IndiHome, Biznet, First Media, MNC Vision, dll.',
        numericOnly: true,
        minLength: 6,
        maxLength: 24,
        supportsBillInquiry: true,
        match: (c) => c.includes('internet') || c.includes('tv') || c.includes('indihome'),
    },
    {
        key: 'pascabayar',
        label: 'Pascabayar',
        icon: '/images/ppob/pascabayar.png',
        priority: 10,
        inputKind: 'postpaid_bill',
        inputLabel: 'Nomor HP / ID Tagihan Pascabayar',
        inputPlaceholder: 'Contoh: 08112345678',
        helperText: 'Klik "Cek Tagihan" untuk melihat nominal tagihan resmi sebelum pembayaran.',
        numericOnly: true,
        minLength: 6,
        maxLength: 24,
        supportsBillInquiry: true,
        match: (c) => c.includes('pasca') || c.includes('hp pasca') || c.includes('gas'),
    },
    {
        key: 'angsuran-kredit',
        label: 'Angsuran Kredit',
        icon: '/images/ppob/angsuran-kredit.png',
        priority: 11,
        inputKind: 'postpaid_bill',
        inputLabel: 'Nomor Kontrak / Pelanggan Multifinance',
        inputPlaceholder: 'Contoh: 880123456789',
        helperText: 'Masukkan nomor kontrak FIF, ADIRA, BAF, WOM, atau lembaga pembiayaan lainnya.',
        numericOnly: true,
        minLength: 6,
        maxLength: 24,
        supportsBillInquiry: true,
        match: (c) => c.includes('multifinance') || c.includes('angsuran') || c.includes('cicilan'),
    },
    {
        key: 'pajak-pbb',
        label: 'Pajak PBB',
        icon: '/images/ppob/pajak-pbb.png',
        priority: 12,
        inputKind: 'postpaid_bill',
        inputLabel: 'Nomor Objek Pajak (NOP) PBB',
        inputPlaceholder: 'Contoh: 331701000100100010',
        helperText: 'Masukkan 18 digit NOP PBB sesuai SPPT untuk cek tagihan.',
        numericOnly: true,
        minLength: 10,
        maxLength: 24,
        supportsBillInquiry: true,
        match: (c) => c.includes('pbb') || c.includes('pajak'),
    },
    {
        key: 'kartu-kredit',
        label: 'Kartu Kredit',
        icon: '/images/ppob/kartu-kredit.png',
        priority: 13,
        inputKind: 'postpaid_bill',
        inputLabel: 'Nomor Kartu Kredit',
        inputPlaceholder: 'Contoh: 4123456789012345',
        helperText: 'Pastikan 16 digit nomor kartu kredit sudah benar sebelum cek tagihan.',
        numericOnly: true,
        minLength: 12,
        maxLength: 20,
        supportsBillInquiry: true,
        match: (c) => c.includes('kartu kredit') || c.includes('credit card'),
    },
    {
        key: 'bayar-spt',
        label: 'Bayar SPT',
        icon: '/images/ppob/bayar-spt.png',
        priority: 14,
        inputKind: 'postpaid_bill',
        inputLabel: 'Kode Billing Pajak / SPT',
        inputPlaceholder: 'Contoh: 012345678901234',
        helperText: 'Masukkan 15 digit kode billing dari DJP Online.',
        numericOnly: true,
        minLength: 10,
        maxLength: 20,
        supportsBillInquiry: true,
        match: (c) => c.includes('spt') || c.includes('penerimaan negara'),
    },
    {
        key: 'pendidikan',
        label: 'Pendidikan',
        icon: '/images/ppob/pendidikan.png',
        priority: 15,
        inputKind: 'postpaid_bill',
        inputLabel: 'Nomor Induk / Virtual Account Siswa',
        inputPlaceholder: 'Contoh: 2026012345',
        helperText: 'Masukkan nomor tagihan sekolah / kampus untuk cek nominal pembayaran.',
        numericOnly: false,
        minLength: 5,
        maxLength: 30,
        supportsBillInquiry: true,
        match: (c) => c.includes('pendidikan') || c.includes('edu') || c.includes('spp'),
    },
    {
        key: 'belanja-toko',
        label: 'Belanja & Toko',
        icon: '/images/ppob/belanja-toko.png',
        priority: 16,
        inputKind: 'voucher',
        inputLabel: 'Nomor HP / ID Tujuan',
        inputPlaceholder: 'Contoh: 081234567890',
        helperText: 'Masukkan nomor HP atau ID akun tujuan voucher belanja.',
        numericOnly: false,
        minLength: 4,
        maxLength: 32,
        match: (c) => c.includes('belanja') || c.includes('retail') || c.includes('toko'),
    },
];

/**
 * Mengelompokkan & mendeduplikasi daftar kategori mentah dari Digiflazz
 * menjadi daftar ikon kategori bersih yang terurut berdasarkan prioritas.
 */
export function buildPpobCategoryTiles(rawCategories: string[]): PpobCategoryMeta[] {
    const grouped = new Map<string, PpobCategoryMeta>();

    for (const raw of rawCategories) {
        const trimmed = raw.trim();
        if (!trimmed) continue;
        const lower = trimmed.toLowerCase();

        const matchedRule = CATEGORY_RULES.find((r) => r.match(lower));
        if (matchedRule) {
            const existing = grouped.get(matchedRule.key);
            if (existing) {
                if (!existing.rawCategories.includes(trimmed)) {
                    existing.rawCategories.push(trimmed);
                }
            } else {
                grouped.set(matchedRule.key, {
                    key: matchedRule.key,
                    label: matchedRule.label,
                    icon: matchedRule.icon,
                    priority: matchedRule.priority,
                    inputKind: matchedRule.inputKind,
                    inputLabel: matchedRule.inputLabel,
                    inputPlaceholder: matchedRule.inputPlaceholder,
                    helperText: matchedRule.helperText,
                    numericOnly: matchedRule.numericOnly,
                    minLength: matchedRule.minLength,
                    maxLength: matchedRule.maxLength,
                    hasZoneId: matchedRule.hasZoneId,
                    supportsBillInquiry: matchedRule.supportsBillInquiry,
                    supportsPlnInquiry: matchedRule.supportsPlnInquiry,
                    isBpjs: matchedRule.isBpjs,
                    rawCategories: [trimmed],
                });
            }
        } else {
            const fallbackKey = `other:${lower}`;
            if (!grouped.has(fallbackKey)) {
                grouped.set(fallbackKey, {
                    key: fallbackKey,
                    label: trimmed,
                    icon: '/images/ppob/semua-kategori.png',
                    priority: 99,
                    inputKind: 'generic',
                    inputLabel: 'Nomor Tujuan / ID Pelanggan',
                    inputPlaceholder: 'Masukkan nomor atau ID pelanggan',
                    helperText: 'Pastikan nomor atau ID pelanggan tujuan sudah benar.',
                    numericOnly: false,
                    minLength: 4,
                    maxLength: 40,
                    rawCategories: [trimmed],
                });
            }
        }
    }

    return Array.from(grouped.values()).sort((a, b) => {
        if (a.priority !== b.priority) return a.priority - b.priority;
        return a.label.localeCompare(b.label);
    });
}

/**
 * Deteksi apakah produk adalah pascabayar (butuh inq-pasca / cek tagihan terlebih dahulu).
 */
export function isPostpaidProduct(product: {
    type?: string;
    category?: string;
    seller_price?: number;
}): boolean {
    const typeLower = (product.type || '').toLowerCase();
    const catLower = (product.category || '').toLowerCase();
    return (
        typeLower.includes('pasca') ||
        catLower.includes('pasca') ||
        catLower.includes('pdam') ||
        catLower.includes('bpjs') ||
        catLower.includes('pbb') ||
        catLower.includes('multifinance') ||
        (product.seller_price ?? 0) <= 0
    );
}

/**
 * Sanitasi input tujuan secara aman sesuai aturan kategori.
 * Otomatis menormalkan nomor HP Indonesia berawalan +628 / 628 -> 08
 * saat kasir menyalin nomor dari WhatsApp.
 */
export function sanitizeTargetInput(
    value: string,
    numericOnly: boolean,
    maxLength: number,
    normalizeIndoPhone = false,
): string {
    let cleaned = numericOnly
        ? value.replace(/\D+/g, '')
        : value.replace(/[^a-zA-Z0-9._@-]/g, '');

    if (normalizeIndoPhone && cleaned.startsWith('628')) {
        cleaned = `0${cleaned.slice(2)}`;
    }

    return cleaned.slice(0, maxLength);
}

const ID_OPERATOR_PREFIXES: Array<{ operator: string; prefixes: string[] }> = [
    {
        operator: 'Telkomsel',
        prefixes: ['0811', '0812', '0813', '0821', '0822', '0823', '0851', '0852', '0853'],
    },
    {
        operator: 'Indosat',
        prefixes: ['0814', '0815', '0816', '0855', '0856', '0857', '0858'],
    },
    {
        operator: 'XL',
        prefixes: ['0817', '0818', '0819', '0859', '0877', '0878'],
    },
    {
        operator: 'Axis',
        prefixes: ['0831', '0832', '0833', '0838'],
    },
    {
        operator: 'Tri',
        prefixes: ['0895', '0896', '0897', '0898', '0899'],
    },
    {
        operator: 'Smartfren',
        prefixes: ['0881', '0882', '0883', '0884', '0885', '0886', '0887', '0888', '0889'],
    },
];

export function detectIndonesianOperator(raw: string): string | null {
    const digits = raw.replace(/\D+/g, '');
    if (digits.length < 4) return null;
    const prefix = digits.slice(0, 4);
    for (const item of ID_OPERATOR_PREFIXES) {
        if (item.prefixes.includes(prefix)) {
            return item.operator;
        }
    }
    return null;
}

function passesLuhnCheck(digits: string): boolean {
    let sum = 0;
    let shouldDouble = false;
    for (let i = digits.length - 1; i >= 0; i--) {
        let d = parseInt(digits[i], 10);
        if (Number.isNaN(d)) return false;
        if (shouldDouble) {
            d *= 2;
            if (d > 9) d -= 9;
        }
        sum += d;
        shouldDouble = !shouldDouble;
    }
    return sum % 10 === 0;
}

export interface PpobTargetValidation {
    valid: boolean;
    status: 'empty' | 'incomplete' | 'invalid' | 'valid';
    message: string;
    detectedOperator?: string | null;
}

/**
 * Validasi ketat format nomor tujuan per kategori PPOB untuk meminimalkan
 * kesalahan input sebelum daftar nominal muncul atau pembelian diproses.
 */
export function validatePpobTarget(
    category: PpobCategoryMeta | null,
    rawValue: string,
    options?: { bpjsType?: 'kesehatan' | 'ketenagakerjaan' },
): PpobTargetValidation {
    const value = rawValue.trim();
    if (!category || value.length === 0) {
        return {
            valid: false,
            status: 'empty',
            message: '',
        };
    }

    if (category.inputKind === 'phone') {
        if (!value.startsWith('08')) {
            return {
                valid: false,
                status: 'invalid',
                message: 'Nomor HP Indonesia harus diawali 08 (contoh: 081234567890).',
            };
        }
        const operator = detectIndonesianOperator(value);
        if (value.length >= 4 && !operator) {
            return {
                valid: false,
                status: 'invalid',
                message: `Prefix "${value.slice(0, 4)}" tidak dikenali sebagai operator Indonesia. Periksa kembali nomor HP.`,
            };
        }
        if (value.length < 10) {
            return {
                valid: false,
                status: 'incomplete',
                message: `Nomor HP minimal 10 digit (${value.length}/10)${operator ? ` · Operator: ${operator}` : ''}.`,
                detectedOperator: operator,
            };
        }
        if (value.length > 13) {
            return {
                valid: false,
                status: 'invalid',
                message: 'Nomor HP maksimal 13 digit. Periksa kelebihan angka.',
                detectedOperator: operator,
            };
        }
        return {
            valid: true,
            status: 'valid',
            message: `Nomor ${operator ?? 'HP'} valid (${value.length} digit).`,
            detectedOperator: operator,
        };
    }

    if (category.inputKind === 'pln') {
        if (value.length < 11) {
            return {
                valid: false,
                status: 'incomplete',
                message: `Nomor Meter / ID Pelanggan PLN harus 11–12 digit (${value.length}/11).`,
            };
        }
        if (value.length > 12) {
            return {
                valid: false,
                status: 'invalid',
                message: 'Nomor Meter / ID Pelanggan PLN maksimal 12 digit. Periksa kembali.',
            };
        }
        return {
            valid: true,
            status: 'valid',
            message: `Format ${value.length === 11 ? 'Nomor Meter' : 'ID Pelanggan'} PLN valid (${value.length} digit). Klik "Cek PLN" untuk verifikasi nama.`,
        };
    }

    if (category.inputKind === 'emoney') {
        const isIndoPhone = value.startsWith('08');
        if (isIndoPhone) {
            const operator = detectIndonesianOperator(value);
            if (value.length >= 4 && !operator) {
                return {
                    valid: false,
                    status: 'invalid',
                    message: `Prefix nomor HP "${value.slice(0, 4)}" tidak valid. Pastikan nomor tujuan benar.`,
                };
            }
            if (value.length < 10) {
                return {
                    valid: false,
                    status: 'incomplete',
                    message: `Nomor HP e-wallet minimal 10 digit (${value.length}/10).`,
                };
            }
            if (value.length <= 13) {
                return {
                    valid: true,
                    status: 'valid',
                    message: `Nomor HP e-wallet valid (${value.length} digit).`,
                    detectedOperator: operator,
                };
            }
            return {
                valid: false,
                status: 'invalid',
                message: 'Nomor HP e-wallet maksimal 13 digit (atau 16 digit untuk kartu e-money).',
            };
        }

        if (value.length === 16) {
            return {
                valid: true,
                status: 'valid',
                message: 'Nomor kartu e-money valid (16 digit).',
            };
        }
        if (value.length < 16) {
            return {
                valid: false,
                status: 'incomplete',
                message: `Masukkan nomor HP awalan 08 (10–13 digit) atau 16 digit kartu e-money (${value.length}/16).`,
            };
        }
        return {
            valid: false,
            status: 'invalid',
            message: 'Nomor kartu e-money harus tepat 16 digit.',
        };
    }

    if (category.inputKind === 'bpjs') {
        const isTk = options?.bpjsType === 'ketenagakerjaan';
        if (isTk) {
            if (value.length < 11) {
                return {
                    valid: false,
                    status: 'incomplete',
                    message: `NIK / No. KPJ minimal 11–16 digit (${value.length}/16).`,
                };
            }
            if (value.length > 16) {
                return {
                    valid: false,
                    status: 'invalid',
                    message: 'NIK / No. KPJ maksimal 16 digit.',
                };
            }
            return {
                valid: true,
                status: 'valid',
                message: `Format ${value.length === 16 ? 'NIK' : 'No. KPJ'} valid (${value.length} digit). Klik "Cek Tagihan".`,
            };
        }

        if (value.length < 11) {
            return {
                valid: false,
                status: 'incomplete',
                message: `Nomor kartu BPJS Kesehatan harus 11–16 digit (${value.length}/13).`,
            };
        }
        if (value.length > 16) {
            return {
                valid: false,
                status: 'invalid',
                message: 'Nomor kartu BPJS Kesehatan maksimal 16 digit.',
            };
        }
        return {
            valid: true,
            status: 'valid',
            message: `Format nomor BPJS Kesehatan valid (${value.length} digit). Klik "Cek Tagihan".`,
        };
    }

    if (category.key === 'kartu-kredit') {
        if (value.length < 16) {
            return {
                valid: false,
                status: 'incomplete',
                message: `Nomor kartu kredit harus 16 digit (${value.length}/16).`,
            };
        }
        if (value.length > 16 || !passesLuhnCheck(value)) {
            return {
                valid: false,
                status: 'invalid',
                message: 'Nomor kartu kredit tidak valid (gagal cek checksum). Periksa salah ketik.',
            };
        }
        return {
            valid: true,
            status: 'valid',
            message: 'Format 16 digit kartu kredit valid.',
        };
    }

    if (category.key === 'pajak-pbb') {
        if (value.length < 10) {
            return {
                valid: false,
                status: 'incomplete',
                message: `NOP PBB minimal 10–18 digit (${value.length}/18).`,
            };
        }
        return {
            valid: true,
            status: 'valid',
            message: `Format NOP PBB valid (${value.length} digit). Klik "Cek Tagihan".`,
        };
    }

    if (category.inputKind === 'game') {
        if (value.length < 4) {
            return {
                valid: false,
                status: 'incomplete',
                message: `User ID game minimal 4 karakter (${value.length}/4).`,
            };
        }
        return {
            valid: true,
            status: 'valid',
            message: `User ID game valid (${value.length} karakter). Pastikan sama persis dengan di aplikasi game.`,
        };
    }

    if (value.length < category.minLength) {
        return {
            valid: false,
            status: 'incomplete',
            message: `Minimal ${category.minLength} ${category.numericOnly ? 'digit' : 'karakter'} (${value.length}/${category.minLength}).`,
        };
    }

    if (value.length > category.maxLength) {
        return {
            valid: false,
            status: 'invalid',
            message: `Maksimal ${category.maxLength} ${category.numericOnly ? 'digit' : 'karakter'}.`,
        };
    }

    return {
        valid: true,
        status: 'valid',
        message: `Format nomor valid (${value.length} ${category.numericOnly ? 'digit' : 'karakter'}).`,
    };
}

/**
 * Memformat nomor tujuan menjadi kelompok 4 digit (mis. 0812-3456-7890)
 * agar kasir mudah mendeteksi salah ketik 1 angka sebelum konfirmasi bayar.
 */
export function formatTargetPreview(value: string, numericOnly: boolean): string {
    const trimmed = value.trim();
    if (!trimmed) return '-';
    if (!numericOnly || !/^\d+$/.test(trimmed)) return trimmed;
    return trimmed.replace(/(\d{4})(?=\d)/g, '$1-');
}

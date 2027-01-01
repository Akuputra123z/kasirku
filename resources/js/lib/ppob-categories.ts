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
 */
export function sanitizeTargetInput(value: string, numericOnly: boolean, maxLength: number): string {
    const cleaned = numericOnly
        ? value.replace(/\D+/g, '')
        : value.replace(/[^a-zA-Z0-9._@-]/g, '');
    return cleaned.slice(0, maxLength);
}

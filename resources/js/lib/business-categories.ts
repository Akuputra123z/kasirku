export type BusinessCategoryKey =
    | 'fnb'
    | 'retail'
    | 'ppob_counter'
    | 'fashion'
    | 'service'
    | 'pharmacy_hardware';

export interface BusinessCategoryOption {
    key: BusinessCategoryKey;
    label: string;
    shortLabel: string;
    description: string;
    productNoun: string;
    productNamePlaceholder: string;
    stockLabel: string;
    isServiceBased: boolean;
    defaultUnits: string[];
}

export const DEFAULT_BUSINESS_CATEGORY: BusinessCategoryKey = 'retail';

export const BUSINESS_CATEGORIES: BusinessCategoryOption[] = [
    {
        key: 'fnb',
        label: 'Kuliner / F&B',
        shortLabel: 'Kuliner & F&B',
        description: 'Coffee shop, rumah makan, bakery, minuman & restoran',
        productNoun: 'Menu',
        productNamePlaceholder: 'Contoh: Es Kopi Susu Gula Aren / Ayam Geprek',
        stockLabel: 'Porsi / Stok Awal',
        isServiceBased: false,
        defaultUnits: ['porsi', 'cup', 'gelas', 'pcs', 'paket'],
    },
    {
        key: 'retail',
        label: 'Ritel & Toko Kelontong',
        shortLabel: 'Ritel & Kelontong',
        description: 'Minimarket, warung sembako, frozen food & ATK',
        productNoun: 'Produk',
        productNamePlaceholder: 'Contoh: Beras 5kg / Minyak Goreng 1L',
        stockLabel: 'Stok Awal',
        isServiceBased: false,
        defaultUnits: ['pcs', 'pack', 'dus', 'kg', 'liter', 'botol'],
    },
    {
        key: 'ppob_counter',
        label: 'Konter HP, Aksesoris & Agen PPOB',
        shortLabel: 'Konter HP & PPOB',
        description: 'Pulsa, kuota, token PLN, aksesoris & servis HP',
        productNoun: 'Barang / Voucher',
        productNamePlaceholder: 'Contoh: Kabel Type-C Fast Charge / Voucher 5GB',
        stockLabel: 'Stok Awal',
        isServiceBased: false,
        defaultUnits: ['pcs', 'unit', 'paket', 'kartu'],
    },
    {
        key: 'fashion',
        label: 'Fashion, Kosmetik & Skincare',
        shortLabel: 'Fashion & Kosmetik',
        description: 'Baju, hijab, sepatu, skincare & parfum',
        productNoun: 'Produk',
        productNamePlaceholder: 'Contoh: Gamis Katun L / Sunscreen SPF 50',
        stockLabel: 'Stok Awal',
        isServiceBased: false,
        defaultUnits: ['pcs', 'pasang', 'botol', 'box', 'set'],
    },
    {
        key: 'service',
        label: 'Jasa & Layanan Harian',
        shortLabel: 'Jasa & Layanan',
        description: 'Laundry, barbershop, salon, bengkel & cuci motor',
        productNoun: 'Layanan',
        productNamePlaceholder:
            'Contoh: Cuci Setrika Express (kg) / Potong Rambut',
        stockLabel: 'Kuota Layanan',
        isServiceBased: true,
        defaultUnits: ['layanan', 'kg', 'sesi', 'jam', 'paket'],
    },
    {
        key: 'pharmacy_hardware',
        label: 'Apotek, Toko Obat & Bangunan / Pertanian',
        shortLabel: 'Apotek & Bangunan',
        description: 'Apotek rakyat, herbal, bahan bangunan & pertanian',
        productNoun: 'Produk / Obat',
        productNamePlaceholder: 'Contoh: Vitamin C 500mg Strip / Semen 50kg',
        stockLabel: 'Stok Awal',
        isServiceBased: false,
        defaultUnits: ['strip', 'botol', 'pcs', 'box', 'sak', 'kg', 'meter'],
    },
];

export function getBusinessCategory(key?: string | null): BusinessCategoryOption {
    return (
        BUSINESS_CATEGORIES.find((item) => item.key === key) ??
        BUSINESS_CATEGORIES[1]
    );
}

'use client';

import { Head } from '@inertiajs/react';
import {
    AlertCircle,
    ArrowDownLeft,
    ArrowLeft,
    ArrowUpRight,
    CheckCircle2,
    ChevronDown,
    Clock,
    Copy,
    FileSearch,
    Loader2,
    Plus,
    Printer,
    QrCode,
    Receipt,
    RefreshCw,
    RotateCcw,
    Search,
    Settings2,
    Smartphone,
    Sparkles,
    Wallet,
    X,
    XCircle,
    Zap,
} from 'lucide-react';
import { useCallback, useEffect, useMemo, useState } from 'react';
import { toast } from 'sonner';

import {
    buildPpobCategoryTiles,
    formatTargetPreview,
    isPostpaidProduct,
    sanitizeTargetInput,
    validatePpobTarget,
    type PpobCategoryMeta,
} from '@/lib/ppob-categories';

import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent } from '@/components/ui/card';
import {
    Dialog,
    DialogContent,
    DialogDescription,
    DialogFooter,
    DialogHeader,
    DialogTitle,
} from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Separator } from '@/components/ui/separator';
import {
    Table,
    TableBody,
    TableCell,
    TableHead,
    TableHeader,
    TableRow,
} from '@/components/ui/table';
import { cn } from '@/lib/utils';

// ---- Types ----

interface WalletState {
    wallet_balance: number;
    markup_amount: number;
    round_step?: number;
    platform_margin: number;
    can_manage: boolean;
}

interface PpobProductItem {
    id: number;
    buyer_sku_code: string;
    product_name: string;
    category: string;
    brand: string;
    type: string;
    seller_price: number;
    selling_price: number;
    markup: number;
    description: string | null;
}

interface PpobOrderItem {
    id: number;
    order_number: string;
    ref_id: string | null;
    product_name: string;
    category: string;
    brand: string;
    buyer_sku_code: string;
    customer_no: string;
    customer_name: string | null;
    seller_price: number;
    selling_price: number;
    markup: number;
    payment_method: string;
    digiflazz_status: string;
    digiflazz_sn: string | null;
    digiflazz_message: string | null;
    created_at: string | null;
}

interface WalletLedgerItem {
    id: number;
    type: 'topup' | 'debit' | 'refund' | 'adjustment';
    amount: number;
    balance_before: number;
    balance_after: number;
    reference_code: string;
    status: 'pending' | 'completed' | 'failed';
    payment_method: string | null;
    midtrans_order_id: string | null;
    payment_payload: {
        qr_url?: string | null;
        va_number?: string | null;
        bank?: string | null;
        bill_key?: string | null;
        biller_code?: string | null;
        redirect_url?: string | null;
        expiry_time?: string | null;
    } | null;
    notes: string | null;
    created_at: string | null;
}

interface BillInquiryResult {
    ref_id: string;
    buyer_sku_code: string;
    product_name: string;
    customer_no: string;
    customer_name: string;
    bill_amount: number;
    admin_fee: number;
    store_cost: number;
    selling_price: number;
    markup: number;
    period: string | null;
    message?: string;
}

interface Props {
    initialWallet: WalletState;
}

// ---- Helpers ----

const formatRp = (val: number) =>
    new Intl.NumberFormat('id-ID', {
        style: 'currency',
        currency: 'IDR',
        minimumFractionDigits: 0,
        maximumFractionDigits: 0,
    }).format(val || 0);

const formatDateTime = (iso: string | null) => {
    if (!iso) return '-';
    try {
        return new Date(iso).toLocaleString('id-ID', {
            day: '2-digit',
            month: 'short',
            year: 'numeric',
            hour: '2-digit',
            minute: '2-digit',
        });
    } catch {
        return iso;
    }
};

function getCsrfToken(): string {
    const meta = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]');
    if (meta?.content) return meta.content;

    const match = document.cookie.match(/XSRF-TOKEN=([^;]+)/);
    return match ? decodeURIComponent(match[1]) : '';
}

async function apiJson<T>(url: string, options: RequestInit = {}): Promise<T> {
    const headers: Record<string, string> = {
        Accept: 'application/json',
        'X-Requested-With': 'XMLHttpRequest',
        ...((options.headers as Record<string, string>) || {}),
    };

    if (options.method && options.method !== 'GET') {
        headers['Content-Type'] = 'application/json';
        const token = getCsrfToken();
        if (token) {
            headers['X-CSRF-TOKEN'] = token;
            headers['X-XSRF-TOKEN'] = token;
        }
    }

    const res = await fetch(url, {
        credentials: 'same-origin',
        ...options,
        headers,
    });

    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
        const msg =
            (data && typeof data.message === 'string' && data.message) ||
            `Terjadi kesalahan (HTTP ${res.status})`;
        throw new Error(msg);
    }

    return data as T;
}

function detectOperatorBrand(phone: string): string | null {
    const clean = phone.replace(/[^0-9]/g, '');
    if (clean.length < 4) return null;
    const p = clean.startsWith('62') ? '0' + clean.slice(2, 5) : clean.slice(0, 4);

    if (['0811', '0812', '0813', '0821', '0822', '0823', '0852', '0853'].includes(p)) {
        return 'TELKOMSEL';
    }
    if (['0851'].includes(p)) return 'by.U';
    if (['0814', '0815', '0816', '0855', '0856', '0857', '0858'].includes(p)) {
        return 'INDOSAT';
    }
    if (['0817', '0818', '0819', '0859', '0877', '0878'].includes(p)) return 'XL';
    if (['0831', '0832', '0833', '0838'].includes(p)) return 'AXIS';
    if (['0895', '0896', '0897', '0898', '0899'].includes(p)) return 'TRI';
    if (['0881', '0882', '0883', '0884', '0885', '0886', '0887', '0888', '0889'].includes(p)) {
        return 'SMARTFREN';
    }
    return null;
}

function generateIdempotencyKey(): string {
    if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
        return crypto.randomUUID();
    }
    return `ppob-${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
}

const TOPUP_PRESETS = [50000, 100000, 250000, 500000, 1000000];
const TOPUP_CHANNELS = [
    { id: 'qris', label: 'QRIS', desc: 'Scan semua e-wallet & m-banking' },
    { id: 'bca_va', label: 'BCA VA', desc: 'Virtual Account BCA' },
    { id: 'bni_va', label: 'BNI VA', desc: 'Virtual Account BNI' },
    { id: 'bri_va', label: 'BRI VA', desc: 'Virtual Account BRI' },
    { id: 'mandiri_va', label: 'Mandiri Bill', desc: 'Mandiri Bill Payment' },
] as const;

export default function TenantPpobPage({ initialWallet }: Props) {
    const [activeTab, setActiveTab] = useState<'buy' | 'history' | 'ledger'>('buy');

    // Wallet & Settings
    const [wallet, setWallet] = useState<WalletState>(initialWallet);
    const [refreshingWallet, setRefreshingWallet] = useState(false);

    // Catalog
    const [products, setProducts] = useState<PpobProductItem[]>([]);
    const [categories, setCategories] = useState<string[]>([]);
    const [brands, setBrands] = useState<string[]>([]);
    const [activeCategoryKey, setActiveCategoryKey] = useState<string | null>(null);
    const [selectedBrand, setSelectedBrand] = useState<string>('');
    const [searchQuery, setSearchQuery] = useState<string>('');
    const [visibleLimit, setVisibleLimit] = useState<number>(60);
    const [loadingProducts, setLoadingProducts] = useState<boolean>(true);
    const [syncingCatalog, setSyncingCatalog] = useState<boolean>(false);

    // Dynamic Form State per Category
    const [customerNo, setCustomerNo] = useState<string>('');
    const [zoneId, setZoneId] = useState<string>('');
    const [bpjsType, setBpjsType] = useState<'kesehatan' | 'ketenagakerjaan'>('kesehatan');
    const [selectedPostpaidSku, setSelectedPostpaidSku] = useState<string>('');
    const [postpaidSearch, setPostpaidSearch] = useState<string>('');
    const [postpaidPickerOpen, setPostpaidPickerOpen] = useState<boolean>(false);
    const [postpaidRenderLimit, setPostpaidRenderLimit] = useState<number>(50);
    const [brandSearch, setBrandSearch] = useState<string>('');
    const [brandPickerOpen, setBrandPickerOpen] = useState<boolean>(false);
    const [brandRenderLimit, setBrandRenderLimit] = useState<number>(50);
    const [plnInfo, setPlnInfo] = useState<{
        name: string;
        segment_power?: string | null;
        customer_no: string;
    } | null>(null);
    const [checkingPln, setCheckingPln] = useState<boolean>(false);
    const [billInquiry, setBillInquiry] = useState<BillInquiryResult | null>(null);
    const [checkingBill, setCheckingBill] = useState<boolean>(false);

    // Purchase Confirmation Modal
    const [selectedProduct, setSelectedProduct] = useState<PpobProductItem | null>(null);
    const [paymentMethod, setPaymentMethod] = useState<'Tunai' | 'QRIS' | 'Transfer'>('Tunai');
    const [idempotencyKey, setIdempotencyKey] = useState<string>('');
    const [targetConfirmed, setTargetConfirmed] = useState<boolean>(false);
    const [purchasing, setPurchasing] = useState<boolean>(false);
    const [receiptOrder, setReceiptOrder] = useState<PpobOrderItem | null>(null);

    // History & Ledgers
    const [orders, setOrders] = useState<PpobOrderItem[]>([]);
    const [historySearch, setHistorySearch] = useState<string>('');
    const [loadingOrders, setLoadingOrders] = useState<boolean>(false);
    const [refreshingOrderId, setRefreshingOrderId] = useState<number | null>(null);

    const [ledgers, setLedgers] = useState<WalletLedgerItem[]>([]);
    const [loadingLedgers, setLoadingLedgers] = useState<boolean>(false);
    const [syncingLedgerId, setSyncingLedgerId] = useState<number | null>(null);

    // Top-Up Modal
    const [topUpOpen, setTopUpOpen] = useState<boolean>(false);
    const [topUpAmount, setTopUpAmount] = useState<number>(100000);
    const [topUpChannel, setTopUpChannel] = useState<string>('qris');
    const [creatingTopUp, setCreatingTopUp] = useState<boolean>(false);
    const [activeTopUp, setActiveTopUp] = useState<WalletLedgerItem | null>(null);

    // Margin Settings Modal
    const [marginOpen, setMarginOpen] = useState<boolean>(false);
    const [marginDraft, setMarginDraft] = useState<string>(String(initialWallet.markup_amount));
    const [roundStepDraft, setRoundStepDraft] = useState<number>(initialWallet.round_step ?? 500);
    const [savingMargin, setSavingMargin] = useState<boolean>(false);

    // ---- Fetchers ----

    const loadSettings = useCallback(async () => {
        setRefreshingWallet(true);
        try {
            const data = await apiJson<WalletState>('/store-ppob/settings');
            setWallet(data);
        } catch {
            // keep current state
        } finally {
            setRefreshingWallet(false);
        }
    }, []);

    const loadProducts = useCallback(async () => {
        setLoadingProducts(true);
        try {
            const data = await apiJson<{
                products: PpobProductItem[];
                categories: string[];
                brands: string[];
                markup_amount: number;
            }>('/store-ppob/products');

            setProducts(data.products || []);
            setCategories(data.categories || []);
            setBrands(data.brands || []);
            setWallet((prev) => ({
                ...prev,
                markup_amount: data.markup_amount ?? prev.markup_amount,
            }));
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal memuat katalog produk PPOB.');
        } finally {
            setLoadingProducts(false);
        }
    }, []);

    const loadOrders = useCallback(async () => {
        setLoadingOrders(true);
        try {
            const data = await apiJson<{ transactions: PpobOrderItem[] }>('/store-ppob/transactions');
            setOrders(data.transactions || []);
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal memuat riwayat transaksi.');
        } finally {
            setLoadingOrders(false);
        }
    }, []);

    const loadLedgers = useCallback(async () => {
        setLoadingLedgers(true);
        try {
            const data = await apiJson<{
                ledgers: WalletLedgerItem[];
                wallet_balance: number;
            }>('/store-ppob/wallet/ledgers');
            setLedgers(data.ledgers || []);
            setWallet((prev) => ({
                ...prev,
                wallet_balance: data.wallet_balance ?? prev.wallet_balance,
            }));
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal memuat mutasi saldo.');
        } finally {
            setLoadingLedgers(false);
        }
    }, []);

    useEffect(() => {
        loadProducts();
    }, [loadProducts]);

    useEffect(() => {
        if (activeTab === 'history') loadOrders();
        if (activeTab === 'ledger') loadLedgers();
    }, [activeTab, loadOrders, loadLedgers]);

    // Deduplicated & prioritized category icon tiles
    const categoryTiles = useMemo(
        () => buildPpobCategoryTiles(categories),
        [categories],
    );

    const activeCategory: PpobCategoryMeta | null = useMemo(
        () => categoryTiles.find((c) => c.key === activeCategoryKey) ?? null,
        [categoryTiles, activeCategoryKey],
    );

    const isPlnCategory = Boolean(activeCategory?.supportsPlnInquiry);

    const handleSelectCategory = (cat: PpobCategoryMeta | null) => {
        setActiveCategoryKey(cat ? cat.key : null);
        setSelectedBrand('');
        setSearchQuery('');
        setVisibleLimit(60);
        setCustomerNo('');
        setZoneId('');
        setPlnInfo(null);
        setBillInquiry(null);
        setSelectedPostpaidSku('');
        setPostpaidSearch('');
        setPostpaidPickerOpen(false);
        setPostpaidRenderLimit(50);
        setBrandSearch('');
        setBrandPickerOpen(false);
        setBrandRenderLimit(50);
        if (cat?.isBpjs) {
            setBpjsType('kesehatan');
        }
    };

    const handleCustomerNoChange = (val: string) => {
        const numericOnly = activeCategory ? activeCategory.numericOnly : true;
        const maxLen = activeCategory ? activeCategory.maxLength : 24;
        const normalizeIndoPhone =
            activeCategory?.inputKind === 'phone' || activeCategory?.inputKind === 'emoney';
        const cleaned = sanitizeTargetInput(val, numericOnly, maxLen, normalizeIndoPhone);
        setCustomerNo(cleaned);

        if (plnInfo && plnInfo.customer_no !== cleaned) {
            setPlnInfo(null);
        }
        if (billInquiry && billInquiry.customer_no !== cleaned) {
            setBillInquiry(null);
        }

        if (
            activeCategory &&
            (activeCategory.inputKind === 'phone' || activeCategory.inputKind === 'emoney') &&
            cleaned.length >= 4
        ) {
            const detected = detectOperatorBrand(cleaned);
            if (detected) {
                const match = brands.find(
                    (b) => b.toLowerCase() === detected.toLowerCase(),
                );
                if (match) setSelectedBrand(match);
            }
        }
    };

    // BPJS availability (Kesehatan vs Ketenagakerjaan) from active catalog
    const bpjsAvailability = useMemo(() => {
        if (!activeCategory?.isBpjs) {
            return { kesehatan: false, ketenagakerjaan: false };
        }
        const allowed = new Set(activeCategory.rawCategories.map((c) => c.toLowerCase()));
        let kesehatan = false;
        let ketenagakerjaan = false;
        for (const p of products) {
            if (!allowed.has(p.category.toLowerCase())) continue;
            const combined = `${p.product_name} ${p.brand} ${p.category}`.toLowerCase();
            if (combined.includes('ketenagakerjaan') || combined.includes('bpjs tk')) {
                ketenagakerjaan = true;
            } else {
                kesehatan = true;
            }
        }
        return { kesehatan, ketenagakerjaan };
    }, [products, activeCategory]);

    const categoryProducts = useMemo(() => {
        if (!activeCategory) return products;
        const allowed = new Set(activeCategory.rawCategories.map((c) => c.toLowerCase()));
        return products.filter((p) => {
            if (!allowed.has(p.category.toLowerCase())) return false;
            if (activeCategory.isBpjs) {
                const combined = `${p.product_name} ${p.brand} ${p.category}`.toLowerCase();
                const isTk =
                    combined.includes('ketenagakerjaan') || combined.includes('bpjs tk');
                return bpjsType === 'ketenagakerjaan' ? isTk : !isTk;
            }
            return true;
        });
    }, [products, activeCategory, bpjsType]);

    const availableBrands = useMemo(() => {
        const set = new Set(categoryProducts.map((p) => p.brand));
        return Array.from(set).sort();
    }, [categoryProducts]);

    const filteredProducts = useMemo(() => {
        const q = searchQuery.trim().toLowerCase();
        return categoryProducts.filter((p) => {
            if (selectedBrand && p.brand.toLowerCase() !== selectedBrand.toLowerCase()) {
                return false;
            }
            if (
                q &&
                !p.product_name.toLowerCase().includes(q) &&
                !p.brand.toLowerCase().includes(q) &&
                !p.buyer_sku_code.toLowerCase().includes(q)
            ) {
                return false;
            }
            return true;
        });
    }, [categoryProducts, selectedBrand, searchQuery]);

    // Deduplicate postpaid products by normalized name, keeping cheapest store cost
    const postpaidProducts = useMemo(() => {
        const map = new Map<string, PpobProductItem>();
        for (const p of filteredProducts) {
            if (!isPostpaidProduct(p)) continue;
            const key = p.product_name.trim().toLowerCase();
            const existing = map.get(key);
            if (!existing || p.seller_price < existing.seller_price) {
                map.set(key, p);
            }
        }
        return Array.from(map.values()).sort((a, b) =>
            a.product_name.localeCompare(b.product_name, 'id'),
        );
    }, [filteredProducts]);

    const isPostpaidOnlyCategory = Boolean(
        activeCategory?.isBpjs ||
            (activeCategory?.supportsBillInquiry &&
                filteredProducts.length > 0 &&
                filteredProducts.every((p) => isPostpaidProduct(p))),
    );

    const isBpjsUnavailable = Boolean(
        activeCategory?.isBpjs && postpaidProducts.length === 0,
    );

    const selectedPostpaidProduct = useMemo(
        () => postpaidProducts.find((p) => p.buyer_sku_code === selectedPostpaidSku) ?? null,
        [postpaidProducts, selectedPostpaidSku],
    );

    const filteredPostpaidOptions = useMemo(() => {
        const q = postpaidSearch.trim().toLowerCase();
        if (!q) return postpaidProducts;
        return postpaidProducts.filter(
            (p) =>
                p.product_name.toLowerCase().includes(q) ||
                p.brand.toLowerCase().includes(q) ||
                p.buyer_sku_code.toLowerCase().includes(q),
        );
    }, [postpaidProducts, postpaidSearch]);

    const visiblePostpaidOptions = useMemo(
        () => filteredPostpaidOptions.slice(0, postpaidRenderLimit),
        [filteredPostpaidOptions, postpaidRenderLimit],
    );

    const filteredBrandOptions = useMemo(() => {
        const q = brandSearch.trim().toLowerCase();
        if (!q) return availableBrands;
        return availableBrands.filter((b) => b.toLowerCase().includes(q));
    }, [availableBrands, brandSearch]);

    const visibleBrandOptions = useMemo(
        () => filteredBrandOptions.slice(0, brandRenderLimit),
        [filteredBrandOptions, brandRenderLimit],
    );

    // Validasi ketat per kategori: daftar nominal & tombol proses hanya aktif jika nomor valid
    const targetValidation = useMemo(
        () => validatePpobTarget(activeCategory, customerNo, { bpjsType }),
        [activeCategory, customerNo, bpjsType],
    );

    const isTargetReady = targetValidation.valid;

    const brandPickerMeta = useMemo(() => {
        if (!activeCategory) {
            return { label: 'Provider', unit: 'provider', placeholder: 'Cari provider...' };
        }
        if (activeCategory.key === 'game') {
            return {
                label: 'Pilih Game',
                unit: 'game',
                placeholder: 'Cari nama game (mis. Mobile Legends, Free Fire)...',
            };
        }
        if (activeCategory.key === 'uang-elektronik') {
            return {
                label: 'Pilih Dompet Digital / E-Money',
                unit: 'dompet',
                placeholder: 'Cari e-wallet (mis. DANA, OVO, GoPay, ShopeePay)...',
            };
        }
        if (activeCategory.key === 'voucher') {
            return {
                label: 'Pilih Jenis Voucher',
                unit: 'voucher',
                placeholder: 'Cari voucher (mis. Google Play, Steam, Indomaret)...',
            };
        }
        if (activeCategory.key === 'pulsa' || activeCategory.key === 'paket-data') {
            return {
                label: 'Operator Seluler (Otomatis dari Nomor HP)',
                unit: 'operator',
                placeholder: 'Cari operator (mis. Telkomsel, XL, Indosat)...',
            };
        }
        return {
            label: `Pilih Provider ${activeCategory.label}`,
            unit: 'provider',
            placeholder: `Cari provider ${activeCategory.label.toLowerCase()}...`,
        };
    }, [activeCategory]);

    const dynamicInputConfig = useMemo(() => {
        if (!activeCategory) {
            return {
                label: 'Nomor Tujuan',
                placeholder: 'Masukkan nomor tujuan',
                helper: '',
            };
        }
        if (activeCategory.isBpjs) {
            if (bpjsType === 'ketenagakerjaan') {
                return {
                    label: 'NIK / No. KPJ BPJS Ketenagakerjaan',
                    placeholder: 'Contoh: 3317xxxxxxxxxxxx (16 digit NIK)',
                    helper: 'Masukkan 16 digit NIK atau nomor kepesertaan BPJS Ketenagakerjaan, lalu klik "Cek Tagihan".',
                };
            }
            return {
                label: 'Nomor Kartu / Virtual Account BPJS Kesehatan',
                placeholder: 'Contoh: 0001234567890 (13 digit)',
                helper: 'Masukkan 11–16 digit nomor kartu peserta BPJS Kesehatan, lalu klik "Cek Tagihan".',
            };
        }
        return {
            label: activeCategory.inputLabel,
            placeholder: activeCategory.inputPlaceholder,
            helper: activeCategory.helperText,
        };
    }, [activeCategory, bpjsType]);

    useEffect(() => {
        if (activeCategory?.isBpjs) {
            // BPJS selalu otomatis pilih SKU terbaik (modal termurah) tanpa dropdown
            setSelectedPostpaidSku(postpaidProducts[0]?.buyer_sku_code ?? '');
            return;
        }
        if (postpaidProducts.length === 1) {
            setSelectedPostpaidSku(postpaidProducts[0].buyer_sku_code);
        } else if (
            selectedPostpaidSku &&
            !postpaidProducts.some((p) => p.buyer_sku_code === selectedPostpaidSku)
        ) {
            setSelectedPostpaidSku('');
        }
    }, [activeCategory, postpaidProducts, selectedPostpaidSku]);

    const resolvedTargetNo = useMemo(() => {
        const base = customerNo.trim();
        if (activeCategory?.hasZoneId && zoneId.trim() !== '') {
            return `${base}${zoneId.trim()}`;
        }
        return base;
    }, [customerNo, zoneId, activeCategory]);

    const handleCheckBill = async (skuOverride?: string) => {
        const sku = skuOverride || selectedPostpaidSku;
        if (!sku) {
            toast.error('Pilih layanan / wilayah tagihan terlebih dahulu.');
            return;
        }
        if (!targetValidation.valid) {
            toast.error(
                targetValidation.message ||
                    `Pastikan ${dynamicInputConfig.label} sudah benar sebelum cek tagihan.`,
            );
            return;
        }
        setCheckingBill(true);
        setBillInquiry(null);
        try {
            const res = await apiJson<BillInquiryResult>('/store-ppob/inquiry-bill', {
                method: 'POST',
                body: JSON.stringify({
                    buyer_sku_code: sku,
                    customer_no: resolvedTargetNo,
                }),
            });
            setBillInquiry(res);
            toast.success(`Tagihan ditemukan atas nama ${res.customer_name}`);
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Tagihan tidak ditemukan atau belum tersedia.');
        } finally {
            setCheckingBill(false);
        }
    };

    // ---- Actions ----

    const handleCheckPln = async () => {
        if (!targetValidation.valid) {
            toast.error(
                targetValidation.message ||
                    'Nomor Meter / ID Pelanggan PLN harus 11–12 digit angka.',
            );
            return;
        }
        const clean = customerNo.replace(/[^0-9]/g, '');
        setCheckingPln(true);
        try {
            const res = await apiJson<{
                customer_no: string;
                customer_name: string | null;
                segment_power?: string | null;
                message?: string;
            }>('/store-ppob/inquiry-pln', {
                method: 'POST',
                body: JSON.stringify({ customer_no: clean }),
            });

            if (res.customer_name) {
                setPlnInfo({
                    name: res.customer_name,
                    segment_power: res.segment_power,
                    customer_no: clean,
                });
                setTargetConfirmed(true);
                toast.success(`Pelanggan ditemukan: ${res.customer_name}`);
            } else {
                toast.info(res.message || 'Nama pelanggan tidak tersedia, pastikan nomor sudah benar.');
            }
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal mengecek nomor PLN.');
        } finally {
            setCheckingPln(false);
        }
    };

    const openPurchaseModal = (product: PpobProductItem) => {
        if (!targetValidation.valid) {
            toast.error(
                targetValidation.message ||
                    `Pastikan ${dynamicInputConfig.label} sudah diisi dengan format yang benar.`,
            );
            return;
        }
        const isPostpaid = isPostpaidProduct(product);
        if (isPostpaid) {
            setSelectedPostpaidSku(product.buyer_sku_code);
            if (
                !billInquiry ||
                billInquiry.buyer_sku_code !== product.buyer_sku_code ||
                billInquiry.customer_no !== resolvedTargetNo
            ) {
                handleCheckBill(product.buyer_sku_code);
                return;
            }
        }
        setSelectedProduct(product);
        setPaymentMethod('Tunai');
        setIdempotencyKey(generateIdempotencyKey());
        // Otomatis terkonfirmasi hanya jika Digiflazz sudah memverifikasi nama pelanggan (Cek PLN / Cek Tagihan)
        setTargetConfirmed(Boolean(isPostpaid || plnInfo?.name));
    };

    const handleConfirmPurchase = async () => {
        if (!selectedProduct) return;
        if (!targetValidation.valid) {
            toast.error(targetValidation.message || 'Nomor tujuan belum valid.');
            return;
        }
        if (!targetConfirmed) {
            toast.error('Centang konfirmasi nomor tujuan terlebih dahulu.');
            return;
        }
        const isPostpaid = isPostpaidProduct(selectedProduct);
        setPurchasing(true);
        try {
            const res = await apiJson<{
                message: string;
                wallet_balance: number;
                transaction: PpobOrderItem;
            }>('/store-ppob/purchase', {
                method: 'POST',
                body: JSON.stringify({
                    buyer_sku_code: selectedProduct.buyer_sku_code,
                    customer_no: resolvedTargetNo,
                    customer_name: billInquiry?.customer_name ?? plnInfo?.name ?? null,
                    payment_method: paymentMethod,
                    idempotency_key: idempotencyKey,
                    ...(isPostpaid && billInquiry ? { inquiry_ref_id: billInquiry.ref_id } : {}),
                }),
            });

            setWallet((prev) => ({
                ...prev,
                wallet_balance: res.wallet_balance ?? prev.wallet_balance,
            }));
            setSelectedProduct(null);
            setBillInquiry(null);
            setReceiptOrder(res.transaction);
            toast.success(res.message || 'Transaksi berhasil diproses.');
            loadOrders();
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Transaksi PPOB gagal.');
        } finally {
            setPurchasing(false);
        }
    };

    const handleRefreshOrder = async (orderId: number) => {
        setRefreshingOrderId(orderId);
        try {
            const res = await apiJson<{
                message: string;
                wallet_balance: number;
                transaction: PpobOrderItem;
            }>(`/store-ppob/transactions/${orderId}/refresh`, {
                method: 'POST',
            });

            setOrders((prev) =>
                prev.map((o) => (o.id === orderId ? res.transaction : o)),
            );
            setWallet((prev) => ({
                ...prev,
                wallet_balance: res.wallet_balance ?? prev.wallet_balance,
            }));
            toast.success(res.message || 'Status transaksi diperbarui.');
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal memperbarui status.');
        } finally {
            setRefreshingOrderId(null);
        }
    };

    const handleCreateTopUp = async () => {
        if (topUpAmount < 10000 || topUpAmount > 10000000) {
            toast.error('Nominal top-up antara Rp 10.000 sampai Rp 10.000.000.');
            return;
        }
        setCreatingTopUp(true);
        try {
            const isQris = topUpChannel === 'qris';
            const bankMap: Record<string, string> = {
                bca_va: 'bca',
                bni_va: 'bni',
                bri_va: 'bri',
                mandiri_va: 'mandiri',
            };
            const res = await apiJson<{
                message: string;
                topup: WalletLedgerItem;
            }>('/store-ppob/wallet/topup', {
                method: 'POST',
                body: JSON.stringify({
                    amount: topUpAmount,
                    payment_method: isQris ? 'qris' : 'bank_transfer',
                    bank: isQris ? null : (bankMap[topUpChannel] ?? 'bca'),
                }),
            });
            setActiveTopUp(res.topup);
            toast.success(res.message || 'Tagihan top-up dibuat.');
            loadLedgers();
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal membuat tagihan top-up.');
        } finally {
            setCreatingTopUp(false);
        }
    };

    const handleSyncTopUp = async (ledgerId: number) => {
        setSyncingLedgerId(ledgerId);
        try {
            const res = await apiJson<{
                message: string;
                wallet_balance: number;
                topup: WalletLedgerItem;
            }>(`/store-ppob/wallet/topup/${ledgerId}/sync`, {
                method: 'POST',
            });
            setWallet((prev) => ({
                ...prev,
                wallet_balance: res.wallet_balance ?? prev.wallet_balance,
            }));
            setLedgers((prev) =>
                prev.map((l) => (l.id === ledgerId ? res.topup : l)),
            );
            if (activeTopUp?.id === ledgerId) {
                setActiveTopUp(res.topup);
            }
            if (res.topup.status === 'completed') {
                toast.success(res.message);
            } else if (res.topup.status === 'failed') {
                toast.error(res.message);
            } else {
                toast.info(res.message);
            }
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal cek status pembayaran.');
        } finally {
            setSyncingLedgerId(null);
        }
    };

    const handleSaveMargin = async () => {
        const num = parseInt(marginDraft.replace(/[^0-9]/g, ''), 10);
        if (isNaN(num) || num < 0 || num > 500000) {
            toast.error('Margin harus antara Rp 0 hingga Rp 500.000.');
            return;
        }
        setSavingMargin(true);
        try {
            const res = await apiJson<{
                message: string;
                markup_amount: number;
                round_step: number;
                wallet_balance: number;
            }>('/store-ppob/settings', {
                method: 'PUT',
                body: JSON.stringify({
                    markup_amount: num,
                    round_step: roundStepDraft,
                }),
            });
            setWallet((prev) => ({
                ...prev,
                markup_amount: res.markup_amount,
                round_step: res.round_step ?? roundStepDraft,
                wallet_balance: res.wallet_balance ?? prev.wallet_balance,
            }));
            setMarginOpen(false);
            toast.success(res.message || 'Margin PPOB berhasil disimpan.');
            loadProducts();
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal menyimpan margin.');
        } finally {
            setSavingMargin(false);
        }
    };

    const handleSyncCatalog = async () => {
        setSyncingCatalog(true);
        try {
            const res = await apiJson<{ message: string; synced: number }>('/store-ppob/sync', {
                method: 'POST',
            });
            toast.success(res.message || 'Katalog PPOB berhasil disinkronkan.');
            await loadProducts();
        } catch (err) {
            toast.error(err instanceof Error ? err.message : 'Gagal sinkronisasi katalog.');
        } finally {
            setSyncingCatalog(false);
        }
    };

    const copyText = (text: string, label = 'Teks') => {
        navigator.clipboard?.writeText(text);
        toast.success(`${label} berhasil disalin.`);
    };

    const filteredOrders = useMemo(() => {
        const q = historySearch.trim().toLowerCase();
        if (!q) return orders;
        return orders.filter(
            (o) =>
                o.order_number.toLowerCase().includes(q) ||
                o.customer_no.toLowerCase().includes(q) ||
                (o.customer_name || '').toLowerCase().includes(q) ||
                (o.digiflazz_sn || '').toLowerCase().includes(q) ||
                o.product_name.toLowerCase().includes(q),
        );
    }, [orders, historySearch]);

    const printReceipt = (order: PpobOrderItem) => {
        const win = window.open('', '_blank', 'width=420,height=640');
        if (!win) {
            toast.error('Pop-up diblokir browser. Izinkan pop-up untuk mencetak struk.');
            return;
        }
        const safe = (s: string) =>
            s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
        win.document.write(`<!doctype html><html><head><title>Struk ${safe(order.order_number)}</title>
        <style>
            body{font-family:monospace;padding:18px;max-width:320px;margin:0 auto;color:#111;font-size:12px}
            h2{text-align:center;margin:0 0 4px;font-size:15px}
            .muted{text-align:center;color:#555;margin-bottom:12px}
            hr{border:none;border-top:1px dashed #999;margin:10px 0}
            .row{display:flex;justify-content:space-between;gap:8px;margin:4px 0}
            .sn{background:#f1f5f9;border:1px solid #cbd5e1;padding:10px;border-radius:6px;margin-top:10px;word-break:break-all;font-weight:bold;font-size:13px;text-align:center}
        </style></head><body>
        <h2>STRUK TRANSAKSI PPOB</h2>
        <div class="muted">${safe(order.order_number)}<br/>${safe(formatDateTime(order.created_at))}</div>
        <hr/>
        <div class="row"><span>Produk</span><strong>${safe(order.product_name)}</strong></div>
        <div class="row"><span>Nomor Tujuan</span><strong>${safe(order.customer_no)}</strong></div>
        ${order.customer_name ? `<div class="row"><span>Nama</span><strong>${safe(order.customer_name)}</strong></div>` : ''}
        <div class="row"><span>Status</span><strong>${safe(order.digiflazz_status)}</strong></div>
        <div class="row"><span>Pembayaran</span><strong>${safe(order.payment_method)}</strong></div>
        <hr/>
        <div class="row"><span>Total Bayar</span><strong>${safe(formatRp(order.selling_price))}</strong></div>
        ${order.digiflazz_sn ? `<div class="sn">TOKEN / SN:<br/>${safe(order.digiflazz_sn)}</div>` : ''}
        <hr/>
        <div class="muted">Simpan struk ini sebagai bukti transaksi sah.</div>
        <script>window.onload=function(){window.print();}</script>
        </body></html>`);
        win.document.close();
    };

    // ---- Render ----

    return (
        <div className="min-h-screen space-y-6 bg-muted/30 p-4 md:p-6">
            <Head title="Pulsa & PPOB" />

            {/* Header */}
            <div className="flex flex-col justify-between gap-4 md:flex-row md:items-center">
                <div>
                    <div className="flex items-center gap-2">
                        <h1 className="text-2xl font-semibold tracking-tight text-foreground">
                            Pulsa &amp; PPOB
                        </h1>
                        <Badge variant="secondary" className="font-medium">
                            Dompet Toko
                        </Badge>
                    </div>
                    <p className="text-sm text-muted-foreground">
                        Jual pulsa, paket data, dan token PLN langsung dari kasir. Saldo &amp; transaksi tersinkron otomatis dengan aplikasi mobile.
                    </p>
                </div>

                <div className="flex flex-wrap items-center gap-2">
                    <Button
                        variant="outline"
                        size="sm"
                        onClick={handleSyncCatalog}
                        disabled={syncingCatalog}
                    >
                        {syncingCatalog ? (
                            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                        ) : (
                            <RefreshCw className="mr-2 h-4 w-4" />
                        )}
                        Sinkron Produk
                    </Button>
                    {wallet.can_manage && (
                        <Button
                            variant="outline"
                            size="sm"
                            onClick={() => {
                                setMarginDraft(String(wallet.markup_amount));
                                setRoundStepDraft(wallet.round_step ?? 500);
                                setMarginOpen(true);
                            }}
                        >
                            <Settings2 className="mr-2 h-4 w-4" />
                            Atur Margin
                        </Button>
                    )}
                </div>
            </div>

            {/* Wallet Hero Card */}
            <Card className="overflow-hidden border-0 bg-gradient-to-br from-slate-900 via-slate-900 to-indigo-950 text-white shadow-lg">
                <CardContent className="p-6">
                    <div className="flex flex-col justify-between gap-6 lg:flex-row lg:items-center">
                        <div className="space-y-2">
                            <div className="flex items-center gap-2 text-xs font-medium uppercase tracking-wider text-slate-300">
                                <Wallet className="h-4 w-4 text-emerald-400" />
                                Saldo Dompet PPOB Toko
                                <button
                                    type="button"
                                    onClick={loadSettings}
                                    className="ml-1 inline-flex items-center rounded-md p-1 text-slate-400 transition hover:bg-white/10 hover:text-white"
                                    title="Muat ulang saldo"
                                >
                                    <RefreshCw
                                        className={cn(
                                            'h-3.5 w-3.5',
                                            refreshingWallet && 'animate-spin',
                                        )}
                                    />
                                </button>
                            </div>
                            <div className="text-3xl font-bold tracking-tight md:text-4xl">
                                {formatRp(wallet.wallet_balance)}
                            </div>
                            <div className="flex flex-wrap items-center gap-3 pt-1 text-xs text-slate-300">
                                <span className="inline-flex items-center gap-1.5 rounded-full bg-white/10 px-3 py-1">
                                    <Sparkles className="h-3.5 w-3.5 text-emerald-400" />
                                    Margin Toko:{' '}
                                    <strong className="text-white">
                                        +{formatRp(wallet.markup_amount)}
                                    </strong>{' '}
                                    / trx
                                </span>
                                <span className="inline-flex items-center gap-1.5 rounded-full bg-white/10 px-3 py-1">
                                    Biaya Platform:{' '}
                                    <strong className="text-white">
                                        {formatRp(wallet.platform_margin)}
                                    </strong>{' '}
                                    / trx
                                </span>
                            </div>
                        </div>

                        <div className="flex flex-wrap items-center gap-3">
                            <Button
                                size="lg"
                                className="bg-emerald-500 font-semibold text-slate-950 hover:bg-emerald-400"
                                onClick={() => {
                                    setActiveTopUp(null);
                                    setTopUpOpen(true);
                                }}
                            >
                                <Plus className="mr-2 h-4 w-4" />
                                Isi Saldo
                            </Button>
                            <Button
                                size="lg"
                                variant="secondary"
                                className="border-white/15 bg-white/10 text-white hover:bg-white/20"
                                onClick={() => setActiveTab('ledger')}
                            >
                                Riwayat Mutasi
                            </Button>
                        </div>
                    </div>
                </CardContent>
            </Card>

            {/* Segmented Tabs */}
            <div className="inline-flex rounded-xl border bg-background p-1 shadow-xs">
                {[
                    { id: 'buy', label: 'Beli Produk', icon: Smartphone },
                    { id: 'history', label: 'Riwayat Transaksi', icon: Clock },
                    { id: 'ledger', label: 'Mutasi Saldo', icon: Wallet },
                ].map((tab) => {
                    const TabIcon = tab.icon;
                    const active = activeTab === tab.id;
                    return (
                        <button
                            key={tab.id}
                            type="button"
                            onClick={() => setActiveTab(tab.id as 'buy' | 'history' | 'ledger')}
                            className={cn(
                                'inline-flex items-center gap-2 rounded-lg px-4 py-2 text-sm font-medium transition',
                                active
                                    ? 'bg-primary text-primary-foreground shadow-xs'
                                    : 'text-muted-foreground hover:text-foreground',
                            )}
                        >
                            <TabIcon className="h-4 w-4" />
                            {tab.label}
                        </button>
                    );
                })}
            </div>

            {/* TAB 1: BUY */}
            {activeTab === 'buy' && (
                <div className="space-y-5">
                    {/* STEP 1: GRID IKON KATEGORI LAYANAN PPOB (ketika belum memilih kategori) */}
                    {!activeCategory ? (
                        <Card>
                            <CardContent className="space-y-5 p-5">
                                <div className="flex flex-col justify-between gap-3 sm:flex-row sm:items-center">
                                    <div>
                                        <h2 className="text-base font-bold text-foreground">
                                            Pilih Kategori Layanan PPOB
                                        </h2>
                                        <p className="text-xs text-muted-foreground">
                                            Klik ikon layanan untuk membuka form pembelian atau cek tagihan sesuai jenis produk.
                                        </p>
                                    </div>
                                    <Badge variant="outline" className="self-start text-xs sm:self-auto">
                                        {categoryTiles.length} Kategori Tersedia
                                    </Badge>
                                </div>

                                {loadingProducts ? (
                                    <div className="grid grid-cols-3 gap-3 sm:grid-cols-4 md:grid-cols-6">
                                        {Array.from({ length: 12 }).map((_, idx) => (
                                            <div
                                                key={idx}
                                                className="h-24 animate-pulse rounded-2xl border bg-muted/40"
                                            />
                                        ))}
                                    </div>
                                ) : categoryTiles.length === 0 ? (
                                    <div className="flex flex-col items-center justify-center gap-3 rounded-xl border border-dashed py-12 text-center">
                                        <Smartphone className="h-10 w-10 text-muted-foreground/50" />
                                        <div>
                                            <p className="font-medium text-foreground">
                                                Katalog PPOB belum disinkronkan
                                            </p>
                                            <p className="text-xs text-muted-foreground">
                                                Klik tombol <strong>Sinkron Produk</strong> di kanan atas untuk memuat daftar layanan.
                                            </p>
                                        </div>
                                    </div>
                                ) : (
                                    <div className="grid grid-cols-3 gap-3 sm:grid-cols-4 md:grid-cols-6">
                                        {categoryTiles.map((cat) => (
                                            <button
                                                key={cat.key}
                                                type="button"
                                                onClick={() => handleSelectCategory(cat)}
                                                className="group flex flex-col items-center justify-center gap-2.5 rounded-2xl border border-border/80 bg-card px-2.5 py-4 text-center transition hover:-translate-y-0.5 hover:border-primary/60 hover:bg-primary/[0.03] hover:shadow-md focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none"
                                            >
                                                <div className="flex h-12 w-12 items-center justify-center rounded-2xl bg-muted/50 p-2 transition group-hover:bg-background group-hover:shadow-xs">
                                                    <img
                                                        src={cat.icon}
                                                        alt={cat.label}
                                                        loading="lazy"
                                                        decoding="async"
                                                        width={40}
                                                        height={40}
                                                        className="h-9 w-9 object-contain"
                                                    />
                                                </div>
                                                <span className="line-clamp-2 text-xs font-semibold text-foreground group-hover:text-primary">
                                                    {cat.label}
                                                </span>
                                            </button>
                                        ))}
                                    </div>
                                )}
                            </CardContent>
                        </Card>
                    ) : (
                        /* STEP 2: FORM DINAMIS SESUAI KATEGORI TERPILIH */
                        <>
                            <Card>
                                <CardContent className="space-y-5 p-5">
                                    {/* Header Kategori Aktif + Tombol Kembali (tanpa sub-menu dobel) */}
                                    <div className="flex flex-wrap items-center justify-between gap-3 border-b pb-4">
                                        <div className="flex items-center gap-3">
                                            <div className="flex h-11 w-11 items-center justify-center rounded-xl border bg-muted/40 p-1.5">
                                                <img
                                                    src={activeCategory.icon}
                                                    alt={activeCategory.label}
                                                    width={32}
                                                    height={32}
                                                    className="h-8 w-8 object-contain"
                                                />
                                            </div>
                                            <div>
                                                <h2 className="text-base font-bold text-foreground">
                                                    {activeCategory.label}
                                                </h2>
                                                <p className="text-xs text-muted-foreground">
                                                    {isPostpaidOnlyCategory
                                                        ? `${postpaidProducts.length} layanan tersedia`
                                                        : `${filteredProducts.length} layanan tersedia`}
                                                </p>
                                            </div>
                                        </div>

                                        <Button
                                            type="button"
                                            variant="outline"
                                            size="sm"
                                            onClick={() => handleSelectCategory(null)}
                                        >
                                            <ArrowLeft className="mr-1.5 h-3.5 w-3.5" />
                                            Ganti Layanan
                                        </Button>
                                    </div>

                                    {/* Segmented Selector Khusus BPJS Kesehatan vs Ketenagakerjaan */}
                                    {activeCategory.isBpjs && (
                                        <div className="space-y-2.5">
                                            <Label>Pilih Jenis BPJS</Label>
                                            <div className="grid grid-cols-1 gap-2.5 sm:max-w-lg sm:grid-cols-2">
                                                {(
                                                    [
                                                        {
                                                            val: 'kesehatan' as const,
                                                            label: 'BPJS Kesehatan',
                                                            desc: 'Iuran JKN-KIS perorangan/keluarga',
                                                            available: bpjsAvailability.kesehatan,
                                                        },
                                                        {
                                                            val: 'ketenagakerjaan' as const,
                                                            label: 'BPJS Ketenagakerjaan',
                                                            desc: 'Iuran BPU / JKK, JKM, JHT',
                                                            available: bpjsAvailability.ketenagakerjaan,
                                                        },
                                                    ] as const
                                                ).map((opt) => (
                                                    <button
                                                        key={opt.val}
                                                        type="button"
                                                        onClick={() => {
                                                            setBpjsType(opt.val);
                                                            setBillInquiry(null);
                                                            setCustomerNo('');
                                                        }}
                                                        className={cn(
                                                            'flex flex-col items-start rounded-xl border px-3.5 py-3 text-left transition',
                                                            bpjsType === opt.val
                                                                ? 'border-primary bg-primary/5 ring-2 ring-primary/20'
                                                                : 'bg-background hover:bg-muted/60',
                                                        )}
                                                    >
                                                        <div className="flex w-full items-center justify-between gap-2">
                                                            <span
                                                                className={cn(
                                                                    'text-sm font-bold',
                                                                    bpjsType === opt.val
                                                                        ? 'text-primary'
                                                                        : 'text-foreground',
                                                                )}
                                                            >
                                                                {opt.label}
                                                            </span>
                                                            <span
                                                                className={cn(
                                                                    'rounded-full px-2 py-0.5 text-[10px] font-semibold',
                                                                    opt.available
                                                                        ? 'bg-emerald-100 text-emerald-700 dark:bg-emerald-950 dark:text-emerald-300'
                                                                        : 'bg-amber-100 text-amber-700 dark:bg-amber-950 dark:text-amber-300',
                                                                )}
                                                            >
                                                                {opt.available
                                                                    ? 'Tersedia'
                                                                    : 'Belum Aktif'}
                                                            </span>
                                                        </div>
                                                        <span className="mt-0.5 text-[11px] text-muted-foreground">
                                                            {opt.desc}
                                                        </span>
                                                    </button>
                                                ))}
                                            </div>

                                            {isBpjsUnavailable && (
                                                <div className="flex items-start gap-2.5 rounded-xl border border-amber-200 bg-amber-50 px-3.5 py-3 text-xs text-amber-900 dark:border-amber-900/60 dark:bg-amber-950/30 dark:text-amber-200">
                                                    <AlertCircle className="mt-0.5 h-4 w-4 shrink-0 text-amber-600" />
                                                    <div>
                                                        <p className="font-semibold">
                                                            {bpjsType === 'ketenagakerjaan'
                                                                ? 'BPJS Ketenagakerjaan belum tersedia dari penyedia saat ini.'
                                                                : 'BPJS Kesehatan belum tersedia dari penyedia saat ini.'}
                                                        </p>
                                                        <p className="mt-0.5 text-amber-800/80 dark:text-amber-300/80">
                                                            Silakan klik tombol <strong>Sinkron Produk</strong> di kanan atas secara berkala, atau pilih jenis BPJS yang berstatus <strong>Tersedia</strong>.
                                                        </p>
                                                    </div>
                                                </div>
                                            )}
                                        </div>
                                    )}

                                    {/* Picker Trigger + Modal Pencarian (Anti-Tabrakan & Ringan untuk 200+ Wilayah PDAM / Layanan) */}
                                    {!activeCategory.isBpjs &&
                                        isPostpaidOnlyCategory &&
                                        postpaidProducts.length > 1 && (
                                            <div className="space-y-1.5">
                                                <Label htmlFor="ppob-postpaid-trigger">
                                                    {activeCategory.key === 'air-pdam'
                                                        ? 'Wilayah Air PDAM'
                                                        : activeCategory.key === 'internet-tv'
                                                          ? 'Provider Internet / TV'
                                                          : `Layanan ${activeCategory.label}`}
                                                </Label>
                                                <div className="flex items-center gap-2">
                                                    <button
                                                        id="ppob-postpaid-trigger"
                                                        type="button"
                                                        onClick={() => {
                                                            setPostpaidSearch('');
                                                            setPostpaidRenderLimit(50);
                                                            setPostpaidPickerOpen(true);
                                                        }}
                                                        className={cn(
                                                            'flex h-11 w-full items-center justify-between gap-3 rounded-xl border bg-background px-3.5 text-left text-sm transition hover:border-primary/60 focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none',
                                                            selectedPostpaidProduct
                                                                ? 'border-primary/50 font-semibold text-foreground'
                                                                : 'border-input text-muted-foreground',
                                                        )}
                                                    >
                                                        <span className="flex min-w-0 items-center gap-2.5">
                                                            <Search className="h-4 w-4 shrink-0 text-muted-foreground" />
                                                            <span className="truncate">
                                                                {selectedPostpaidProduct
                                                                    ? selectedPostpaidProduct.product_name
                                                                    : activeCategory.key === 'air-pdam'
                                                                      ? `Cari & pilih wilayah PDAM (${postpaidProducts.length} tersedia)...`
                                                                      : `Cari & pilih ${activeCategory.label.toLowerCase()} (${postpaidProducts.length} tersedia)...`}
                                                            </span>
                                                        </span>
                                                        <span className="flex shrink-0 items-center gap-1.5">
                                                            <Badge
                                                                variant="secondary"
                                                                className="hidden text-[11px] font-medium sm:inline-flex"
                                                            >
                                                                {postpaidProducts.length}{' '}
                                                                {activeCategory.key === 'air-pdam'
                                                                    ? 'wilayah'
                                                                    : 'layanan'}
                                                            </Badge>
                                                            <ChevronDown className="h-4 w-4 text-muted-foreground" />
                                                        </span>
                                                    </button>

                                                    {selectedPostpaidProduct && (
                                                        <Button
                                                            type="button"
                                                            variant="outline"
                                                            size="icon"
                                                            className="h-11 w-11 shrink-0 rounded-xl"
                                                            onClick={() => {
                                                                setSelectedPostpaidSku('');
                                                                setBillInquiry(null);
                                                            }}
                                                            title="Hapus pilihan"
                                                            aria-label="Hapus pilihan"
                                                        >
                                                            <X className="h-4 w-4" />
                                                        </Button>
                                                    )}
                                                </div>

                                                <Dialog
                                                    open={postpaidPickerOpen}
                                                    onOpenChange={setPostpaidPickerOpen}
                                                >
                                                    <DialogContent className="flex max-h-[82vh] flex-col gap-0 overflow-hidden p-0 sm:max-w-lg">
                                                        <DialogHeader className="border-b px-5 pt-5 pb-4">
                                                            <DialogTitle>
                                                                {activeCategory.key === 'air-pdam'
                                                                    ? 'Pilih Wilayah Air PDAM'
                                                                    : activeCategory.key === 'internet-tv'
                                                                      ? 'Pilih Provider Internet / TV'
                                                                      : `Pilih Layanan ${activeCategory.label}`}
                                                            </DialogTitle>
                                                            <DialogDescription>
                                                                Ketik nama kota, kabupaten, atau penyedia untuk mencari cepat dari {postpaidProducts.length} layanan.
                                                            </DialogDescription>
                                                            <div className="relative pt-2">
                                                                <Search className="pointer-events-none absolute top-1/2 left-3 mt-1 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                                                                <Input
                                                                    autoFocus
                                                                    value={postpaidSearch}
                                                                    onChange={(e) => {
                                                                        setPostpaidSearch(e.target.value);
                                                                        setPostpaidRenderLimit(50);
                                                                    }}
                                                                    onKeyDown={(e) => {
                                                                        if (
                                                                            e.key === 'Enter' &&
                                                                            filteredPostpaidOptions.length > 0
                                                                        ) {
                                                                            e.preventDefault();
                                                                            const first =
                                                                                filteredPostpaidOptions[0];
                                                                            setSelectedPostpaidSku(
                                                                                first.buyer_sku_code,
                                                                            );
                                                                            setBillInquiry(null);
                                                                            setPostpaidPickerOpen(false);
                                                                        }
                                                                    }}
                                                                    placeholder={
                                                                        activeCategory.key === 'air-pdam'
                                                                            ? 'Cari wilayah (mis. Rembang, Jakarta, Bandung)...'
                                                                            : `Cari ${activeCategory.label.toLowerCase()}...`
                                                                    }
                                                                    className="h-10 pr-9 pl-9"
                                                                />
                                                                {postpaidSearch && (
                                                                    <button
                                                                        type="button"
                                                                        onClick={() => {
                                                                            setPostpaidSearch('');
                                                                            setPostpaidRenderLimit(50);
                                                                        }}
                                                                        className="absolute top-1/2 right-2.5 mt-1 -translate-y-1/2 rounded-md p-1 text-muted-foreground hover:bg-muted hover:text-foreground"
                                                                        aria-label="Hapus pencarian"
                                                                    >
                                                                        <X className="h-3.5 w-3.5" />
                                                                    </button>
                                                                )}
                                                            </div>
                                                        </DialogHeader>

                                                        <div className="flex items-center justify-between border-b bg-muted/30 px-5 py-2 text-[11px] text-muted-foreground">
                                                            <span>
                                                                Menampilkan{' '}
                                                                <strong className="text-foreground">
                                                                    {visiblePostpaidOptions.length}
                                                                </strong>{' '}
                                                                dari{' '}
                                                                <strong className="text-foreground">
                                                                    {filteredPostpaidOptions.length}
                                                                </strong>{' '}
                                                                hasil
                                                            </span>
                                                            <span>Tekan Enter untuk pilih teratas</span>
                                                        </div>

                                                        <div className="flex-1 overflow-y-auto p-2">
                                                            {visiblePostpaidOptions.length === 0 ? (
                                                                <div className="flex flex-col items-center justify-center gap-1.5 py-10 text-center">
                                                                    <Search className="h-7 w-7 text-muted-foreground/40" />
                                                                    <p className="text-sm font-medium text-foreground">
                                                                        Wilayah / layanan tidak ditemukan
                                                                    </p>
                                                                    <p className="text-xs text-muted-foreground">
                                                                        Coba kata kunci lain untuk "{postpaidSearch}".
                                                                    </p>
                                                                </div>
                                                            ) : (
                                                                <div className="space-y-1">
                                                                    {visiblePostpaidOptions.map((p) => {
                                                                        const active =
                                                                            selectedPostpaidSku ===
                                                                            p.buyer_sku_code;
                                                                        return (
                                                                            <button
                                                                                key={p.buyer_sku_code}
                                                                                type="button"
                                                                                onClick={() => {
                                                                                    setSelectedPostpaidSku(
                                                                                        p.buyer_sku_code,
                                                                                    );
                                                                                    setBillInquiry(null);
                                                                                    setPostpaidPickerOpen(
                                                                                        false,
                                                                                    );
                                                                                }}
                                                                                className={cn(
                                                                                    'flex w-full items-center justify-between gap-3 rounded-xl px-3.5 py-2.5 text-left text-sm transition',
                                                                                    active
                                                                                        ? 'bg-primary/10 font-semibold text-primary'
                                                                                        : 'text-foreground hover:bg-muted',
                                                                                )}
                                                                            >
                                                                                <span className="truncate">
                                                                                    {p.product_name}
                                                                                </span>
                                                                                {active && (
                                                                                    <CheckCircle2 className="h-4 w-4 shrink-0 text-primary" />
                                                                                )}
                                                                            </button>
                                                                        );
                                                                    })}

                                                                    {filteredPostpaidOptions.length >
                                                                        visiblePostpaidOptions.length && (
                                                                        <div className="pt-2 pb-1 text-center">
                                                                            <Button
                                                                                type="button"
                                                                                variant="outline"
                                                                                size="sm"
                                                                                onClick={() =>
                                                                                    setPostpaidRenderLimit(
                                                                                        (prev) =>
                                                                                            prev + 50,
                                                                                    )
                                                                                }
                                                                            >
                                                                                Tampilkan 50 Lainnya (sisa{' '}
                                                                                {filteredPostpaidOptions.length -
                                                                                    visiblePostpaidOptions.length}
                                                                                )
                                                                            </Button>
                                                                        </div>
                                                                    )}
                                                                </div>
                                                            )}
                                                        </div>
                                                    </DialogContent>
                                                </Dialog>
                                            </div>
                                        )}

                                    {/* Picker Modal Provider / Game / E-Money / Voucher (untuk kategori Prabayar / Hybrid dengan >1 brand) */}
                                    {!isPostpaidOnlyCategory && availableBrands.length > 1 && (
                                        <div className="space-y-1.5">
                                            <Label htmlFor="ppob-brand-trigger">
                                                {brandPickerMeta.label}
                                            </Label>
                                            <div className="flex items-center gap-2">
                                                <button
                                                    id="ppob-brand-trigger"
                                                    type="button"
                                                    onClick={() => {
                                                        setBrandSearch('');
                                                        setBrandRenderLimit(50);
                                                        setBrandPickerOpen(true);
                                                    }}
                                                    className={cn(
                                                        'flex h-11 w-full items-center justify-between gap-3 rounded-xl border bg-background px-3.5 text-left text-sm transition hover:border-primary/60 focus-visible:ring-2 focus-visible:ring-primary focus-visible:outline-none',
                                                        selectedBrand
                                                            ? 'border-primary/50 font-semibold text-foreground'
                                                            : 'border-input text-muted-foreground',
                                                    )}
                                                >
                                                    <span className="flex min-w-0 items-center gap-2.5">
                                                        <Search className="h-4 w-4 shrink-0 text-muted-foreground" />
                                                        <span className="truncate">
                                                            {selectedBrand
                                                                ? selectedBrand
                                                                : `Semua ${brandPickerMeta.unit} (${availableBrands.length} tersedia) — klik untuk pilih`}
                                                        </span>
                                                    </span>
                                                    <span className="flex shrink-0 items-center gap-1.5">
                                                        <Badge
                                                            variant="secondary"
                                                            className="hidden text-[11px] font-medium sm:inline-flex"
                                                        >
                                                            {availableBrands.length}{' '}
                                                            {brandPickerMeta.unit}
                                                        </Badge>
                                                        <ChevronDown className="h-4 w-4 text-muted-foreground" />
                                                    </span>
                                                </button>

                                                {selectedBrand && (
                                                    <Button
                                                        type="button"
                                                        variant="outline"
                                                        size="icon"
                                                        className="h-11 w-11 shrink-0 rounded-xl"
                                                        onClick={() => {
                                                            setSelectedBrand('');
                                                            setVisibleLimit(60);
                                                        }}
                                                        title="Tampilkan semua provider"
                                                        aria-label="Tampilkan semua provider"
                                                    >
                                                        <X className="h-4 w-4" />
                                                    </Button>
                                                )}
                                            </div>

                                            <Dialog
                                                open={brandPickerOpen}
                                                onOpenChange={setBrandPickerOpen}
                                            >
                                                <DialogContent className="flex max-h-[82vh] flex-col gap-0 overflow-hidden p-0 sm:max-w-lg">
                                                    <DialogHeader className="border-b px-5 pt-5 pb-4">
                                                        <DialogTitle>
                                                            {brandPickerMeta.label}
                                                        </DialogTitle>
                                                        <DialogDescription>
                                                            Ketik untuk mencari cepat dari {availableBrands.length} {brandPickerMeta.unit} tersedia.
                                                        </DialogDescription>
                                                        <div className="relative pt-2">
                                                            <Search className="pointer-events-none absolute top-1/2 left-3 mt-1 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                                                            <Input
                                                                autoFocus
                                                                value={brandSearch}
                                                                onChange={(e) => {
                                                                    setBrandSearch(e.target.value);
                                                                    setBrandRenderLimit(50);
                                                                }}
                                                                onKeyDown={(e) => {
                                                                    if (
                                                                        e.key === 'Enter' &&
                                                                        filteredBrandOptions.length > 0
                                                                    ) {
                                                                        e.preventDefault();
                                                                        setSelectedBrand(
                                                                            filteredBrandOptions[0],
                                                                        );
                                                                        setVisibleLimit(60);
                                                                        setBrandPickerOpen(false);
                                                                    }
                                                                }}
                                                                placeholder={brandPickerMeta.placeholder}
                                                                className="h-10 pr-9 pl-9"
                                                            />
                                                            {brandSearch && (
                                                                <button
                                                                    type="button"
                                                                    onClick={() => {
                                                                        setBrandSearch('');
                                                                        setBrandRenderLimit(50);
                                                                    }}
                                                                    className="absolute top-1/2 right-2.5 mt-1 -translate-y-1/2 rounded-md p-1 text-muted-foreground hover:bg-muted hover:text-foreground"
                                                                    aria-label="Hapus pencarian"
                                                                >
                                                                    <X className="h-3.5 w-3.5" />
                                                                </button>
                                                            )}
                                                        </div>
                                                    </DialogHeader>

                                                    <div className="flex items-center justify-between border-b bg-muted/30 px-5 py-2 text-[11px] text-muted-foreground">
                                                        <span>
                                                            Menampilkan{' '}
                                                            <strong className="text-foreground">
                                                                {visibleBrandOptions.length}
                                                            </strong>{' '}
                                                            dari{' '}
                                                            <strong className="text-foreground">
                                                                {filteredBrandOptions.length}
                                                            </strong>{' '}
                                                            hasil
                                                        </span>
                                                        <span>Tekan Enter untuk pilih teratas</span>
                                                    </div>

                                                    <div className="flex-1 overflow-y-auto p-2">
                                                        <div className="space-y-1">
                                                            {!brandSearch.trim() && (
                                                                <button
                                                                    type="button"
                                                                    onClick={() => {
                                                                        setSelectedBrand('');
                                                                        setVisibleLimit(60);
                                                                        setBrandPickerOpen(false);
                                                                    }}
                                                                    className={cn(
                                                                        'flex w-full items-center justify-between gap-3 rounded-xl px-3.5 py-2.5 text-left text-sm transition',
                                                                        selectedBrand === ''
                                                                            ? 'bg-primary/10 font-semibold text-primary'
                                                                            : 'text-foreground hover:bg-muted',
                                                                    )}
                                                                >
                                                                    <span>
                                                                        Semua {brandPickerMeta.unit}
                                                                    </span>
                                                                    {selectedBrand === '' && (
                                                                        <CheckCircle2 className="h-4 w-4 shrink-0 text-primary" />
                                                                    )}
                                                                </button>
                                                            )}

                                                            {visibleBrandOptions.length === 0 ? (
                                                                <div className="flex flex-col items-center justify-center gap-1.5 py-10 text-center">
                                                                    <Search className="h-7 w-7 text-muted-foreground/40" />
                                                                    <p className="text-sm font-medium text-foreground">
                                                                        Tidak ditemukan
                                                                    </p>
                                                                    <p className="text-xs text-muted-foreground">
                                                                        Coba kata kunci lain untuk "{brandSearch}".
                                                                    </p>
                                                                </div>
                                                            ) : (
                                                                <>
                                                                    {visibleBrandOptions.map((b) => {
                                                                        const active =
                                                                            selectedBrand === b;
                                                                        return (
                                                                            <button
                                                                                key={b}
                                                                                type="button"
                                                                                onClick={() => {
                                                                                    setSelectedBrand(b);
                                                                                    setVisibleLimit(60);
                                                                                    setBrandPickerOpen(
                                                                                        false,
                                                                                    );
                                                                                }}
                                                                                className={cn(
                                                                                    'flex w-full items-center justify-between gap-3 rounded-xl px-3.5 py-2.5 text-left text-sm transition',
                                                                                    active
                                                                                        ? 'bg-primary/10 font-semibold text-primary'
                                                                                        : 'text-foreground hover:bg-muted',
                                                                                )}
                                                                            >
                                                                                <span className="truncate">
                                                                                    {b}
                                                                                </span>
                                                                                {active && (
                                                                                    <CheckCircle2 className="h-4 w-4 shrink-0 text-primary" />
                                                                                )}
                                                                            </button>
                                                                        );
                                                                    })}

                                                                    {filteredBrandOptions.length >
                                                                        visibleBrandOptions.length && (
                                                                        <div className="pt-2 pb-1 text-center">
                                                                            <Button
                                                                                type="button"
                                                                                variant="outline"
                                                                                size="sm"
                                                                                onClick={() =>
                                                                                    setBrandRenderLimit(
                                                                                        (prev) =>
                                                                                            prev + 50,
                                                                                    )
                                                                                }
                                                                            >
                                                                                Tampilkan 50 Lainnya (sisa{' '}
                                                                                {filteredBrandOptions.length -
                                                                                    visibleBrandOptions.length}
                                                                                )
                                                                            </Button>
                                                                        </div>
                                                                    )}
                                                                </>
                                                            )}
                                                        </div>
                                                    </div>
                                                </DialogContent>
                                            </Dialog>
                                        </div>
                                    )}

                                    {/* Form Input Tujuan Dinamis */}
                                    <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
                                        <div
                                            className={cn(
                                                'space-y-1.5',
                                                activeCategory.hasZoneId
                                                    ? isTargetReady
                                                        ? 'lg:col-span-5'
                                                        : 'lg:col-span-8'
                                                    : isPostpaidOnlyCategory || !isTargetReady
                                                      ? 'lg:col-span-12'
                                                      : 'lg:col-span-7',
                                            )}
                                        >
                                            <Label htmlFor="ppob-customer-no">
                                                {dynamicInputConfig.label}
                                            </Label>
                                            <div className="flex flex-col gap-2 sm:flex-row">
                                                <Input
                                                    id="ppob-customer-no"
                                                    value={customerNo}
                                                    disabled={isBpjsUnavailable}
                                                    aria-invalid={targetValidation.status === 'invalid'}
                                                    inputMode={
                                                        activeCategory.numericOnly ? 'numeric' : 'text'
                                                    }
                                                    onChange={(e) =>
                                                        handleCustomerNoChange(e.target.value)
                                                    }
                                                    onKeyDown={(e) => {
                                                        if (e.key !== 'Enter') return;
                                                        if (isPlnCategory && targetValidation.valid && !checkingPln) {
                                                            e.preventDefault();
                                                            handleCheckPln();
                                                        } else if (
                                                            isPostpaidOnlyCategory &&
                                                            !isBpjsUnavailable &&
                                                            selectedPostpaidSku &&
                                                            targetValidation.valid &&
                                                            !checkingBill
                                                        ) {
                                                            e.preventDefault();
                                                            handleCheckBill();
                                                        }
                                                    }}
                                                    placeholder={dynamicInputConfig.placeholder}
                                                    className={cn(
                                                        'font-mono text-base transition-colors',
                                                        targetValidation.status === 'valid' &&
                                                            'border-emerald-500 focus-visible:ring-emerald-500/30',
                                                        targetValidation.status === 'invalid' &&
                                                            'border-rose-500 focus-visible:ring-rose-500/30',
                                                    )}
                                                />
                                                {isPlnCategory && (
                                                    <Button
                                                        type="button"
                                                        onClick={handleCheckPln}
                                                        disabled={checkingPln || !targetValidation.valid}
                                                        className="shrink-0"
                                                    >
                                                        {checkingPln ? (
                                                            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                                                        ) : (
                                                            <Zap className="mr-2 h-4 w-4" />
                                                        )}
                                                        Cek PLN
                                                    </Button>
                                                )}
                                                {isPostpaidOnlyCategory && (
                                                    <Button
                                                        type="button"
                                                        onClick={() => handleCheckBill()}
                                                        disabled={
                                                            checkingBill ||
                                                            isBpjsUnavailable ||
                                                            !selectedPostpaidSku ||
                                                            !targetValidation.valid
                                                        }
                                                        className="shrink-0"
                                                    >
                                                        {checkingBill ? (
                                                            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                                                        ) : (
                                                            <FileSearch className="mr-2 h-4 w-4" />
                                                        )}
                                                        Cek Tagihan
                                                    </Button>
                                                )}
                                            </div>
                                            {targetValidation.status === 'valid' ? (
                                                <p className="flex items-center gap-1.5 text-xs font-medium text-emerald-600 dark:text-emerald-400">
                                                    <CheckCircle2 className="h-3.5 w-3.5 shrink-0" />
                                                    <span>{targetValidation.message}</span>
                                                </p>
                                            ) : targetValidation.status === 'invalid' ? (
                                                <p className="flex items-center gap-1.5 text-xs font-medium text-rose-600 dark:text-rose-400">
                                                    <AlertCircle className="h-3.5 w-3.5 shrink-0" />
                                                    <span>{targetValidation.message}</span>
                                                </p>
                                            ) : targetValidation.status === 'incomplete' ? (
                                                <p className="flex items-center gap-1.5 text-xs font-medium text-amber-600 dark:text-amber-400">
                                                    <AlertCircle className="h-3.5 w-3.5 shrink-0" />
                                                    <span>{targetValidation.message}</span>
                                                </p>
                                            ) : (
                                                <p className="text-xs text-muted-foreground">
                                                    {dynamicInputConfig.helper}
                                                </p>
                                            )}

                                            {plnInfo && (
                                                <div className="mt-2 flex items-center gap-2 rounded-lg border border-emerald-200 bg-emerald-50 px-3 py-2 text-sm text-emerald-900 dark:border-emerald-800 dark:bg-emerald-950/40 dark:text-emerald-200">
                                                    <CheckCircle2 className="h-4 w-4 shrink-0 text-emerald-600" />
                                                    <span>
                                                        <strong>{plnInfo.name}</strong>
                                                        {plnInfo.segment_power
                                                            ? ` · ${plnInfo.segment_power}`
                                                            : ''}
                                                    </span>
                                                </div>
                                            )}
                                        </div>

                                        {/* Input Zone / Server ID Khusus Games */}
                                        {activeCategory.hasZoneId && (
                                            <div
                                                className={cn(
                                                    'space-y-1.5',
                                                    isTargetReady ? 'lg:col-span-3' : 'lg:col-span-4',
                                                )}
                                            >
                                                <Label htmlFor="ppob-zone-id">
                                                    Zone / Server ID{' '}
                                                    <span className="font-normal text-muted-foreground">
                                                        (Opsional)
                                                    </span>
                                                </Label>
                                                <Input
                                                    id="ppob-zone-id"
                                                    value={zoneId}
                                                    onChange={(e) =>
                                                        setZoneId(
                                                            sanitizeTargetInput(
                                                                e.target.value,
                                                                false,
                                                                16,
                                                            ),
                                                        )
                                                    }
                                                    placeholder="Contoh: 2145"
                                                    className="font-mono text-base"
                                                />
                                            </div>
                                        )}

                                        {/* Cari Nominal (hanya tampil setelah user mengisi nomor tujuan) */}
                                        {!isPostpaidOnlyCategory && isTargetReady && (
                                            <div
                                                className={cn(
                                                    'space-y-1.5',
                                                    activeCategory.hasZoneId
                                                        ? 'lg:col-span-4'
                                                        : 'lg:col-span-5',
                                                )}
                                            >
                                                <Label htmlFor="ppob-search">
                                                    Cari Produk / Nominal
                                                </Label>
                                                <div className="relative">
                                                    <Search className="pointer-events-none absolute top-1/2 left-3 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                                                    <Input
                                                        id="ppob-search"
                                                        value={searchQuery}
                                                        onChange={(e) => {
                                                            setSearchQuery(e.target.value);
                                                            setVisibleLimit(60);
                                                        }}
                                                        placeholder={`Cari nominal ${activeCategory.label.toLowerCase()}...`}
                                                        className="pl-9"
                                                    />
                                                </div>
                                            </div>
                                        )}
                                    </div>

                                    {/* Kartu Hasil Cek Tagihan Pascabayar (PDAM / BPJS / Tagihan) */}
                                    {billInquiry && (
                                        <div className="rounded-2xl border border-emerald-200 bg-emerald-50/70 p-4 dark:border-emerald-900 dark:bg-emerald-950/30">
                                            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-emerald-200/70 pb-3 dark:border-emerald-900">
                                                <div className="flex items-center gap-2 text-sm font-bold text-emerald-900 dark:text-emerald-200">
                                                    <CheckCircle2 className="h-4 w-4 text-emerald-600" />
                                                    <span>Tagihan Terverifikasi</span>
                                                </div>
                                                {billInquiry.period && (
                                                    <Badge variant="outline" className="bg-background">
                                                        Periode: {billInquiry.period}
                                                    </Badge>
                                                )}
                                            </div>

                                            <div className="mt-3 grid grid-cols-1 gap-2 text-sm sm:grid-cols-2">
                                                <div>
                                                    <span className="text-xs text-muted-foreground">
                                                        Nama Pelanggan
                                                    </span>
                                                    <div className="font-bold text-foreground">
                                                        {billInquiry.customer_name}
                                                    </div>
                                                </div>
                                                <div>
                                                    <span className="text-xs text-muted-foreground">
                                                        Layanan
                                                    </span>
                                                    <div className="font-semibold text-foreground">
                                                        {billInquiry.product_name}
                                                    </div>
                                                </div>
                                                <div>
                                                    <span className="text-xs text-muted-foreground">
                                                        Modal (Potong Dompet)
                                                    </span>
                                                    <div className="font-semibold tabular-nums">
                                                        {formatRp(billInquiry.store_cost)}
                                                    </div>
                                                </div>
                                                <div>
                                                    <span className="text-xs text-muted-foreground">
                                                        Harga Jual · Profit Toko
                                                    </span>
                                                    <div className="font-extrabold text-foreground tabular-nums">
                                                        {formatRp(billInquiry.selling_price)}{' '}
                                                        <span className="text-xs font-bold text-emerald-600 dark:text-emerald-400">
                                                            (+{formatRp(billInquiry.markup)})
                                                        </span>
                                                    </div>
                                                </div>
                                            </div>

                                            <div className="mt-4 flex justify-end">
                                                <Button
                                                    type="button"
                                                    onClick={() => {
                                                        const prod = products.find(
                                                            (p) =>
                                                                p.buyer_sku_code ===
                                                                billInquiry.buyer_sku_code,
                                                        );
                                                        if (prod) {
                                                            setSelectedProduct(prod);
                                                            setPaymentMethod('Tunai');
                                                            setIdempotencyKey(
                                                                generateIdempotencyKey(),
                                                            );
                                                            setTargetConfirmed(true);
                                                        }
                                                    }}
                                                >
                                                    Lanjut Bayar Tagihan ·{' '}
                                                    {formatRp(billInquiry.selling_price)}
                                                </Button>
                                            </div>
                                        </div>
                                    )}

                                </CardContent>
                            </Card>

                            {/* Daftar Nominal Produk (hanya tampil setelah user mengisi form nomor tujuan) */}
                            {!isPostpaidOnlyCategory && (
                                !isTargetReady ? (
                                    <Card className="border-dashed bg-muted/20">
                                        <CardContent className="flex flex-col items-center justify-center gap-2 py-10 text-center">
                                            <div className="flex h-11 w-11 items-center justify-center rounded-2xl border bg-background p-2 shadow-xs">
                                                <img
                                                    src={activeCategory.icon}
                                                    alt={activeCategory.label}
                                                    width={28}
                                                    height={28}
                                                    className="h-7 w-7 object-contain opacity-80"
                                                />
                                            </div>
                                            <p className="text-sm font-semibold text-foreground">
                                                {targetValidation.status === 'invalid'
                                                    ? 'Periksa kembali format nomor tujuan'
                                                    : `Isi ${dynamicInputConfig.label} yang valid terlebih dahulu`}
                                            </p>
                                            <p className="max-w-md text-xs text-muted-foreground">
                                                {targetValidation.message
                                                    ? targetValidation.message
                                                    : `Masukkan ${dynamicInputConfig.label.toLowerCase()} dengan format yang benar untuk menampilkan pilihan nominal ${activeCategory.label}.`}
                                            </p>
                                        </CardContent>
                                    </Card>
                                ) : (
                                <>
                                    {loadingProducts ? (
                                        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
                                            {Array.from({ length: 6 }).map((_, idx) => (
                                                <div
                                                    key={idx}
                                                    className="h-32 animate-pulse rounded-xl border bg-card"
                                                />
                                            ))}
                                        </div>
                                    ) : filteredProducts.length === 0 ? (
                                        <Card>
                                            <CardContent className="flex flex-col items-center justify-center gap-3 py-12 text-center">
                                                <Smartphone className="h-10 w-10 text-muted-foreground/50" />
                                                <div>
                                                    <p className="font-medium text-foreground">
                                                        Belum ada produk sesuai filter
                                                    </p>
                                                    <p className="text-sm text-muted-foreground">
                                                        Coba ubah kata kunci atau klik Sinkron Produk di kanan atas.
                                                    </p>
                                                </div>
                                            </CardContent>
                                        </Card>
                                    ) : (
                                        <>
                                            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
                                                {filteredProducts
                                                    .slice(0, visibleLimit)
                                                    .map((p) => {
                                                        const postpaid = isPostpaidProduct(p);
                                                        return (
                                                            <button
                                                                key={p.buyer_sku_code}
                                                                type="button"
                                                                onClick={() => openPurchaseModal(p)}
                                                                className="group flex flex-col justify-between rounded-xl border bg-card p-4 text-left transition hover:border-primary/60 hover:shadow-md"
                                                            >
                                                                <div className="space-y-1.5">
                                                                    <div className="flex items-center justify-between gap-2">
                                                                        <Badge
                                                                            variant="outline"
                                                                            className="text-[11px]"
                                                                        >
                                                                            {p.brand}
                                                                        </Badge>
                                                                        <span className="font-mono text-[11px] text-muted-foreground">
                                                                            {p.buyer_sku_code}
                                                                        </span>
                                                                    </div>
                                                                    <p className="line-clamp-2 font-semibold text-foreground group-hover:text-primary">
                                                                        {p.product_name}
                                                                    </p>
                                                                    {p.description && (
                                                                        <p className="line-clamp-1 text-xs text-muted-foreground">
                                                                            {p.description}
                                                                        </p>
                                                                    )}
                                                                </div>

                                                                <div className="mt-4 flex items-end justify-between border-t pt-3">
                                                                    {postpaid ? (
                                                                        <>
                                                                            <div className="text-xs font-semibold text-primary">
                                                                                Cek Tagihan Real-Time
                                                                            </div>
                                                                            <Badge variant="secondary">
                                                                                Pascabayar
                                                                            </Badge>
                                                                        </>
                                                                    ) : (
                                                                        <>
                                                                            <div>
                                                                                <div className="text-[11px] text-muted-foreground">
                                                                                    Modal:{' '}
                                                                                    {formatRp(
                                                                                        p.seller_price,
                                                                                    )}
                                                                                </div>
                                                                                <div className="text-base font-bold text-foreground tabular-nums">
                                                                                    {formatRp(
                                                                                        p.selling_price,
                                                                                    )}
                                                                                </div>
                                                                            </div>
                                                                            <Badge className="bg-emerald-500/15 text-emerald-700 hover:bg-emerald-500/20 dark:text-emerald-300">
                                                                                +
                                                                                {formatRp(
                                                                                    p.markup,
                                                                                )}
                                                                            </Badge>
                                                                        </>
                                                                    )}
                                                                </div>
                                                            </button>
                                                        );
                                                    })}
                                            </div>

                                            {filteredProducts.length > visibleLimit && (
                                                <div className="flex justify-center pt-2">
                                                    <Button
                                                        type="button"
                                                        variant="outline"
                                                        onClick={() =>
                                                            setVisibleLimit((prev) => prev + 60)
                                                        }
                                                    >
                                                        Tampilkan lebih banyak (
                                                        {filteredProducts.length - visibleLimit}{' '}
                                                        lagi)
                                                    </Button>
                                                </div>
                                            )}
                                        </>
                                    )}
                                </>
                                )
                            )}
                        </>
                    )}
                </div>
            )}

            {/* TAB 2: HISTORY */}
            {activeTab === 'history' && (
                <Card>
                    <CardContent className="p-0">
                        <div className="flex flex-col gap-3 border-b px-5 py-4 sm:flex-row sm:items-center sm:justify-between">
                            <div>
                                <h2 className="font-semibold text-foreground">
                                    Riwayat Transaksi PPOB
                                </h2>
                                <p className="text-xs text-muted-foreground">
                                    Semua token &amp; SN tersimpan permanen. Klik Struk untuk melihat atau mencetak ulang kapan saja.
                                </p>
                            </div>
                            <div className="flex items-center gap-2">
                                <div className="relative">
                                    <Search className="pointer-events-none absolute top-1/2 left-2.5 h-3.5 w-3.5 -translate-y-1/2 text-muted-foreground" />
                                    <Input
                                        value={historySearch}
                                        onChange={(e) => setHistorySearch(e.target.value)}
                                        placeholder="Cari nomor / token..."
                                        className="h-8 w-44 pl-8 text-xs sm:w-56"
                                    />
                                </div>
                                <Button
                                    variant="outline"
                                    size="sm"
                                    onClick={loadOrders}
                                    disabled={loadingOrders}
                                >
                                    <RefreshCw
                                        className={cn(
                                            'mr-2 h-4 w-4',
                                            loadingOrders && 'animate-spin',
                                        )}
                                    />
                                    Refresh
                                </Button>
                            </div>
                        </div>

                        <div className="overflow-x-auto">
                            <Table>
                                <TableHeader>
                                    <TableRow>
                                        <TableHead>Waktu / Invoice</TableHead>
                                        <TableHead>Produk</TableHead>
                                        <TableHead>Nomor Tujuan</TableHead>
                                        <TableHead>Harga Jual</TableHead>
                                        <TableHead>Status</TableHead>
                                        <TableHead>Token / Voucher / SN</TableHead>
                                        <TableHead className="text-right">Aksi</TableHead>
                                    </TableRow>
                                </TableHeader>
                                <TableBody>
                                    {loadingOrders ? (
                                        <TableRow>
                                            <TableCell colSpan={7} className="py-10 text-center">
                                                <Loader2 className="mx-auto h-5 w-5 animate-spin text-muted-foreground" />
                                            </TableCell>
                                        </TableRow>
                                    ) : filteredOrders.length === 0 ? (
                                        <TableRow>
                                            <TableCell
                                                colSpan={7}
                                                className="py-10 text-center text-sm text-muted-foreground"
                                            >
                                                Belum ada transaksi PPOB yang sesuai.
                                            </TableCell>
                                        </TableRow>
                                    ) : (
                                        filteredOrders.map((o) => {
                                            const st = (o.digiflazz_status || 'Pending').toLowerCase();
                                            const isSuccess = st === 'sukses';
                                            const isFailed = st === 'gagal';
                                            return (
                                                <TableRow key={o.id}>
                                                    <TableCell>
                                                        <div className="font-mono text-xs font-medium">
                                                            {o.order_number}
                                                        </div>
                                                        <div className="text-xs text-muted-foreground">
                                                            {formatDateTime(o.created_at)}
                                                        </div>
                                                    </TableCell>
                                                    <TableCell>
                                                        <div className="font-medium">
                                                            {o.product_name}
                                                        </div>
                                                        <div className="text-xs text-muted-foreground">
                                                            {o.brand} · Modal {formatRp(o.seller_price)}
                                                        </div>
                                                    </TableCell>
                                                    <TableCell>
                                                        <div className="font-mono text-sm">
                                                            {o.customer_no}
                                                        </div>
                                                        {o.customer_name && (
                                                            <div className="text-xs text-muted-foreground">
                                                                {o.customer_name}
                                                            </div>
                                                        )}
                                                    </TableCell>
                                                    <TableCell>
                                                        <div className="font-semibold">
                                                            {formatRp(o.selling_price)}
                                                        </div>
                                                        <div className="text-xs text-emerald-600 dark:text-emerald-400">
                                                            +{formatRp(o.markup)} ({o.payment_method})
                                                        </div>
                                                    </TableCell>
                                                    <TableCell>
                                                        {isSuccess ? (
                                                            <Badge className="bg-emerald-500/15 text-emerald-700 dark:text-emerald-300">
                                                                <CheckCircle2 className="mr-1 h-3 w-3" />
                                                                Sukses
                                                            </Badge>
                                                        ) : isFailed ? (
                                                            <Badge variant="destructive">
                                                                <XCircle className="mr-1 h-3 w-3" />
                                                                Gagal
                                                            </Badge>
                                                        ) : (
                                                            <Badge variant="secondary">
                                                                <Clock className="mr-1 h-3 w-3" />
                                                                Pending
                                                            </Badge>
                                                        )}
                                                    </TableCell>
                                                    <TableCell>
                                                        {o.digiflazz_sn ? (
                                                            <div className="flex items-center gap-1.5">
                                                                <code className="max-w-[200px] truncate rounded bg-muted px-2 py-0.5 text-xs">
                                                                    {o.digiflazz_sn}
                                                                </code>
                                                                <Button
                                                                    size="icon"
                                                                    variant="ghost"
                                                                    className="h-7 w-7"
                                                                    onClick={() =>
                                                                        copyText(
                                                                            o.digiflazz_sn || '',
                                                                            'SN / Token',
                                                                        )
                                                                    }
                                                                >
                                                                    <Copy className="h-3.5 w-3.5" />
                                                                </Button>
                                                            </div>
                                                        ) : (
                                                            <span className="text-xs text-muted-foreground">
                                                                {o.digiflazz_message || '-'}
                                                            </span>
                                                        )}
                                                    </TableCell>
                                                    <TableCell className="text-right">
                                                        <div className="flex justify-end gap-1.5">
                                                            <Button
                                                                size="sm"
                                                                variant="ghost"
                                                                onClick={() => setReceiptOrder(o)}
                                                            >
                                                                <Receipt className="mr-1.5 h-3.5 w-3.5" />
                                                                Struk
                                                            </Button>
                                                            {!isSuccess && !isFailed && (
                                                                <Button
                                                                    size="sm"
                                                                    variant="outline"
                                                                    disabled={
                                                                        refreshingOrderId === o.id
                                                                    }
                                                                    onClick={() =>
                                                                        handleRefreshOrder(o.id)
                                                                    }
                                                                >
                                                                    {refreshingOrderId === o.id ? (
                                                                        <Loader2 className="mr-1.5 h-3.5 w-3.5 animate-spin" />
                                                                    ) : (
                                                                        <RefreshCw className="mr-1.5 h-3.5 w-3.5" />
                                                                    )}
                                                                    Cek Status
                                                                </Button>
                                                            )}
                                                        </div>
                                                    </TableCell>
                                                </TableRow>
                                            );
                                        })
                                    )}
                                </TableBody>
                            </Table>
                        </div>
                    </CardContent>
                </Card>
            )}

            {/* TAB 3: LEDGER */}
            {activeTab === 'ledger' && (
                <Card>
                    <CardContent className="p-0">
                        <div className="flex items-center justify-between border-b px-5 py-4">
                            <div>
                                <h2 className="font-semibold text-foreground">
                                    Mutasi Saldo Dompet PPOB
                                </h2>
                                <p className="text-xs text-muted-foreground">
                                    Catatan lengkap top-up, pemotongan transaksi, dan refund otomatis.
                                </p>
                            </div>
                            <Button
                                variant="outline"
                                size="sm"
                                onClick={loadLedgers}
                                disabled={loadingLedgers}
                            >
                                <RefreshCw
                                    className={cn(
                                        'mr-2 h-4 w-4',
                                        loadingLedgers && 'animate-spin',
                                    )}
                                />
                                Refresh
                            </Button>
                        </div>

                        <div className="overflow-x-auto">
                            <Table>
                                <TableHeader>
                                    <TableRow>
                                        <TableHead>Waktu</TableHead>
                                        <TableHead>Jenis</TableHead>
                                        <TableHead>Keterangan</TableHead>
                                        <TableHead>Nominal</TableHead>
                                        <TableHead>Saldo Akhir</TableHead>
                                        <TableHead>Status</TableHead>
                                        <TableHead className="text-right">Aksi</TableHead>
                                    </TableRow>
                                </TableHeader>
                                <TableBody>
                                    {loadingLedgers ? (
                                        <TableRow>
                                            <TableCell colSpan={7} className="py-10 text-center">
                                                <Loader2 className="mx-auto h-5 w-5 animate-spin text-muted-foreground" />
                                            </TableCell>
                                        </TableRow>
                                    ) : ledgers.length === 0 ? (
                                        <TableRow>
                                            <TableCell
                                                colSpan={7}
                                                className="py-10 text-center text-sm text-muted-foreground"
                                            >
                                                Belum ada mutasi saldo. Klik Isi Saldo untuk mulai berjualan PPOB.
                                            </TableCell>
                                        </TableRow>
                                    ) : (
                                        ledgers.map((l) => {
                                            const isIn = l.type === 'topup' || l.type === 'refund';
                                            return (
                                                <TableRow key={l.id}>
                                                    <TableCell className="text-xs text-muted-foreground">
                                                        {formatDateTime(l.created_at)}
                                                    </TableCell>
                                                    <TableCell>
                                                        <div className="inline-flex items-center gap-1.5 text-sm font-medium capitalize">
                                                            {l.type === 'topup' && (
                                                                <ArrowDownLeft className="h-4 w-4 text-emerald-600" />
                                                            )}
                                                            {l.type === 'debit' && (
                                                                <ArrowUpRight className="h-4 w-4 text-rose-600" />
                                                            )}
                                                            {l.type === 'refund' && (
                                                                <RotateCcw className="h-4 w-4 text-sky-600" />
                                                            )}
                                                            {l.type === 'topup'
                                                                ? 'Isi Saldo'
                                                                : l.type === 'debit'
                                                                  ? 'Pembelian'
                                                                  : l.type === 'refund'
                                                                    ? 'Refund'
                                                                    : 'Penyesuaian'}
                                                        </div>
                                                    </TableCell>
                                                    <TableCell>
                                                        <div className="text-sm">
                                                            {l.notes || l.reference_code}
                                                        </div>
                                                        <div className="font-mono text-[11px] text-muted-foreground">
                                                            {l.reference_code}
                                                        </div>
                                                    </TableCell>
                                                    <TableCell>
                                                        <span
                                                            className={cn(
                                                                'font-semibold',
                                                                isIn
                                                                    ? 'text-emerald-600 dark:text-emerald-400'
                                                                    : 'text-rose-600 dark:text-rose-400',
                                                            )}
                                                        >
                                                            {isIn ? '+' : '-'}
                                                            {formatRp(l.amount)}
                                                        </span>
                                                    </TableCell>
                                                    <TableCell className="font-medium">
                                                        {formatRp(l.balance_after)}
                                                    </TableCell>
                                                    <TableCell>
                                                        {l.status === 'completed' ? (
                                                            <Badge className="bg-emerald-500/15 text-emerald-700 dark:text-emerald-300">
                                                                Selesai
                                                            </Badge>
                                                        ) : l.status === 'failed' ? (
                                                            <Badge variant="destructive">
                                                                Gagal
                                                            </Badge>
                                                        ) : (
                                                            <Badge variant="secondary">
                                                                Menunggu Bayar
                                                            </Badge>
                                                        )}
                                                    </TableCell>
                                                    <TableCell className="text-right">
                                                        {l.type === 'topup' &&
                                                            l.status === 'pending' && (
                                                                <div className="flex justify-end gap-1.5">
                                                                    {l.payment_payload && (
                                                                        <Button
                                                                            size="sm"
                                                                            variant="ghost"
                                                                            onClick={() => {
                                                                                setActiveTopUp(l);
                                                                                setTopUpOpen(true);
                                                                            }}
                                                                        >
                                                                            <QrCode className="mr-1 h-3.5 w-3.5" />
                                                                            Bayar
                                                                        </Button>
                                                                    )}
                                                                    <Button
                                                                        size="sm"
                                                                        variant="outline"
                                                                        disabled={
                                                                            syncingLedgerId === l.id
                                                                        }
                                                                        onClick={() =>
                                                                            handleSyncTopUp(l.id)
                                                                        }
                                                                    >
                                                                        {syncingLedgerId === l.id ? (
                                                                            <Loader2 className="mr-1 h-3.5 w-3.5 animate-spin" />
                                                                        ) : (
                                                                            <RefreshCw className="mr-1 h-3.5 w-3.5" />
                                                                        )}
                                                                        Cek
                                                                    </Button>
                                                                </div>
                                                            )}
                                                    </TableCell>
                                                </TableRow>
                                            );
                                        })
                                    )}
                                </TableBody>
                            </Table>
                        </div>
                    </CardContent>
                </Card>
            )}

            {/* DIALOG: CONFIRM PURCHASE */}
            <Dialog
                open={!!selectedProduct}
                onOpenChange={(open) => !open && !purchasing && setSelectedProduct(null)}
            >
                <DialogContent className="sm:max-w-md">
                    <DialogHeader>
                        <DialogTitle>Konfirmasi Pembelian PPOB</DialogTitle>
                        <DialogDescription>
                            Pastikan nomor tujuan dan nominal sudah benar sebelum memproses.
                        </DialogDescription>
                    </DialogHeader>

                    {selectedProduct && (() => {
                        const activeBill =
                            billInquiry &&
                            billInquiry.buyer_sku_code === selectedProduct.buyer_sku_code
                                ? billInquiry
                                : null;
                        const modalCost = activeBill
                            ? activeBill.store_cost
                            : selectedProduct.seller_price;
                        const modalSelling = activeBill
                            ? activeBill.selling_price
                            : selectedProduct.selling_price;
                        const modalMarkup = activeBill
                            ? activeBill.markup
                            : selectedProduct.markup;

                        return (
                        <div className="space-y-4">
                            {/* Highlight Verifikasi Nomor Tujuan (Anti Salah Ketik) */}
                            <div className="rounded-xl border-2 border-primary/25 bg-primary/[0.04] p-3.5 text-center">
                                <div className="text-[11px] font-semibold tracking-wider text-muted-foreground uppercase">
                                    Periksa Nomor Tujuan
                                </div>
                                <div className="mt-1 font-mono text-xl font-extrabold tracking-wider text-foreground">
                                    {formatTargetPreview(
                                        customerNo,
                                        activeCategory?.numericOnly ?? true,
                                    )}
                                    {activeCategory?.hasZoneId && zoneId.trim() !== '' && (
                                        <span className="ml-1.5 text-sm font-semibold text-muted-foreground">
                                            (Server: {zoneId.trim()})
                                        </span>
                                    )}
                                </div>
                                {(activeBill?.customer_name ||
                                    plnInfo?.name ||
                                    targetValidation.detectedOperator) && (
                                    <div className="mt-1.5 inline-flex items-center gap-1.5 rounded-full bg-emerald-500/15 px-2.5 py-0.5 text-xs font-semibold text-emerald-700 dark:text-emerald-300">
                                        <CheckCircle2 className="h-3.5 w-3.5" />
                                        {activeBill?.customer_name
                                            ? `${activeBill.customer_name} (Terverifikasi)`
                                            : plnInfo?.name
                                              ? `${plnInfo.name}${plnInfo.segment_power ? ` · ${plnInfo.segment_power}` : ''}`
                                              : `Operator ${targetValidation.detectedOperator}`}
                                    </div>
                                )}

                                {isPlnCategory && !plnInfo && (
                                    <div className="mt-2.5 flex items-center justify-center gap-2">
                                        <Button
                                            type="button"
                                            size="sm"
                                            variant="outline"
                                            disabled={checkingPln}
                                            onClick={handleCheckPln}
                                            className="h-7 text-xs"
                                        >
                                            {checkingPln ? (
                                                <Loader2 className="mr-1.5 h-3 w-3 animate-spin" />
                                            ) : (
                                                <Zap className="mr-1.5 h-3 w-3 text-amber-500" />
                                            )}
                                            Cek Nama Pelanggan PLN Dulu
                                        </Button>
                                    </div>
                                )}
                            </div>

                            <div className="space-y-2.5 rounded-xl border bg-muted/40 p-4 text-sm">
                                <div className="flex justify-between gap-4">
                                    <span className="text-muted-foreground">Produk</span>
                                    <span className="text-right font-semibold">
                                        {selectedProduct.product_name}
                                    </span>
                                </div>
                                {activeBill?.period && (
                                    <div className="flex justify-between gap-4">
                                        <span className="text-muted-foreground">Periode</span>
                                        <span className="font-semibold">{activeBill.period}</span>
                                    </div>
                                )}
                                <Separator />
                                <div className="flex justify-between gap-4">
                                    <span className="text-muted-foreground">
                                        Modal (Potong Dompet)
                                    </span>
                                    <span className="font-medium">
                                        {formatRp(modalCost)}
                                    </span>
                                </div>
                                <div className="flex justify-between gap-4">
                                    <span className="text-muted-foreground">
                                        Harga Jual ke Pelanggan
                                    </span>
                                    <span className="text-base font-bold text-foreground">
                                        {formatRp(modalSelling)}
                                    </span>
                                </div>
                                <div className="flex justify-between gap-4">
                                    <span className="text-muted-foreground">Profit Toko</span>
                                    <span className="font-semibold text-emerald-600 dark:text-emerald-400">
                                        +{formatRp(modalMarkup)}
                                    </span>
                                </div>
                            </div>

                            {/* Payment Method received from customer */}
                            <div className="space-y-2">
                                <Label>Metode Pembayaran Pelanggan</Label>
                                <div className="grid grid-cols-3 gap-2">
                                    {(['Tunai', 'QRIS', 'Transfer'] as const).map((m) => (
                                        <button
                                            key={m}
                                            type="button"
                                            onClick={() => setPaymentMethod(m)}
                                            className={cn(
                                                'rounded-lg border py-2 text-sm font-medium transition',
                                                paymentMethod === m
                                                    ? 'border-primary bg-primary text-primary-foreground'
                                                    : 'bg-background hover:bg-muted',
                                            )}
                                        >
                                            {m}
                                        </button>
                                    ))}
                                </div>
                            </div>

                            {/* Checkbox Konfirmasi Anti Salah Nomor */}
                            <label className="flex cursor-pointer items-start gap-2.5 rounded-xl border border-amber-200/80 bg-amber-50/70 p-3 text-xs text-amber-950 transition hover:bg-amber-50 dark:border-amber-900/60 dark:bg-amber-950/30 dark:text-amber-200">
                                <input
                                    type="checkbox"
                                    checked={targetConfirmed}
                                    onChange={(e) => setTargetConfirmed(e.target.checked)}
                                    className="mt-0.5 h-4 w-4 rounded border-amber-400 accent-primary"
                                />
                                <span>
                                    Saya sudah memastikan nomor tujuan{' '}
                                    <strong className="font-mono">
                                        {formatTargetPreview(
                                            customerNo,
                                            activeCategory?.numericOnly ?? true,
                                        )}
                                    </strong>{' '}
                                    sudah benar. Transaksi PPOB yang sukses tidak dapat dibatalkan.
                                </span>
                            </label>

                            {wallet.wallet_balance < modalCost && (
                                <div className="flex items-center justify-between gap-3 rounded-lg border border-rose-200 bg-rose-50 px-3 py-2.5 text-xs text-rose-800 dark:border-rose-900 dark:bg-rose-950/40 dark:text-rose-200">
                                    <span>
                                        Saldo dompet tidak cukup ({formatRp(wallet.wallet_balance)}).
                                    </span>
                                    <Button
                                        size="sm"
                                        variant="destructive"
                                        onClick={() => {
                                            setSelectedProduct(null);
                                            setActiveTopUp(null);
                                            setTopUpOpen(true);
                                        }}
                                    >
                                        Isi Saldo
                                    </Button>
                                </div>
                            )}
                        </div>
                        );
                    })()}

                    <DialogFooter className="gap-2 sm:gap-0">
                        <Button
                            variant="outline"
                            onClick={() => setSelectedProduct(null)}
                            disabled={purchasing}
                        >
                            Batal
                        </Button>
                        <Button
                            onClick={handleConfirmPurchase}
                            disabled={
                                purchasing ||
                                !selectedProduct ||
                                !targetConfirmed ||
                                !targetValidation.valid ||
                                wallet.wallet_balance <
                                    (billInquiry &&
                                    billInquiry.buyer_sku_code === selectedProduct.buyer_sku_code
                                        ? billInquiry.store_cost
                                        : selectedProduct.seller_price)
                            }
                        >
                            {purchasing && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}
                            Proses Pembelian
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* DIALOG: RECEIPT / SN */}
            <Dialog open={!!receiptOrder} onOpenChange={(open) => !open && setReceiptOrder(null)}>
                <DialogContent className="sm:max-w-md">
                    <DialogHeader>
                        <DialogTitle className="flex items-center gap-2">
                            <CheckCircle2 className="h-5 w-5 text-emerald-600" />
                            Struk Transaksi PPOB
                        </DialogTitle>
                        <DialogDescription>
                            Status: <strong>{receiptOrder?.digiflazz_status}</strong>
                        </DialogDescription>
                    </DialogHeader>

                    {receiptOrder && (
                        <div className="space-y-3 text-sm">
                            <div className="space-y-2 rounded-xl border bg-muted/40 p-4">
                                <div className="flex justify-between">
                                    <span className="text-muted-foreground">Invoice</span>
                                    <span className="font-mono font-medium">
                                        {receiptOrder.order_number}
                                    </span>
                                </div>
                                <div className="flex justify-between">
                                    <span className="text-muted-foreground">Produk</span>
                                    <span className="font-medium">{receiptOrder.product_name}</span>
                                </div>
                                <div className="flex justify-between">
                                    <span className="text-muted-foreground">Tujuan</span>
                                    <span className="font-mono font-semibold">
                                        {receiptOrder.customer_no}
                                    </span>
                                </div>
                                {receiptOrder.customer_name && (
                                    <div className="flex justify-between">
                                        <span className="text-muted-foreground">Nama</span>
                                        <span className="font-medium">
                                            {receiptOrder.customer_name}
                                        </span>
                                    </div>
                                )}
                                <div className="flex justify-between">
                                    <span className="text-muted-foreground">Total Bayar</span>
                                    <span className="font-bold">
                                        {formatRp(receiptOrder.selling_price)}
                                    </span>
                                </div>
                            </div>

                            {receiptOrder.digiflazz_sn && (
                                <div className="space-y-1.5 rounded-xl border border-emerald-200 bg-emerald-50 p-3 dark:border-emerald-800 dark:bg-emerald-950/40">
                                    <div className="text-xs font-medium text-emerald-800 dark:text-emerald-200">
                                        Kode Token / Voucher / Serial Number
                                    </div>
                                    <div className="flex items-center justify-between gap-2">
                                        <code className="break-all font-mono text-sm font-bold text-emerald-950 dark:text-emerald-100">
                                            {receiptOrder.digiflazz_sn}
                                        </code>
                                        <Button
                                            size="sm"
                                            variant="secondary"
                                            onClick={() =>
                                                copyText(
                                                    receiptOrder.digiflazz_sn || '',
                                                    'SN / Token',
                                                )
                                            }
                                        >
                                            <Copy className="mr-1.5 h-3.5 w-3.5" />
                                            Salin
                                        </Button>
                                    </div>
                                </div>
                            )}
                        </div>
                    )}

                    <DialogFooter className="gap-2 sm:gap-0">
                        {receiptOrder && (
                            <Button
                                variant="outline"
                                onClick={() => printReceipt(receiptOrder)}
                            >
                                <Printer className="mr-2 h-4 w-4" />
                                Cetak / Simpan PDF
                            </Button>
                        )}
                        <Button onClick={() => setReceiptOrder(null)}>Tutup</Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* DIALOG: TOP-UP MIDTRANS */}
            <Dialog open={topUpOpen} onOpenChange={setTopUpOpen}>
                <DialogContent className="sm:max-w-md">
                    <DialogHeader>
                        <DialogTitle>
                            {activeTopUp ? 'Instruksi Pembayaran Top-Up' : 'Isi Saldo Dompet PPOB'}
                        </DialogTitle>
                        <DialogDescription>
                            {activeTopUp
                                ? 'Selesaikan pembayaran lalu klik Cek Status untuk memperbarui saldo otomatis.'
                                : 'Saldo masuk otomatis setelah pembayaran QRIS atau Virtual Account berhasil.'}
                        </DialogDescription>
                    </DialogHeader>

                    {!activeTopUp ? (
                        <div className="space-y-4">
                            <div className="space-y-2">
                                <Label>Pilih Nominal</Label>
                                <div className="grid grid-cols-3 gap-2">
                                    {TOPUP_PRESETS.map((amt) => (
                                        <button
                                            key={amt}
                                            type="button"
                                            onClick={() => setTopUpAmount(amt)}
                                            className={cn(
                                                'rounded-lg border px-2 py-2 text-xs font-semibold transition',
                                                topUpAmount === amt
                                                    ? 'border-primary bg-primary text-primary-foreground'
                                                    : 'bg-background hover:bg-muted',
                                            )}
                                        >
                                            {formatRp(amt)}
                                        </button>
                                    ))}
                                </div>
                                <Input
                                    type="number"
                                    min={10000}
                                    max={50000000}
                                    step={5000}
                                    value={topUpAmount}
                                    onChange={(e) =>
                                        setTopUpAmount(parseInt(e.target.value || '0', 10))
                                    }
                                    placeholder="Nominal lain (min. Rp 10.000)"
                                />
                            </div>

                            <div className="space-y-2">
                                <Label>Metode Pembayaran</Label>
                                <div className="space-y-1.5">
                                    {TOPUP_CHANNELS.map((ch) => (
                                        <button
                                            key={ch.id}
                                            type="button"
                                            onClick={() => setTopUpChannel(ch.id)}
                                            className={cn(
                                                'flex w-full items-center justify-between rounded-lg border px-3 py-2.5 text-left transition',
                                                topUpChannel === ch.id
                                                    ? 'border-primary bg-primary/5'
                                                    : 'bg-background hover:bg-muted/50',
                                            )}
                                        >
                                            <div>
                                                <div className="text-sm font-semibold">
                                                    {ch.label}
                                                </div>
                                                <div className="text-xs text-muted-foreground">
                                                    {ch.desc}
                                                </div>
                                            </div>
                                            <div
                                                className={cn(
                                                    'h-4 w-4 rounded-full border-2',
                                                    topUpChannel === ch.id
                                                        ? 'border-primary bg-primary'
                                                        : 'border-muted-foreground/40',
                                                )}
                                            />
                                        </button>
                                    ))}
                                </div>
                            </div>

                            <DialogFooter>
                                <Button
                                    variant="outline"
                                    onClick={() => setTopUpOpen(false)}
                                    disabled={creatingTopUp}
                                >
                                    Batal
                                </Button>
                                <Button onClick={handleCreateTopUp} disabled={creatingTopUp}>
                                    {creatingTopUp && (
                                        <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                                    )}
                                    Buat Tagihan ({formatRp(topUpAmount)})
                                </Button>
                            </DialogFooter>
                        </div>
                    ) : (
                        <div className="space-y-4">
                            <div className="rounded-xl border bg-muted/40 p-4 text-center">
                                <div className="text-xs text-muted-foreground">Total Transfer</div>
                                <div className="mt-1 text-2xl font-bold">
                                    {formatRp(activeTopUp.amount)}
                                </div>
                                <div className="mt-1 font-mono text-xs text-muted-foreground">
                                    {activeTopUp.midtrans_order_id || activeTopUp.reference_code}
                                </div>
                            </div>

                            {activeTopUp.payment_payload?.redirect_url && (
                                <div className="space-y-2.5 rounded-xl border border-indigo-200 bg-indigo-50/70 p-4 text-center dark:border-indigo-900 dark:bg-indigo-950/30">
                                    <p className="text-xs text-muted-foreground">
                                        Klik tombol di bawah untuk menyelesaikan pembayaran via Midtrans (QRIS / GoPay / Virtual Account).
                                    </p>
                                    <a
                                        href={activeTopUp.payment_payload.redirect_url}
                                        target="_blank"
                                        rel="noopener noreferrer"
                                        className="inline-flex w-full items-center justify-center rounded-lg bg-indigo-600 px-4 py-2.5 text-sm font-semibold text-white transition hover:bg-indigo-700"
                                    >
                                        Buka Halaman Pembayaran Midtrans
                                    </a>
                                    <Button
                                        size="sm"
                                        variant="ghost"
                                        className="w-full text-xs"
                                        onClick={() =>
                                            copyText(
                                                activeTopUp.payment_payload?.redirect_url || '',
                                                'Link Pembayaran',
                                            )
                                        }
                                    >
                                        <Copy className="mr-1.5 h-3.5 w-3.5" />
                                        Salin Link Pembayaran
                                    </Button>
                                </div>
                            )}

                            {activeTopUp.payment_payload?.qr_url && (
                                <div className="flex flex-col items-center gap-2">
                                    <img
                                        src={activeTopUp.payment_payload.qr_url}
                                        alt="QRIS Top-Up"
                                        className="h-52 w-52 rounded-xl border bg-white p-2 object-contain"
                                    />
                                    <span className="text-xs text-muted-foreground">
                                        Scan QRIS di atas menggunakan aplikasi bank atau e-wallet Anda
                                    </span>
                                </div>
                            )}

                            {activeTopUp.payment_payload?.va_number && (
                                <div className="space-y-1.5 rounded-xl border p-4">
                                    <div className="text-xs text-muted-foreground">
                                        Nomor Virtual Account (
                                        {(activeTopUp.payment_payload.bank || '').toUpperCase()})
                                    </div>
                                    <div className="flex items-center justify-between gap-2">
                                        <span className="font-mono text-lg font-bold tracking-wider">
                                            {activeTopUp.payment_payload.va_number}
                                        </span>
                                        <Button
                                            size="sm"
                                            variant="secondary"
                                            onClick={() =>
                                                copyText(
                                                    activeTopUp.payment_payload?.va_number || '',
                                                    'Nomor VA',
                                                )
                                            }
                                        >
                                            <Copy className="mr-1.5 h-3.5 w-3.5" />
                                            Salin
                                        </Button>
                                    </div>
                                </div>
                            )}

                            {activeTopUp.payment_payload?.bill_key && (
                                <div className="space-y-2 rounded-xl border p-4 text-sm">
                                    <div className="flex justify-between">
                                        <span className="text-muted-foreground">
                                            Kode Perusahaan (Biller)
                                        </span>
                                        <span className="font-mono font-bold">
                                            {activeTopUp.payment_payload.biller_code}
                                        </span>
                                    </div>
                                    <div className="flex items-center justify-between">
                                        <span className="text-muted-foreground">Kode Bayar</span>
                                        <div className="flex items-center gap-2">
                                            <span className="font-mono font-bold">
                                                {activeTopUp.payment_payload.bill_key}
                                            </span>
                                            <Button
                                                size="sm"
                                                variant="secondary"
                                                onClick={() =>
                                                    copyText(
                                                        activeTopUp.payment_payload?.bill_key || '',
                                                        'Bill Key',
                                                    )
                                                }
                                            >
                                                Salin
                                            </Button>
                                        </div>
                                    </div>
                                </div>
                            )}

                            {activeTopUp.status === 'completed' && (
                                <div className="flex items-center justify-center gap-2 rounded-lg bg-emerald-500/15 p-3 text-sm font-medium text-emerald-700 dark:text-emerald-300">
                                    <CheckCircle2 className="h-4 w-4" />
                                    Pembayaran berhasil! Saldo sudah bertambah.
                                </div>
                            )}

                            <DialogFooter className="gap-2 sm:gap-0">
                                <Button variant="outline" onClick={() => setTopUpOpen(false)}>
                                    Tutup
                                </Button>
                                {activeTopUp.status !== 'completed' && (
                                    <Button
                                        onClick={() => handleSyncTopUp(activeTopUp.id)}
                                        disabled={syncingLedgerId === activeTopUp.id}
                                    >
                                        {syncingLedgerId === activeTopUp.id && (
                                            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                                        )}
                                        Saya Sudah Bayar · Cek Status
                                    </Button>
                                )}
                            </DialogFooter>
                        </div>
                    )}
                </DialogContent>
            </Dialog>

            {/* DIALOG: MARGIN SETTINGS */}
            <Dialog open={marginOpen} onOpenChange={setMarginOpen}>
                <DialogContent className="sm:max-w-sm">
                    <DialogHeader>
                        <DialogTitle>Atur Margin Keuntungan Toko</DialogTitle>
                        <DialogDescription>
                            Nominal ini otomatis ditambahkan ke harga jual setiap produk PPOB.
                        </DialogDescription>
                    </DialogHeader>

                    <div className="space-y-4">
                        <div className="space-y-1.5">
                            <Label htmlFor="ppob-margin-input">Margin Toko (Rp / transaksi)</Label>
                            <Input
                                id="ppob-margin-input"
                                type="number"
                                min={0}
                                max={500000}
                                step={100}
                                value={marginDraft}
                                onChange={(e) => setMarginDraft(e.target.value)}
                            />
                        </div>

                        <div className="space-y-1.5">
                            <Label>Pembulatan Harga Jual (Ke Atas)</Label>
                            <div className="grid grid-cols-3 gap-2">
                                {[
                                    { value: 500, label: 'Rp 500' },
                                    { value: 1000, label: 'Rp 1.000' },
                                    { value: 0, label: 'Tanpa' },
                                ].map((opt) => (
                                    <button
                                        key={opt.value}
                                        type="button"
                                        onClick={() => setRoundStepDraft(opt.value)}
                                        className={cn(
                                            'rounded-lg border py-2 text-xs font-semibold transition',
                                            roundStepDraft === opt.value
                                                ? 'border-primary bg-primary text-primary-foreground'
                                                : 'bg-background hover:bg-muted',
                                        )}
                                    >
                                        {opt.label}
                                    </button>
                                ))}
                            </div>
                        </div>

                        <p className="text-xs text-muted-foreground">
                            Contoh: Modal Rp 52.250 + Margin Rp 1.500 = Rp 53.750 → otomatis dibulatkan menjadi{' '}
                            <strong>
                                {roundStepDraft === 1000
                                    ? 'Rp 54.000'
                                    : roundStepDraft === 500
                                      ? 'Rp 54.000'
                                      : 'Rp 53.750'}
                            </strong>{' '}
                            (selisih pembulatan masuk sebagai tambahan profit toko).
                        </p>
                    </div>

                    <DialogFooter>
                        <Button
                            variant="outline"
                            onClick={() => setMarginOpen(false)}
                            disabled={savingMargin}
                        >
                            Batal
                        </Button>
                        <Button onClick={handleSaveMargin} disabled={savingMargin}>
                            {savingMargin && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}
                            Simpan Margin
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>
        </div>
    );
}

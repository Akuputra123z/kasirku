'use client';

import { Head, Link, usePage } from '@inertiajs/react';
import {
    ArrowRight,
    ArrowUpRight,
    Check,
    Menu,
    MessageCircle,
    ScanBarcode,
    WifiOff,
    X,
} from 'lucide-react';
import { useState } from 'react';

interface PricingConfig {
    monthly: number;
    yearly: number;
    trial_days: number;
    limit_products: number;
    limit_staff: number;
}

interface LandingProps {
    stores?: unknown[];
    featuredProducts?: unknown[];
    flashSale?: unknown;
    filters?: { search: string | null };
    pricing?: PricingConfig;
}

const PPOB_SERVICES = [
    { label: 'Pulsa', icon: '/images/landing/ppob/pulsa.png' },
    { label: 'Paket Data', icon: '/images/landing/ppob/paket-data.png' },
    { label: 'Listrik PLN', icon: '/images/landing/ppob/listrik-pln.png' },
    { label: 'E-Wallet', icon: '/images/landing/ppob/uang-elektronik.png' },
    { label: 'Air PDAM', icon: '/images/landing/ppob/air-pdam.png' },
    { label: 'BPJS', icon: '/images/landing/ppob/bpjs.png' },
    { label: 'Voucher', icon: '/images/landing/ppob/voucher.png' },
    { label: 'Game', icon: '/images/landing/ppob/game.png' },
];

const EXTRA_CAPABILITIES = [
    {
        title: 'Multi-Karyawan & Shift',
        desc: 'Pisahkan akses pemilik dan kasir. Setiap buka dan tutup shift tercatat otomatis lengkap dengan selisih kas.',
    },
    {
        title: 'Promo & Voucher Kasir',
        desc: 'Buat kode promo nominal atau persentase yang langsung bisa dipilih kasir saat checkout.',
    },
    {
        title: 'Peringatan Stok Menipis',
        desc: 'Barang yang hampir habis langsung ditandai di halaman utama sebelum kehabisan saat ramai.',
    },
    {
        title: 'Laporan Real-Time',
        desc: 'Pantau omzet harian, rincian metode bayar, dan barang paling laris dari HP meski sedang di luar toko.',
    },
];

const FAQS = [
    {
        q: 'Apakah harus beli mesin kasir khusus untuk memakai MejaKas?',
        a: 'Tidak. MejaKas berjalan di HP Android, iPhone, maupun browser laptop yang sudah kamu punya. Scan barcode langsung memakai kamera HP, dan struk bisa dicetak lewat printer thermal Bluetooth atau dikirim digital.',
    },
    {
        q: 'Bagaimana kalau sinyal di toko tiba-tiba mati saat ada pembeli?',
        a: 'Mode Offline Kasir langsung mengambil alih. Transaksi tetap bisa diproses, stok berkurang otomatis di perangkat, dan seluruh antrean transaksi otomatis terkirim ke server begitu internet kembali menyala.',
    },
    {
        q: 'Bagaimana cara kerja fitur Kasbon & Tagih WhatsApp?',
        a: 'Saat checkout, pilih metode Catat sebagai Kasbon lalu pilih nama pelanggan. Total piutang langsung terakumulasi di halaman Home, dan kamu bisa mengirim pesan pengingat tagihan ke WhatsApp pelanggan dalam satu ketukan.',
    },
    {
        q: 'Bagaimana skema keuntungan dari layanan PPOB?',
        a: 'Kamu bebas menentukan margin sendiri (misalnya Rp 1.500 atau Rp 2.000) serta pembulatan harga otomatis Rp 500 atau Rp 1.000. Saldo dompet PPOB dapat diisi instan melalui QRIS maupun Virtual Account.',
    },
    {
        q: 'Apakah bisa mencoba gratis dulu sebelum berlangganan?',
        a: 'Bisa. Setiap toko baru langsung mendapatkan masa uji coba gratis selama 14 hari tanpa perlu memasukkan kartu kredit.',
    },
];

function formatRupiah(amount: number): string {
    return new Intl.NumberFormat('id-ID', {
        style: 'currency',
        currency: 'IDR',
        maximumFractionDigits: 0,
    }).format(amount);
}

export default function MejakasLanding({ pricing }: LandingProps) {
    const { auth } = usePage().props as {
        auth?: { user?: { name?: string } | null };
    };
    const isLoggedIn = Boolean(auth?.user);

    const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
    const [billingCycle, setBillingCycle] = useState<'monthly' | 'yearly'>(
        'yearly',
    );
    const [ppobMargin, setPpobMargin] = useState<number>(2000);
    const [ppobDailyTrx, setPpobDailyTrx] = useState<number>(20);

    const monthlyPrice = pricing?.monthly ?? 50000;
    const yearlyPrice = pricing?.yearly ?? 500000;
    const trialDays = pricing?.trial_days ?? 14;
    const limitProducts = pricing?.limit_products ?? 1300;
    const limitStaff = pricing?.limit_staff ?? 2;
    const yearlySavings = Math.max(0, monthlyPrice * 12 - yearlyPrice);

    const estimatedPpobMonthly = ppobMargin * ppobDailyTrx * 30;

    return (
        <>
            <Head title="MejaKas — Aplikasi Kasir UMKM, Mode Offline, Kasbon WA & PPOB" />

            <div className="min-h-screen bg-[#FAF9F6] text-[#131A38] antialiased selection:bg-[#F4B942]/35 selection:text-[#131A38]">
                {/* Clean Editorial Header */}
                <header className="sticky top-0 z-40 border-b border-[#E7E4DC] bg-[#FAF9F6]/90 backdrop-blur-md">
                    <div className="mx-auto flex h-16 max-w-6xl items-center justify-between px-4 sm:px-6 lg:px-8">
                        <Link
                            href="/"
                            className="flex items-center gap-2.5 focus:outline-none"
                        >
                            <img
                                src="/mejakas-terang.png"
                                alt="MejaKas"
                                width={32}
                                height={32}
                                className="h-8 w-8 rounded-lg object-contain"
                            />
                            <span className="text-[17px] font-extrabold tracking-tight text-[#131A38]">
                                MejaKas
                            </span>
                        </Link>

                        <nav
                            aria-label="Navigasi utama"
                            className="hidden items-center gap-8 text-[13.5px] font-semibold text-[#555B70] md:flex"
                        >
                            <a
                                href="#kasir"
                                className="transition-colors hover:text-[#131A38]"
                            >
                                Fitur Kasir
                            </a>
                            <a
                                href="#ppob"
                                className="transition-colors hover:text-[#131A38]"
                            >
                                PPOB
                            </a>
                            <a
                                href="#harga"
                                className="transition-colors hover:text-[#131A38]"
                            >
                                Harga
                            </a>
                            <a
                                href="#faq"
                                className="transition-colors hover:text-[#131A38]"
                            >
                                FAQ
                            </a>
                            <Link
                                href="/stores"
                                className="inline-flex items-center gap-1 transition-colors hover:text-[#131A38]"
                            >
                                Marketplace
                                <ArrowUpRight className="h-3.5 w-3.5 opacity-60" />
                            </Link>
                        </nav>

                        <div className="hidden items-center gap-2.5 md:flex">
                            {isLoggedIn ? (
                                <Link
                                    href="/dashboard"
                                    className="inline-flex items-center gap-1.5 rounded-lg bg-[#131A38] px-4 py-2 text-[13.5px] font-bold text-white transition hover:bg-[#1E2852]"
                                >
                                    Buka Dashboard
                                    <ArrowRight className="h-3.5 w-3.5 text-[#F4B942]" />
                                </Link>
                            ) : (
                                <>
                                    <Link
                                        href="/login"
                                        className="rounded-lg px-3.5 py-2 text-[13.5px] font-semibold text-[#131A38] transition hover:bg-[#EFECE4]"
                                    >
                                        Masuk
                                    </Link>
                                    <Link
                                        href="/register"
                                        className="inline-flex items-center gap-1.5 rounded-lg bg-[#131A38] px-4 py-2 text-[13.5px] font-bold text-white transition hover:bg-[#1E2852]"
                                    >
                                        Buka Toko Gratis
                                    </Link>
                                </>
                            )}
                        </div>

                        <button
                            type="button"
                            onClick={() => setMobileMenuOpen((v) => !v)}
                            aria-label="Menu navigasi"
                            aria-expanded={mobileMenuOpen}
                            className="inline-flex h-9 w-9 items-center justify-center rounded-lg border border-[#DDD9CE] text-[#131A38] md:hidden"
                        >
                            {mobileMenuOpen ? (
                                <X className="h-4 w-4" />
                            ) : (
                                <Menu className="h-4 w-4" />
                            )}
                        </button>
                    </div>

                    {mobileMenuOpen && (
                        <div className="border-t border-[#E7E4DC] bg-[#FAF9F6] px-4 pt-3 pb-5 md:hidden">
                            <nav className="flex flex-col gap-1 text-sm font-semibold text-[#3C4257]">
                                {[
                                    ['#kasir', 'Fitur Kasir'],
                                    ['#ppob', 'Layanan PPOB'],
                                    ['#harga', 'Harga'],
                                    ['#faq', 'FAQ'],
                                ].map(([href, label]) => (
                                    <a
                                        key={href}
                                        href={href}
                                        onClick={() => setMobileMenuOpen(false)}
                                        className="rounded-lg px-3 py-2.5 hover:bg-[#EFECE4]"
                                    >
                                        {label}
                                    </a>
                                ))}
                                <Link
                                    href="/stores"
                                    className="rounded-lg px-3 py-2.5 hover:bg-[#EFECE4]"
                                >
                                    Marketplace UMKM
                                </Link>
                            </nav>
                            <div className="mt-4 grid grid-cols-2 gap-2.5">
                                {isLoggedIn ? (
                                    <Link
                                        href="/dashboard"
                                        className="col-span-2 inline-flex items-center justify-center gap-2 rounded-lg bg-[#131A38] px-4 py-2.5 text-sm font-bold text-white"
                                    >
                                        Buka Dashboard
                                    </Link>
                                ) : (
                                    <>
                                        <Link
                                            href="/login"
                                            className="inline-flex items-center justify-center rounded-lg border border-[#D4CFC3] bg-white px-4 py-2.5 text-sm font-bold text-[#131A38]"
                                        >
                                            Masuk
                                        </Link>
                                        <Link
                                            href="/register"
                                            className="inline-flex items-center justify-center rounded-lg bg-[#131A38] px-4 py-2.5 text-sm font-bold text-white"
                                        >
                                            Daftar Gratis
                                        </Link>
                                    </>
                                )}
                            </div>
                        </div>
                    )}
                </header>

                <main>
                    {/* Editorial Asymmetric Hero */}
                    <section className="border-b border-[#E7E4DC]">
                        <div className="mx-auto grid max-w-6xl items-center gap-12 px-4 py-14 sm:px-6 sm:py-20 lg:grid-cols-12 lg:gap-10 lg:px-8 lg:py-24">
                            {/* Left Column: Crisp Typography */}
                            <div className="lg:col-span-6">
                                <p className="font-mono text-[11px] font-semibold tracking-[0.14em] text-[#7A6B4F] uppercase">
                                    MEJAKAS POS · ANDROID, IOS & WEB
                                </p>

                                <h1 className="mt-4 text-[2.25rem] leading-[1.08] font-extrabold tracking-[-0.035em] text-[#131A38] sm:text-5xl lg:text-[3.35rem]">
                                    Kasir rapi untuk toko yang terus jalan.
                                </h1>

                                <p className="mt-5 max-w-lg text-[15.5px] leading-[1.65] text-[#4C5267] sm:text-[17px]">
                                    Catat penjualan walau internet mati, pantau
                                    kasbon lalu tagih lewat WhatsApp, dan layani
                                    pembayaran PPOB dari satu layar—cukup pakai
                                    HP yang sudah ada di meja kasir.
                                </p>

                                <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
                                    <Link
                                        href={
                                            isLoggedIn
                                                ? '/dashboard'
                                                : '/register'
                                        }
                                        className="inline-flex items-center justify-center gap-2 rounded-xl bg-[#131A38] px-6 py-3.5 text-sm font-bold text-white transition hover:bg-[#1E2852]"
                                    >
                                        {isLoggedIn
                                            ? 'Masuk ke Dashboard'
                                            : `Mulai Gratis ${trialDays} Hari`}
                                        <ArrowRight className="h-4 w-4 text-[#F4B942]" />
                                    </Link>
                                    <Link
                                        href="/login"
                                        className="inline-flex items-center justify-center rounded-xl border border-[#D7D2C6] bg-white px-5 py-3.5 text-sm font-bold text-[#131A38] transition hover:border-[#131A38]/40 hover:bg-[#F3F1EB]"
                                    >
                                        Sudah punya akun? Masuk
                                    </Link>
                                </div>

                                {/* Grounded Key Facts */}
                                <dl className="mt-10 grid grid-cols-3 gap-4 border-t border-[#E7E4DC] pt-6">
                                    <div>
                                        <dt className="text-[11px] font-medium text-[#6C7286]">
                                            Mode Offline
                                        </dt>
                                        <dd className="mt-1 text-sm font-extrabold text-[#131A38] sm:text-base">
                                            Auto-Sync
                                        </dd>
                                    </div>
                                    <div>
                                        <dt className="text-[11px] font-medium text-[#6C7286]">
                                            Katalog Starter
                                        </dt>
                                        <dd className="mt-1 text-sm font-extrabold text-[#131A38] tabular-nums sm:text-base">
                                            {limitProducts.toLocaleString(
                                                'id-ID',
                                            )}{' '}
                                            produk
                                        </dd>
                                    </div>
                                    <div>
                                        <dt className="text-[11px] font-medium text-[#6C7286]">
                                            Paket Pro
                                        </dt>
                                        <dd className="mt-1 text-sm font-extrabold text-[#131A38] tabular-nums sm:text-base">
                                            {formatRupiah(monthlyPrice)}/bln
                                        </dd>
                                    </div>
                                </dl>
                            </div>

                            {/* Right Column: Authentic MejaKas Mobile Home Mockup */}
                            <div className="lg:col-span-6">
                                <div className="relative mx-auto max-w-[440px]">
                                    {/* Subtle architectural framing card */}
                                    <div className="rounded-[28px] border border-[#E3DFD5] bg-white p-4 shadow-[0_24px_60px_-24px_rgba(19,26,56,0.18)] sm:p-5">
                                        {/* App Top Bar */}
                                        <div className="mb-3.5 flex items-center justify-between px-1">
                                            <div>
                                                <div className="text-[11px] font-semibold text-[#7A8094]">
                                                    Toko Sumber Rejeki
                                                </div>
                                                <div className="text-sm font-extrabold text-[#131A38]">
                                                    Ringkasan Hari Ini
                                                </div>
                                            </div>
                                            <span className="inline-flex items-center gap-1.5 rounded-full bg-emerald-50 px-2.5 py-1 text-[11px] font-bold text-emerald-700">
                                                <span className="h-1.5 w-1.5 rounded-full bg-emerald-500" />
                                                Sinkron Aktif
                                            </span>
                                        </div>

                                        {/* Exact Mobile Home Navy Omzet Card */}
                                        <div className="relative overflow-hidden rounded-2xl bg-[#131A38] p-5 text-white">
                                            <div className="relative z-10 max-w-[63%]">
                                                <div className="text-[10px] font-bold tracking-wider text-white/65 uppercase">
                                                    OMZET HARI INI • RABU
                                                </div>
                                                <div className="mt-1.5 text-2xl font-extrabold tracking-tight text-white tabular-nums sm:text-[1.75rem]">
                                                    Rp 4.850.000
                                                </div>
                                                <div className="mt-2 h-[3px] w-10 rounded-full bg-[#F4B942]" />
                                                <div className="mt-3 flex flex-wrap gap-1.5">
                                                    <span className="rounded-full bg-white/10 px-2.5 py-0.5 text-[10.5px] font-semibold text-white/90">
                                                        Tunai • Rp 3,12 jt
                                                    </span>
                                                    <span className="rounded-full bg-white/10 px-2.5 py-0.5 text-[10.5px] font-semibold text-white/90">
                                                        QRIS • Rp 1,73 jt
                                                    </span>
                                                </div>
                                            </div>

                                            <img
                                                src="/images/landing/capybara-omzet.jpeg"
                                                alt="Maskot Capybara MejaKas"
                                                fetchPriority="high"
                                                width={180}
                                                height={180}
                                                className="pointer-events-none absolute right-0 bottom-14 h-32 w-32 object-contain select-none sm:h-36 sm:w-36"
                                            />

                                            <div className="relative z-10 mt-5 grid grid-cols-3 divide-x divide-white/15 border-t border-white/15 pt-3.5">
                                                <div className="pr-2.5">
                                                    <div className="text-[10px] text-white/60">
                                                        Transaksi
                                                    </div>
                                                    <div className="text-sm font-extrabold tabular-nums">
                                                        128
                                                    </div>
                                                </div>
                                                <div className="px-2.5">
                                                    <div className="text-[10px] text-white/60">
                                                        Produk Aktif
                                                    </div>
                                                    <div className="text-sm font-extrabold tabular-nums">
                                                        462
                                                    </div>
                                                </div>
                                                <div className="pl-2.5">
                                                    <div className="text-[10px] text-white/60">
                                                        Stok Menipis
                                                    </div>
                                                    <div className="text-sm font-extrabold text-[#F4B942] tabular-nums">
                                                        6
                                                    </div>
                                                </div>
                                            </div>
                                        </div>

                                        {/* Mini Piutang Kasbon Row matching Mobile Home */}
                                        <div className="mt-3 flex items-center justify-between rounded-xl border border-[#EFECE4] bg-[#FAF9F6] px-4 py-3">
                                            <div>
                                                <div className="text-[11px] font-semibold text-[#6C7286]">
                                                    Piutang / Kasbon Aktif
                                                </div>
                                                <div className="text-sm font-extrabold text-[#131A38] tabular-nums">
                                                    Rp 640.000{' '}
                                                    <span className="font-medium text-[#6C7286]">
                                                        · 4 pelanggan
                                                    </span>
                                                </div>
                                            </div>
                                            <span className="inline-flex items-center gap-1 rounded-lg bg-[#E7F7EE] px-2.5 py-1.5 text-[11px] font-bold text-[#146C43]">
                                                <MessageCircle className="h-3.5 w-3.5" />
                                                Tagih WA
                                            </span>
                                        </div>

                                        {/* Mini Action Row */}
                                        <div className="mt-3 grid grid-cols-2 gap-2.5">
                                            <div className="flex items-center justify-center gap-2 rounded-xl bg-[#F4B942] px-3 py-2.5 text-xs font-extrabold text-[#131A38]">
                                                <ScanBarcode className="h-4 w-4" />
                                                Buka Kasir
                                            </div>
                                            <div className="flex items-center justify-center gap-2 rounded-xl border border-[#E3DFD5] bg-white px-3 py-2.5 text-xs font-bold text-[#131A38]">
                                                Pulsa & PPOB
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* Feature Pillar 1: Kasir Cepat & Mode Offline */}
                    <section
                        id="kasir"
                        className="mx-auto max-w-6xl px-4 py-16 sm:px-6 sm:py-24 lg:px-8"
                    >
                        <div className="grid items-center gap-10 lg:grid-cols-12 lg:gap-14">
                            <div className="lg:col-span-5">
                                <p className="font-mono text-[11px] font-semibold tracking-[0.14em] text-[#7A6B4F] uppercase">
                                    01 · KASIR & MODE OFFLINE
                                </p>
                                <h2 className="mt-3 text-2xl leading-tight font-extrabold tracking-[-0.025em] text-[#131A38] sm:text-3xl">
                                    Tetap layani pembeli meski internet toko
                                    sedang putus.
                                </h2>
                                <p className="mt-4 text-[15px] leading-relaxed text-[#4C5267]">
                                    Antrean kasir tidak boleh berhenti gara-gara
                                    Wi-Fi gangguan. MejaKas menyimpan transaksi
                                    secara lokal di HP, mengurangi stok
                                    otomatis, lalu menyinkronkannya ke server
                                    saat koneksi kembali—tanpa transaksi dobel.
                                </p>

                                <ul className="mt-6 space-y-3 border-t border-[#E7E4DC] pt-5 text-sm font-medium text-[#2F3549]">
                                    <li className="flex items-start gap-2.5">
                                        <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                        Scan barcode langsung lewat kamera HP
                                        atau scanner USB/Bluetooth
                                    </li>
                                    <li className="flex items-start gap-2.5">
                                        <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                        Pilih Promo & Voucher toko otomatis di
                                        layar checkout
                                    </li>
                                    <li className="flex items-start gap-2.5">
                                        <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                        Dukung pembayaran Tunai, QRIS, Transfer,
                                        maupun Kasbon
                                    </li>
                                </ul>
                            </div>

                            {/* Realistic Offline Queue + Checkout Preview */}
                            <div className="lg:col-span-7">
                                <div className="rounded-2xl border border-[#E3DFD5] bg-white p-5 sm:p-6">
                                    <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-amber-200 bg-amber-50/80 px-4 py-3">
                                        <div className="flex items-center gap-2.5">
                                            <WifiOff className="h-4 w-4 text-amber-700" />
                                            <div>
                                                <div className="text-xs font-extrabold text-amber-950">
                                                    Mode Offline Aktif · 2
                                                    Transaksi Menunggu Sync
                                                </div>
                                                <div className="text-[11px] text-amber-800">
                                                    Otomatis terkirim saat
                                                    internet tersambung kembali
                                                </div>
                                            </div>
                                        </div>
                                        <span className="rounded-md bg-white px-2.5 py-1 text-[11px] font-bold text-amber-900 shadow-xs">
                                            Antrean Aman
                                        </span>
                                    </div>

                                    <div className="mt-5 divide-y divide-[#F0EDE6]">
                                        {[
                                            {
                                                name: 'Beras Pandan Wangi 5kg',
                                                qty: '2 × Rp 74.000',
                                                subtotal: 'Rp 148.000',
                                            },
                                            {
                                                name: 'Minyak Goreng 2L',
                                                qty: '1 × Rp 36.500',
                                                subtotal: 'Rp 36.500',
                                            },
                                            {
                                                name: 'Voucher Pelanggan Setia',
                                                qty: 'Diskon otomatis',
                                                subtotal: '- Rp 10.000',
                                                discount: true,
                                            },
                                        ].map((item) => (
                                            <div
                                                key={item.name}
                                                className="flex items-center justify-between py-3 text-sm"
                                            >
                                                <div>
                                                    <div className="font-bold text-[#131A38]">
                                                        {item.name}
                                                    </div>
                                                    <div className="text-xs text-[#6C7286]">
                                                        {item.qty}
                                                    </div>
                                                </div>
                                                <div
                                                    className={`font-extrabold tabular-nums ${
                                                        item.discount
                                                            ? 'text-emerald-700'
                                                            : 'text-[#131A38]'
                                                    }`}
                                                >
                                                    {item.subtotal}
                                                </div>
                                            </div>
                                        ))}
                                    </div>

                                    <div className="mt-4 flex items-center justify-between rounded-xl bg-[#131A38] px-4 py-3.5 text-white">
                                        <div>
                                            <div className="text-[11px] text-white/65">
                                                Total Tagihan (3 item)
                                            </div>
                                            <div className="text-lg font-extrabold tabular-nums">
                                                Rp 174.500
                                            </div>
                                        </div>
                                        <span className="rounded-lg bg-[#F4B942] px-4 py-2 text-xs font-extrabold text-[#131A38]">
                                            Simpan & Cetak Struk
                                        </span>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* Feature Pillar 2: Kasbon & Tagih WhatsApp */}
                    <section className="border-t border-[#E7E4DC] bg-white">
                        <div className="mx-auto max-w-6xl px-4 py-16 sm:px-6 sm:py-24 lg:px-8">
                            <div className="grid items-center gap-10 lg:grid-cols-12 lg:gap-14">
                                {/* Left: Authentic Kasbon Ledger Preview */}
                                <div className="order-2 lg:order-1 lg:col-span-7">
                                    <div className="rounded-2xl border border-[#E3DFD5] bg-[#FAF9F6] p-5 sm:p-6">
                                        <div className="flex items-end justify-between border-b border-[#E7E4DC] pb-4">
                                            <div>
                                                <div className="text-xs font-semibold text-[#6C7286]">
                                                    Total Piutang Belum Lunas
                                                </div>
                                                <div className="mt-1 text-2xl font-extrabold text-[#131A38] tabular-nums">
                                                    Rp 640.000
                                                </div>
                                            </div>
                                            <span className="text-xs font-bold text-[#6C7286]">
                                                3 pelanggan aktif
                                            </span>
                                        </div>

                                        <div className="mt-4 space-y-2.5">
                                            {[
                                                {
                                                    name: 'Ibu Wartini · Warung Sebelah',
                                                    due: 'Jatuh tempo besok',
                                                    amount: 'Rp 285.000',
                                                },
                                                {
                                                    name: 'Pak Hendra · Bengkel',
                                                    due: '2 transaksi kasbon',
                                                    amount: 'Rp 210.000',
                                                },
                                                {
                                                    name: 'Mbak Rina · Kos Melati',
                                                    due: 'Dicatat kemarin',
                                                    amount: 'Rp 145.000',
                                                },
                                            ].map((row) => (
                                                <div
                                                    key={row.name}
                                                    className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-[#E7E4DC] bg-white px-4 py-3"
                                                >
                                                    <div className="min-w-0">
                                                        <div className="truncate text-sm font-bold text-[#131A38]">
                                                            {row.name}
                                                        </div>
                                                        <div className="text-xs text-[#6C7286]">
                                                            {row.due}
                                                        </div>
                                                    </div>
                                                    <div className="flex items-center gap-3">
                                                        <span className="text-sm font-extrabold text-[#131A38] tabular-nums">
                                                            {row.amount}
                                                        </span>
                                                        <span className="inline-flex items-center gap-1 rounded-lg bg-[#E7F7EE] px-2.5 py-1.5 text-[11px] font-bold text-[#146C43]">
                                                            <MessageCircle className="h-3.5 w-3.5" />
                                                            Tagih WA
                                                        </span>
                                                    </div>
                                                </div>
                                            ))}
                                        </div>
                                    </div>
                                </div>

                                {/* Right: Copy */}
                                <div className="order-1 lg:order-2 lg:col-span-5">
                                    <p className="font-mono text-[11px] font-semibold tracking-[0.14em] text-[#7A6B4F] uppercase">
                                        02 · KASBON & TAGIH WHATSAPP
                                    </p>
                                    <h2 className="mt-3 text-2xl leading-tight font-extrabold tracking-[-0.025em] text-[#131A38] sm:text-3xl">
                                        Ucapkan selamat tinggal pada buku utang
                                        yang hilang.
                                    </h2>
                                    <p className="mt-4 text-[15px] leading-relaxed text-[#4C5267]">
                                        Pelanggan langganan boleh tetap kasbon,
                                        tapi catatan toko tetap rapi. Semua
                                        piutang otomatis terhubung ke profil
                                        pelanggan, tampil di halaman Home, dan
                                        siap ditagih sopan lewat WhatsApp dengan
                                        rincian nominal otomatis.
                                    </p>
                                    <ul className="mt-6 space-y-3 border-t border-[#E7E4DC] pt-5 text-sm font-medium text-[#2F3549]">
                                        <li className="flex items-start gap-2.5">
                                            <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                            Catat cicilan atau pelunasan
                                            sebagian langsung dari HP
                                        </li>
                                        <li className="flex items-start gap-2.5">
                                            <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                            Format pesan tagihan WhatsApp sudah
                                            tersusun rapi dan sopan
                                        </li>
                                    </ul>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* Feature Pillar 3: PPOB Showcase + Interactive Margin Estimator */}
                    <section
                        id="ppob"
                        className="border-t border-[#E7E4DC] bg-[#131A38] text-white"
                    >
                        <div className="mx-auto max-w-6xl px-4 py-16 sm:px-6 sm:py-24 lg:px-8">
                            <div className="grid items-center gap-12 lg:grid-cols-12">
                                <div className="lg:col-span-6">
                                    <p className="font-mono text-[11px] font-semibold tracking-[0.14em] text-[#F4B942] uppercase">
                                        03 · LAYANAN PPOB TERINTEGRASI
                                    </p>
                                    <h2 className="mt-3 text-2xl leading-tight font-extrabold tracking-[-0.025em] text-white sm:text-3xl lg:text-4xl">
                                        Buka loket Pulsa, PLN, BPJS & PDAM
                                        langsung dari kasir.
                                    </h2>
                                    <p className="mt-4 text-[15px] leading-relaxed text-white/75">
                                        Tidak perlu daftar aplikasi agen
                                        terpisah. Atur margin keuntungan dan
                                        pembulatan harga Rp 500/Rp 1.000 sendiri,
                                        isi saldo instan lewat QRIS atau Virtual
                                        Account, dan langsung layani pelanggan
                                        sekitar toko.
                                    </p>

                                    {/* Interactive Margin Estimator */}
                                    <div className="mt-7 rounded-2xl border border-white/15 bg-white/[0.06] p-5">
                                        <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
                                            <span className="font-semibold text-white/80">
                                                Simulasi untung tambahan toko
                                            </span>
                                            <span className="font-mono text-[#F4B942]">
                                                {ppobDailyTrx} trx / hari
                                            </span>
                                        </div>

                                        <div className="mt-3 flex flex-wrap gap-2">
                                            {[1500, 2000, 2500, 3000].map(
                                                (m) => (
                                                    <button
                                                        key={m}
                                                        type="button"
                                                        onClick={() =>
                                                            setPpobMargin(m)
                                                        }
                                                        className={`rounded-lg px-3 py-1.5 text-xs font-bold tabular-nums transition ${
                                                            ppobMargin === m
                                                                ? 'bg-[#F4B942] text-[#131A38]'
                                                                : 'border border-white/15 bg-white/5 text-white/85 hover:bg-white/10'
                                                        }`}
                                                    >
                                                        Margin +{formatRupiah(m)}
                                                    </button>
                                                ),
                                            )}
                                        </div>

                                        <div className="mt-4 flex items-center gap-3">
                                            <label
                                                htmlFor="ppob-trx-range"
                                                className="sr-only"
                                            >
                                                Jumlah transaksi PPOB per hari
                                            </label>
                                            <input
                                                id="ppob-trx-range"
                                                type="range"
                                                min={5}
                                                max={50}
                                                step={5}
                                                value={ppobDailyTrx}
                                                onChange={(e) =>
                                                    setPpobDailyTrx(
                                                        Number(e.target.value),
                                                    )
                                                }
                                                className="h-1.5 flex-1 cursor-pointer accent-[#F4B942]"
                                            />
                                        </div>

                                        <div className="mt-4 flex items-baseline justify-between border-t border-white/10 pt-3.5">
                                            <span className="text-xs text-white/70">
                                                Estimasi laba bersih PPOB /
                                                bulan
                                            </span>
                                            <span className="text-xl font-extrabold text-[#F4B942] tabular-nums sm:text-2xl">
                                                +
                                                {formatRupiah(
                                                    estimatedPpobMonthly,
                                                )}
                                            </span>
                                        </div>
                                    </div>
                                </div>

                                {/* 8 Real Custom PPOB Icons Grid */}
                                <div className="lg:col-span-6">
                                    <div className="rounded-2xl border border-white/15 bg-white p-5 text-[#131A38] sm:p-6">
                                        <div className="mb-4 flex items-center justify-between border-b border-[#EFECE4] pb-3">
                                            <span className="text-xs font-extrabold tracking-wide text-[#131A38] uppercase">
                                                Kategori Layanan PPOB
                                            </span>
                                            <span className="text-[11px] font-semibold text-[#6C7286]">
                                                Prabayar & Pascabayar
                                            </span>
                                        </div>

                                        <div className="grid grid-cols-4 gap-3 sm:gap-4">
                                            {PPOB_SERVICES.map((srv) => (
                                                <div
                                                    key={srv.label}
                                                    className="flex flex-col items-center rounded-xl border border-[#EFECE4] bg-[#FAF9F6] px-2 py-3.5 text-center"
                                                >
                                                    <img
                                                        src={srv.icon}
                                                        alt={srv.label}
                                                        loading="lazy"
                                                        width={36}
                                                        height={36}
                                                        className="h-9 w-9 object-contain"
                                                    />
                                                    <span className="mt-2 text-[11px] font-bold text-[#131A38]">
                                                        {srv.label}
                                                    </span>
                                                </div>
                                            ))}
                                        </div>

                                        <div className="mt-4 flex flex-wrap items-center justify-between gap-2 rounded-xl bg-[#FAF9F6] px-3.5 py-2.5 text-xs text-[#4C5267]">
                                            <span>
                                                Cek tagihan{' '}
                                                <strong className="text-[#131A38]">
                                                    PDAM & BPJS
                                                </strong>{' '}
                                                real-time sebelum bayar.
                                            </span>
                                            <Link
                                                href="/register"
                                                className="font-extrabold text-[#131A38] underline decoration-[#F4B942] decoration-2 underline-offset-4"
                                            >
                                                Coba PPOB →
                                            </Link>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* Clean Typographic Capability Strip (No Pastel Icon Boxes) */}
                    <section className="border-b border-[#E7E4DC] bg-[#FAF9F6]">
                        <div className="mx-auto max-w-6xl px-4 py-16 sm:px-6 sm:py-20 lg:px-8">
                            <div className="grid gap-8 sm:grid-cols-2 lg:grid-cols-4">
                                {EXTRA_CAPABILITIES.map((cap) => (
                                    <div
                                        key={cap.title}
                                        className="border-t-2 border-[#131A38] pt-4"
                                    >
                                        <h3 className="text-base font-extrabold text-[#131A38]">
                                            {cap.title}
                                        </h3>
                                        <p className="mt-2 text-sm leading-relaxed text-[#4C5267]">
                                            {cap.desc}
                                        </p>
                                    </div>
                                ))}
                            </div>
                        </div>
                    </section>

                    {/* Pricing Section */}
                    <section id="harga" className="bg-white">
                        <div className="mx-auto max-w-5xl px-4 py-16 sm:px-6 sm:py-24 lg:px-8">
                            <div className="flex flex-col justify-between gap-6 md:flex-row md:items-end">
                                <div>
                                    <p className="font-mono text-[11px] font-semibold tracking-[0.14em] text-[#7A6B4F] uppercase">
                                        HARGA TRANSPARAN
                                    </p>
                                    <h2 className="mt-2 text-2xl font-extrabold tracking-[-0.025em] text-[#131A38] sm:text-4xl">
                                        Sederhana. Tanpa biaya tersembunyi.
                                    </h2>
                                </div>

                                <div className="inline-flex self-start rounded-xl border border-[#DFDBD0] bg-[#FAF9F6] p-1">
                                    <button
                                        type="button"
                                        onClick={() =>
                                            setBillingCycle('monthly')
                                        }
                                        className={`rounded-lg px-4 py-2 text-xs font-bold transition ${
                                            billingCycle === 'monthly'
                                                ? 'bg-white text-[#131A38] shadow-xs'
                                                : 'text-[#6C7286] hover:text-[#131A38]'
                                        }`}
                                    >
                                        Bulanan
                                    </button>
                                    <button
                                        type="button"
                                        onClick={() =>
                                            setBillingCycle('yearly')
                                        }
                                        className={`inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-bold transition ${
                                            billingCycle === 'yearly'
                                                ? 'bg-[#131A38] text-white'
                                                : 'text-[#6C7286] hover:text-[#131A38]'
                                        }`}
                                    >
                                        Tahunan
                                        {yearlySavings > 0 && (
                                            <span className="rounded bg-[#F4B942] px-1.5 py-0.5 text-[10px] font-extrabold text-[#131A38]">
                                                Hemat 2 bln
                                            </span>
                                        )}
                                    </button>
                                </div>
                            </div>

                            <div className="mt-10 grid gap-6 md:grid-cols-2">
                                {/* Starter */}
                                <div className="flex flex-col justify-between rounded-2xl border border-[#E3DFD5] bg-[#FAF9F6] p-7">
                                    <div>
                                        <div className="text-sm font-extrabold text-[#131A38]">
                                            Starter · Uji Coba
                                        </div>
                                        <div className="mt-3 flex items-baseline gap-1.5">
                                            <span className="text-4xl font-extrabold tracking-tight text-[#131A38]">
                                                Rp 0
                                            </span>
                                            <span className="text-sm text-[#6C7286]">
                                                / {trialDays} hari pertama
                                            </span>
                                        </div>
                                        <p className="mt-2 text-sm text-[#4C5267]">
                                            Langsung pakai untuk mencoba alur
                                            kasir, kasbon, dan PPOB di toko
                                            kamu.
                                        </p>

                                        <ul className="mt-6 space-y-2.5 border-t border-[#E7E4DC] pt-5 text-sm text-[#2F3549]">
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                                Hingga{' '}
                                                {limitProducts.toLocaleString(
                                                    'id-ID',
                                                )}{' '}
                                                produk aktif
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                                Hingga {limitStaff} akun
                                                karyawan
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                                Kasir Barcode, Mode Offline &
                                                Kasbon WA
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#131A38]" />
                                                Akses menu PPOB (biaya platform
                                                Rp 400/trx)
                                            </li>
                                        </ul>
                                    </div>

                                    <Link
                                        href="/register"
                                        className="mt-8 inline-flex w-full items-center justify-center rounded-xl border border-[#131A38] bg-white px-5 py-3 text-sm font-extrabold text-[#131A38] transition hover:bg-[#F3F1EB]"
                                    >
                                        Daftar Gratis
                                    </Link>
                                </div>

                                {/* Pro */}
                                <div className="flex flex-col justify-between rounded-2xl border-2 border-[#131A38] bg-[#131A38] p-7 text-white">
                                    <div>
                                        <div className="flex items-center justify-between">
                                            <span className="text-sm font-extrabold text-[#F4B942]">
                                                MejaKas Pro
                                            </span>
                                            <span className="font-mono text-[11px] font-semibold text-white/70 uppercase">
                                                Untuk Toko Aktif
                                            </span>
                                        </div>
                                        <div className="mt-3 flex items-baseline gap-1.5">
                                            <span className="text-4xl font-extrabold tracking-tight text-white tabular-nums">
                                                {formatRupiah(
                                                    billingCycle === 'monthly'
                                                        ? monthlyPrice
                                                        : yearlyPrice,
                                                )}
                                            </span>
                                            <span className="text-sm text-white/65">
                                                /{' '}
                                                {billingCycle === 'monthly'
                                                    ? 'bulan'
                                                    : 'tahun'}
                                            </span>
                                        </div>
                                        <p className="mt-2 text-sm text-white/75">
                                            {billingCycle === 'yearly'
                                                ? `Setara ${formatRupiah(Math.round(yearlyPrice / 12))}/bulan — hemat ${formatRupiah(yearlySavings)} per tahun.`
                                                : 'Bayar fleksibel bulanan, bebas berhenti kapan saja.'}
                                        </p>

                                        <ul className="mt-6 space-y-2.5 border-t border-white/15 pt-5 text-sm text-white/90">
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Semua fitur kasir, stok, kasbon
                                                & mode offline penuh
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Biaya platform PPOB lebih hemat
                                                (hanya Rp 200/trx)
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Promo & Voucher tersinkron
                                                otomatis di kasir
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Laporan omzet, arus kas & shift
                                                karyawan lengkap
                                            </li>
                                        </ul>
                                    </div>

                                    <Link
                                        href="/register"
                                        className="mt-8 inline-flex w-full items-center justify-center gap-2 rounded-xl bg-[#F4B942] px-5 py-3 text-sm font-extrabold text-[#131A38] transition hover:bg-[#f6c45b]"
                                    >
                                        Coba Gratis {trialDays} Hari
                                        <ArrowRight className="h-4 w-4" />
                                    </Link>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* 2-Column Editorial FAQ (Native <details>, Modern Web Guidance) */}
                    <section
                        id="faq"
                        aria-labelledby="faq-heading"
                        className="mk-faq border-t border-[#E7E4DC] bg-[#FAF9F6]"
                    >
                        <div className="mx-auto grid max-w-6xl gap-10 px-4 py-16 sm:px-6 sm:py-24 lg:grid-cols-12 lg:px-8">
                            <div className="lg:col-span-4">
                                <p className="font-mono text-[11px] font-semibold tracking-[0.14em] text-[#7A6B4F] uppercase">
                                    PERTANYAAN UMUM
                                </p>
                                <h2
                                    id="faq-heading"
                                    className="mt-2 text-2xl font-extrabold tracking-[-0.025em] text-[#131A38] sm:text-3xl"
                                >
                                    Hal yang paling sering ditanyakan pemilik
                                    toko.
                                </h2>
                                <p className="mt-3 text-sm leading-relaxed text-[#4C5267]">
                                    Masih ragu apakah cocok dengan alur toko
                                    kamu? Daftar akun gratis dan langsung coba
                                    di HP dalam 2 menit.
                                </p>
                            </div>

                            <div className="divide-y divide-[#E3DFD5] border-y border-[#E3DFD5] lg:col-span-8">
                                {FAQS.map((item) => (
                                    <details key={item.q} className="py-5">
                                        <summary className="text-[15px] font-bold text-[#131A38] sm:text-base">
                                            {item.q}
                                        </summary>
                                        <p className="mt-3 pl-7 text-sm leading-relaxed text-[#4C5267]">
                                            {item.a}
                                        </p>
                                    </details>
                                ))}
                            </div>
                        </div>
                    </section>

                    {/* Understated Closing Strip */}
                    <section className="border-t border-[#E7E4DC] bg-white">
                        <div className="mx-auto flex max-w-6xl flex-col items-start justify-between gap-8 px-4 py-14 sm:px-6 md:flex-row md:items-center lg:px-8">
                            <div className="flex items-center gap-5">
                                <img
                                    src="/images/landing/capybara-hero.jpg"
                                    alt="Maskot MejaKas"
                                    loading="lazy"
                                    width={72}
                                    height={72}
                                    className="h-16 w-16 shrink-0 rounded-2xl border border-[#E7E4DC] object-cover sm:h-[72px] sm:w-[72px]"
                                />
                                <div>
                                    <h2 className="text-xl font-extrabold tracking-tight text-[#131A38] sm:text-2xl">
                                        Siap rapikan kasir toko kamu hari ini?
                                    </h2>
                                    <p className="mt-1 text-sm text-[#4C5267]">
                                        Gratis uji coba {trialDays} hari tanpa
                                        kartu kredit. Jalan di Android, iOS &
                                        Web.
                                    </p>
                                </div>
                            </div>

                            <div className="flex flex-wrap items-center gap-3">
                                <Link
                                    href={
                                        isLoggedIn ? '/dashboard' : '/register'
                                    }
                                    className="inline-flex items-center gap-2 rounded-xl bg-[#131A38] px-6 py-3.5 text-sm font-bold text-white transition hover:bg-[#1E2852]"
                                >
                                    {isLoggedIn
                                        ? 'Buka Dashboard'
                                        : 'Buat Akun Toko Gratis'}
                                    <ArrowRight className="h-4 w-4 text-[#F4B942]" />
                                </Link>
                            </div>
                        </div>
                    </section>
                </main>

                {/* Minimal Footer */}
                <footer className="border-t border-[#E7E4DC] bg-[#FAF9F6]">
                    <div className="mx-auto flex max-w-6xl flex-col items-start justify-between gap-6 px-4 py-8 text-xs text-[#6C7286] sm:flex-row sm:items-center sm:px-6 lg:px-8">
                        <div className="flex items-center gap-2.5">
                            <img
                                src="/mejakas-terang.png"
                                alt="MejaKas"
                                loading="lazy"
                                width={24}
                                height={24}
                                className="h-6 w-6 rounded-md object-contain"
                            />
                            <span className="font-bold text-[#131A38]">
                                MejaKas
                            </span>
                            <span>·</span>
                            <span>© {new Date().getFullYear()}</span>
                        </div>

                        <div className="flex flex-wrap items-center gap-x-6 gap-y-2 font-semibold text-[#4C5267]">
                            <Link
                                href="/stores"
                                className="hover:text-[#131A38]"
                            >
                                Marketplace UMKM
                            </Link>
                            <Link
                                href="/privacy-policy"
                                className="hover:text-[#131A38]"
                            >
                                Kebijakan Privasi
                            </Link>
                            <Link
                                href="/delete-account"
                                className="hover:text-[#131A38]"
                            >
                                Hapus Akun
                            </Link>
                            <Link
                                href="/login"
                                className="hover:text-[#131A38]"
                            >
                                Masuk
                            </Link>
                        </div>
                    </div>
                </footer>
            </div>
        </>
    );
}

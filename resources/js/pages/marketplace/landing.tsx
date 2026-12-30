'use client';

import { Head, Link, usePage } from '@inertiajs/react';
import {
    ArrowRight,
    BarChart3,
    Camera,
    Check,
    CheckCircle2,
    Menu,
    MessageCircle,
    ScanBarcode,
    ShieldCheck,
    Smartphone,
    Sparkles,
    Store,
    Users,
    Wallet,
    WifiOff,
    X,
    Zap,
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

const FEATURES = [
    {
        icon: ScanBarcode,
        badge: 'Kasir Cepat',
        title: 'Checkout Hitungan Detik',
        description:
            'Scan barcode, terapkan Promo & Voucher otomatis, dan terima pembayaran Tunai, QRIS, Transfer, maupun Kasbon tanpa antre panjang.',
        accent: 'bg-[#131A38] text-[#F4B942]',
    },
    {
        icon: Camera,
        badge: 'AI Vision',
        title: 'AI Kamera Foto Barang',
        description:
            'Input stok ratusan barang tidak lagi melelahkan. Cukup foto barang lewat kamera HP, AI otomatis mengisi nama, kategori, dan brand produk.',
        accent: 'bg-[#FFF7E0] text-[#B7791F]',
    },
    {
        icon: WifiOff,
        badge: 'Anti Gangguan',
        title: 'Mode Offline Kasir & Auto-Sync',
        description:
            'Internet mati saat toko ramai? Transaksi tetap jalan lancar, tersimpan aman di perangkat, dan otomatis sinkron begitu sinyal kembali.',
        accent: 'bg-emerald-50 text-emerald-700',
    },
    {
        icon: MessageCircle,
        badge: 'Piutang Rapi',
        title: 'Catatan Kasbon & Tagih WhatsApp',
        description:
            'Pantau total piutang pelanggan langsung dari halaman Home dan kirim pengingat tagihan ke WhatsApp pelanggan hanya dengan 1 klik.',
        accent: 'bg-sky-50 text-sky-700',
    },
    {
        icon: Zap,
        badge: 'Cuan Tambahan',
        title: 'Menu PPOB Lengkap & Atur Margin',
        description:
            'Jual Pulsa, Paket Data, Token PLN, E-Wallet, Game, BPJS Kesehatan/Ketenagakerjaan, hingga cek & bayar tagihan PDAM dengan margin sendiri.',
        accent: 'bg-amber-50 text-amber-700',
    },
    {
        icon: Users,
        badge: 'Kontrol Penuh',
        title: 'Multi-Karyawan & Laporan Real-Time',
        description:
            'Pisahkan akun pemilik dan kasir, pantau shift, notifikasi stok menipis, serta grafik omzet harian langsung dari HP kapan saja.',
        accent: 'bg-indigo-50 text-indigo-700',
    },
];

const STEPS = [
    {
        step: '01',
        title: 'Daftar Toko & Input Produk Sekejap',
        description:
            'Buat akun toko gratis dalam 1 menit, lalu tambah barang pakai scan barcode atau AI Kamera Foto Barang.',
        image: '/images/landing/slide-ai.jpg',
        alt: 'Ilustrasi input produk cepat dengan AI Kamera MejaKas',
    },
    {
        step: '02',
        title: 'Layani Kasir Online Maupun Offline',
        description:
            'Proses transaksi cepat di Android, iOS, atau Web. Catat kasbon pelanggan dan kirim tagihan lewat WhatsApp.',
        image: '/images/landing/slide-kasir.jpg',
        alt: 'Ilustrasi kasir cepat MejaKas dengan transaksi lancar',
    },
    {
        step: '03',
        title: 'Tambah Penghasilan dari PPOB & Pantau Laba',
        description:
            'Layani pembelian pulsa, listrik, BPJS, dan PDAM langsung dari aplikasi sambil memantau omzet real-time.',
        image: '/images/landing/slide-ppob.jpg',
        alt: 'Ilustrasi layanan PPOB dan laporan keuangan MejaKas',
    },
];

const PPOB_SERVICES = [
    { label: 'Pulsa', icon: '/images/landing/ppob/pulsa.png' },
    { label: 'Paket Data', icon: '/images/landing/ppob/paket-data.png' },
    { label: 'Listrik PLN', icon: '/images/landing/ppob/listrik-pln.png' },
    { label: 'E-Wallet', icon: '/images/landing/ppob/uang-elektronik.png' },
    { label: 'Air PDAM', icon: '/images/landing/ppob/air-pdam.png' },
    { label: 'BPJS', icon: '/images/landing/ppob/bpjs.png' },
    { label: 'Voucher', icon: '/images/landing/ppob/voucher.png' },
    { label: 'Top-Up Game', icon: '/images/landing/ppob/game.png' },
];

const BUSINESS_TYPES = [
    {
        title: 'Warung & Toko Kelontong',
        desc: 'Scan barcode cepat, stok menipis otomatis, catatan kasbon tetangga, dan tambahan jualan pulsa/PLN.',
        icon: Store,
    },
    {
        title: 'Minimarket & Ritel',
        desc: 'Multi-kasir dengan shift terpisah, promo & voucher otomatis, serta laporan laba rugi real-time.',
        icon: BarChart3,
    },
    {
        title: 'Konter Pulsa & Agen PPOB',
        desc: 'Cek tagihan PDAM & BPJS real-time, atur margin dan pembulatan harga otomatis, isi saldo via QRIS/VA.',
        icon: Smartphone,
    },
    {
        title: 'Kuliner, Kafe & Jasa',
        desc: 'Kasir ringan yang tetap jalan tanpa internet, cetak struk rapi, dan pencatatan pemasukan harian.',
        icon: Wallet,
    },
];

const FAQS = [
    {
        q: 'Apakah MejaKas bisa dicoba gratis dulu sebelum berlangganan?',
        a: 'Bisa! Kamu langsung mendapatkan uji coba gratis selama 14 hari tanpa kartu kredit. Semua fitur kasir, manajemen produk, kasbon, dan PPOB bisa langsung dicoba.',
    },
    {
        q: 'Bagaimana jika internet di toko tiba-tiba mati saat ada pembeli?',
        a: 'MejaKas dilengkapi Mode Offline Kasir. Transaksi tetap bisa diproses dan tersimpan aman di perangkat, lalu otomatis tersinkronisasi ke server begitu internet kembali menyala.',
    },
    {
        q: 'Apakah perlu beli alat kasir mahal untuk pakai MejaKas?',
        a: 'Tidak perlu. Kamu cukup memakai HP Android, iPhone, tablet, atau laptop yang sudah ada. Barcode dan AI Foto Produk langsung menggunakan kamera HP.',
    },
    {
        q: 'Bagaimana cara mendapatkan keuntungan dari menu PPOB?',
        a: 'Kamu bebas mengatur margin keuntungan sendiri (misalnya +Rp 1.500 atau +Rp 2.000) dan pembulatan harga Rp 500/Rp 1.000. Isi saldo dompet PPOB juga instan melalui QRIS maupun Virtual Account.',
    },
    {
        q: 'Apakah data penjualan dan piutang kasbon saya aman?',
        a: 'Ya. Seluruh data toko tersimpan terenkripsi di cloud dengan pemisahan data per toko (multi-tenant), sehingga kamu tetap bisa memantau omzet dan kasbon walau ganti HP.',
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

    const monthlyPrice = pricing?.monthly ?? 50000;
    const yearlyPrice = pricing?.yearly ?? 500000;
    const trialDays = pricing?.trial_days ?? 14;
    const limitProducts = pricing?.limit_products ?? 1300;
    const limitStaff = pricing?.limit_staff ?? 2;
    const yearlySavings = Math.max(0, monthlyPrice * 12 - yearlyPrice);

    return (
        <>
            <Head title="MejaKas — Aplikasi Kasir UMKM, AI Kamera, Mode Offline & PPOB" />

            <div className="min-h-screen bg-[#F8FAFC] text-[#0F172A] selection:bg-[#F4B942]/30 selection:text-[#131A38]">
                {/* Sticky Navbar */}
                <header className="sticky top-0 z-40 border-b border-slate-200/80 bg-white/90 backdrop-blur-md">
                    <div className="mx-auto flex h-16 max-w-7xl items-center justify-between px-4 sm:px-6 lg:px-8">
                        <Link
                            href="/"
                            className="flex items-center gap-2.5 focus:outline-none"
                        >
                            <img
                                src="/mejakas-terang.png"
                                alt="Logo MejaKas"
                                width={36}
                                height={36}
                                className="h-9 w-9 rounded-xl object-contain"
                            />
                            <div className="leading-tight">
                                <span className="block text-lg font-extrabold tracking-tight text-[#131A38]">
                                    MejaKas
                                </span>
                                <span className="block text-[10px] font-semibold tracking-wider text-slate-500 uppercase">
                                    Kasir & PPOB UMKM
                                </span>
                            </div>
                        </Link>

                        <nav
                            aria-label="Navigasi utama"
                            className="hidden items-center gap-7 text-sm font-semibold text-slate-600 md:flex"
                        >
                            <a
                                href="#fitur"
                                className="transition-colors hover:text-[#131A38]"
                            >
                                Fitur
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
                                className="transition-colors hover:text-[#131A38]"
                            >
                                Marketplace
                            </Link>
                        </nav>

                        <div className="hidden items-center gap-3 md:flex">
                            {isLoggedIn ? (
                                <Link
                                    href="/dashboard"
                                    className="inline-flex items-center gap-2 rounded-xl bg-[#131A38] px-4 py-2.5 text-sm font-bold text-white shadow-sm transition hover:bg-[#1E2952]"
                                >
                                    Buka Dashboard
                                    <ArrowRight className="h-4 w-4 text-[#F4B942]" />
                                </Link>
                            ) : (
                                <>
                                    <Link
                                        href="/login"
                                        className="rounded-xl px-4 py-2 text-sm font-bold text-[#131A38] transition hover:bg-slate-100"
                                    >
                                        Masuk
                                    </Link>
                                    <Link
                                        href="/register"
                                        className="inline-flex items-center gap-1.5 rounded-xl bg-[#131A38] px-4 py-2.5 text-sm font-bold text-white shadow-sm transition hover:bg-[#1E2952]"
                                    >
                                        Daftar Gratis
                                        <ArrowRight className="h-4 w-4 text-[#F4B942]" />
                                    </Link>
                                </>
                            )}
                        </div>

                        <button
                            type="button"
                            onClick={() => setMobileMenuOpen((v) => !v)}
                            aria-label="Buka menu navigasi"
                            aria-expanded={mobileMenuOpen}
                            className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-slate-200 text-[#131A38] md:hidden"
                        >
                            {mobileMenuOpen ? (
                                <X className="h-5 w-5" />
                            ) : (
                                <Menu className="h-5 w-5" />
                            )}
                        </button>
                    </div>

                    {/* Mobile Drawer */}
                    {mobileMenuOpen && (
                        <div className="border-t border-slate-200 bg-white px-4 pt-3 pb-5 shadow-lg md:hidden">
                            <nav className="flex flex-col gap-1 text-sm font-semibold text-slate-700">
                                {[
                                    ['#fitur', 'Fitur Unggulan'],
                                    ['#ppob', 'Layanan PPOB'],
                                    ['#harga', 'Harga Paket'],
                                    ['#faq', 'Tanya Jawab (FAQ)'],
                                ].map(([href, label]) => (
                                    <a
                                        key={href}
                                        href={href}
                                        onClick={() => setMobileMenuOpen(false)}
                                        className="rounded-lg px-3 py-2.5 hover:bg-slate-50"
                                    >
                                        {label}
                                    </a>
                                ))}
                                <Link
                                    href="/stores"
                                    className="rounded-lg px-3 py-2.5 hover:bg-slate-50"
                                >
                                    Marketplace UMKM
                                </Link>
                            </nav>
                            <div className="mt-4 grid grid-cols-2 gap-2.5">
                                {isLoggedIn ? (
                                    <Link
                                        href="/dashboard"
                                        className="col-span-2 inline-flex items-center justify-center gap-2 rounded-xl bg-[#131A38] px-4 py-3 text-sm font-bold text-white"
                                    >
                                        Buka Dashboard
                                        <ArrowRight className="h-4 w-4 text-[#F4B942]" />
                                    </Link>
                                ) : (
                                    <>
                                        <Link
                                            href="/login"
                                            className="inline-flex items-center justify-center rounded-xl border border-slate-300 px-4 py-2.5 text-sm font-bold text-[#131A38]"
                                        >
                                            Masuk
                                        </Link>
                                        <Link
                                            href="/register"
                                            className="inline-flex items-center justify-center rounded-xl bg-[#131A38] px-4 py-2.5 text-sm font-bold text-white"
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
                    {/* Hero Section */}
                    <section className="relative overflow-hidden bg-gradient-to-br from-[#131A38] via-[#172146] to-[#0E142D] text-white">
                        {/* Subtle ambient glows */}
                        <div
                            aria-hidden="true"
                            className="pointer-events-none absolute -top-24 -right-24 h-80 w-80 rounded-full bg-[#F4B942]/15 blur-3xl"
                        />
                        <div
                            aria-hidden="true"
                            className="pointer-events-none absolute -bottom-28 -left-20 h-72 w-72 rounded-full bg-sky-400/10 blur-3xl"
                        />

                        <div className="relative mx-auto grid max-w-7xl items-center gap-10 px-4 py-14 sm:px-6 sm:py-20 lg:grid-cols-12 lg:gap-12 lg:px-8 lg:py-24">
                            {/* Left Copy */}
                            <div className="lg:col-span-6">
                                <div className="inline-flex items-center gap-2 rounded-full border border-[#F4B942]/30 bg-[#F4B942]/10 px-3.5 py-1.5 text-xs font-bold text-[#F4B942]">
                                    <Sparkles className="h-3.5 w-3.5" />
                                    Aplikasi Kasir & PPOB #1 untuk UMKM
                                </div>

                                <h1 className="mt-5 text-3xl leading-[1.15] font-extrabold tracking-tight text-white sm:text-4xl lg:text-5xl">
                                    Kasir Cepat,{' '}
                                    <span className="text-[#F4B942]">
                                        AI Kamera Produk
                                    </span>
                                    , Mode Offline & PPOB dalam Satu Aplikasi.
                                </h1>

                                <p className="mt-5 max-w-xl text-base leading-relaxed text-slate-300 sm:text-lg">
                                    Catat penjualan hitungan detik, kelola stok
                                    tanpa ribet, tagih kasbon lewat WhatsApp,
                                    dan tambah penghasilan dari jualan Pulsa,
                                    PLN, BPJS hingga PDAM—langsung dari HP
                                    Android, iOS, atau Web.
                                </p>

                                <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
                                    <Link
                                        href={
                                            isLoggedIn
                                                ? '/dashboard'
                                                : '/register'
                                        }
                                        className="inline-flex items-center justify-center gap-2 rounded-xl bg-[#F4B942] px-6 py-3.5 text-sm font-extrabold text-[#131A38] shadow-lg shadow-[#F4B942]/20 transition hover:bg-[#f7c55c] sm:text-base"
                                    >
                                        {isLoggedIn
                                            ? 'Masuk ke Dashboard Toko'
                                            : `Coba Gratis ${trialDays} Hari`}
                                        <ArrowRight className="h-4 w-4" />
                                    </Link>
                                    <a
                                        href="#fitur"
                                        className="inline-flex items-center justify-center gap-2 rounded-xl border border-white/20 bg-white/5 px-6 py-3.5 text-sm font-bold text-white transition hover:bg-white/10 sm:text-base"
                                    >
                                        Lihat Fitur Utama
                                    </a>
                                </div>

                                <div className="mt-7 flex flex-wrap items-center gap-x-6 gap-y-2 text-xs font-medium text-slate-300 sm:text-sm">
                                    <span className="inline-flex items-center gap-1.5">
                                        <CheckCircle2 className="h-4 w-4 text-[#F4B942]" />
                                        Tanpa kartu kredit
                                    </span>
                                    <span className="inline-flex items-center gap-1.5">
                                        <CheckCircle2 className="h-4 w-4 text-[#F4B942]" />
                                        Tetap jalan saat offline
                                    </span>
                                    <span className="inline-flex items-center gap-1.5">
                                        <CheckCircle2 className="h-4 w-4 text-[#F4B942]" />
                                        Android, iOS & Web
                                    </span>
                                </div>
                            </div>

                            {/* Right Interactive-style App Showcase Card (Matching Mobile Home Omzet Card) */}
                            <div className="lg:col-span-6">
                                <div className="relative mx-auto max-w-lg">
                                    {/* Main Omzet Card matching mobile home_menu_screen.dart */}
                                    <div className="relative overflow-hidden rounded-3xl border border-white/15 bg-[#131A38] p-6 shadow-2xl shadow-black/40 sm:p-7">
                                        <div className="relative z-10 max-w-[65%] sm:max-w-[62%]">
                                            <div className="flex flex-wrap items-center gap-1.5 text-[11px] font-bold tracking-wider text-white/70 uppercase">
                                                <span>OMZET HARI INI</span>
                                                <span>•</span>
                                                <span>REAL-TIME</span>
                                            </div>

                                            <div className="mt-2 text-2xl font-extrabold tracking-tight text-white tabular-nums sm:text-4xl">
                                                Rp 4.850.000
                                            </div>
                                            <div className="mt-2 h-1 w-12 rounded-full bg-[#F4B942]" />

                                            <div className="mt-4 flex flex-wrap gap-2">
                                                <span className="inline-flex items-center rounded-full border border-white/15 bg-white/10 px-3 py-1 text-xs font-semibold text-white/95">
                                                    Tunai • Rp 3.120.000
                                                </span>
                                                <span className="inline-flex items-center rounded-full border border-white/15 bg-white/10 px-3 py-1 text-xs font-semibold text-white/95">
                                                    QRIS • Rp 1.730.000
                                                </span>
                                            </div>
                                        </div>

                                        {/* Seamless Capybara Mascot LCP Image */}
                                        <img
                                            src="/images/landing/capybara-omzet.jpeg"
                                            alt="Maskot Capybara MejaKas di dashboard omzet harian"
                                            fetchPriority="high"
                                            width={220}
                                            height={220}
                                            className="pointer-events-none absolute right-0 bottom-16 h-36 w-36 object-contain select-none sm:bottom-14 sm:h-48 sm:w-48"
                                        />

                                        {/* Full-width 3-metric bar */}
                                        <div className="relative z-10 mt-7 grid grid-cols-3 divide-x divide-white/15 border-t border-white/15 pt-4">
                                            <div className="pr-3">
                                                <div className="text-[11px] font-medium text-white/65">
                                                    Transaksi
                                                </div>
                                                <div className="mt-0.5 text-lg font-extrabold text-white tabular-nums">
                                                    128
                                                </div>
                                            </div>
                                            <div className="px-3">
                                                <div className="text-[11px] font-medium text-white/65">
                                                    Produk Aktif
                                                </div>
                                                <div className="mt-0.5 text-lg font-extrabold text-white tabular-nums">
                                                    462
                                                </div>
                                            </div>
                                            <div className="pl-3">
                                                <div className="text-[11px] font-medium text-white/65">
                                                    Stok Menipis
                                                </div>
                                                <div className="mt-0.5 text-lg font-extrabold text-[#F4B942] tabular-nums">
                                                    6
                                                </div>
                                            </div>
                                        </div>
                                    </div>

                                    {/* Floating Feature Badges under card */}
                                    <div className="mt-4 grid grid-cols-2 gap-3">
                                        <div className="flex items-center gap-3 rounded-2xl border border-white/10 bg-white/10 p-3.5 backdrop-blur-md">
                                            <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-[#F4B942]/20 text-[#F4B942]">
                                                <Camera className="h-5 w-5" />
                                            </div>
                                            <div className="min-w-0">
                                                <div className="truncate text-xs font-bold text-white">
                                                    AI Kamera Produk
                                                </div>
                                                <div className="truncate text-[11px] text-slate-300">
                                                    Foto barang → otomatis terisi
                                                </div>
                                            </div>
                                        </div>

                                        <div className="flex items-center gap-3 rounded-2xl border border-white/10 bg-white/10 p-3.5 backdrop-blur-md">
                                            <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl bg-emerald-400/20 text-emerald-300">
                                                <WifiOff className="h-5 w-5" />
                                            </div>
                                            <div className="min-w-0">
                                                <div className="truncate text-xs font-bold text-white">
                                                    Mode Offline Siap
                                                </div>
                                                <div className="truncate text-[11px] text-slate-300">
                                                    Auto-sync saat online
                                                </div>
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* 6 Core Features Bento Grid */}
                    <section
                        id="fitur"
                        className="mx-auto max-w-7xl px-4 py-16 sm:px-6 sm:py-24 lg:px-8"
                    >
                        <div className="mx-auto max-w-2xl text-center">
                            <span className="inline-flex items-center gap-1.5 rounded-full bg-[#131A38]/5 px-3.5 py-1 text-xs font-bold tracking-wide text-[#131A38] uppercase">
                                Semua yang Dibutuhkan Toko
                            </span>
                            <h2 className="mt-3 text-2xl font-extrabold tracking-tight text-[#131A38] sm:text-4xl">
                                Satu Aplikasi untuk Jualan, Stok, Kasbon & PPOB
                            </h2>
                            <p className="mt-3 text-sm leading-relaxed text-slate-600 sm:text-base">
                                Tidak perlu gonta-ganti aplikasi. MejaKas
                                menggabungkan mesin kasir modern, buku piutang
                                digital, dan agen PPOB dalam tampilan yang
                                ringan dan gampang dipahami.
                            </p>
                        </div>

                        <div className="mt-12 grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
                            {FEATURES.map((f) => {
                                const Icon = f.icon;
                                return (
                                    <article
                                        key={f.title}
                                        className="group rounded-2xl border border-slate-200/90 bg-white p-6 shadow-sm transition hover:-translate-y-0.5 hover:border-[#131A38]/20 hover:shadow-md"
                                    >
                                        <div className="flex items-center justify-between">
                                            <div
                                                className={`flex h-12 w-12 items-center justify-center rounded-2xl ${f.accent}`}
                                            >
                                                <Icon className="h-6 w-6" />
                                            </div>
                                            <span className="rounded-full bg-slate-100 px-2.5 py-1 text-[11px] font-bold text-slate-600">
                                                {f.badge}
                                            </span>
                                        </div>
                                        <h3 className="mt-5 text-lg font-extrabold text-[#131A38]">
                                            {f.title}
                                        </h3>
                                        <p className="mt-2 text-sm leading-relaxed text-slate-600">
                                            {f.description}
                                        </p>
                                    </article>
                                );
                            })}
                        </div>
                    </section>

                    {/* 3-Step Visual Onboarding Flow */}
                    <section className="border-y border-slate-200/80 bg-white py-16 sm:py-24">
                        <div className="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
                            <div className="mx-auto max-w-2xl text-center">
                                <span className="text-xs font-bold tracking-wider text-[#B7791F] uppercase">
                                    Cepat & Anti Ribet
                                </span>
                                <h2 className="mt-2 text-2xl font-extrabold tracking-tight text-[#131A38] sm:text-4xl">
                                    Mulai Pakai MejaKas dalam 3 Langkah
                                </h2>
                            </div>

                            <div className="mt-12 grid gap-8 md:grid-cols-3">
                                {STEPS.map((item) => (
                                    <div
                                        key={item.step}
                                        className="flex flex-col overflow-hidden rounded-2xl border border-slate-200/90 bg-[#F8FAFC]"
                                    >
                                        <div className="relative aspect-[16/10] w-full overflow-hidden bg-slate-100">
                                            <img
                                                src={item.image}
                                                alt={item.alt}
                                                loading="lazy"
                                                width={480}
                                                height={300}
                                                className="h-full w-full object-cover"
                                            />
                                            <span className="absolute top-3 left-3 inline-flex h-8 w-8 items-center justify-center rounded-xl bg-[#131A38] text-xs font-extrabold text-[#F4B942] shadow">
                                                {item.step}
                                            </span>
                                        </div>
                                        <div className="p-6">
                                            <h3 className="text-base font-extrabold text-[#131A38] sm:text-lg">
                                                {item.title}
                                            </h3>
                                            <p className="mt-2 text-sm leading-relaxed text-slate-600">
                                                {item.description}
                                            </p>
                                        </div>
                                    </div>
                                ))}
                            </div>
                        </div>
                    </section>

                    {/* Dedicated PPOB Showcase */}
                    <section
                        id="ppob"
                        className="mx-auto max-w-7xl px-4 py-16 sm:px-6 sm:py-24 lg:px-8"
                    >
                        <div className="overflow-hidden rounded-3xl bg-[#131A38] p-6 text-white shadow-xl sm:p-10 lg:p-12">
                            <div className="grid items-center gap-10 lg:grid-cols-12">
                                <div className="lg:col-span-5">
                                    <span className="inline-flex items-center gap-1.5 rounded-full bg-[#F4B942]/15 px-3 py-1 text-xs font-bold text-[#F4B942]">
                                        <Zap className="h-3.5 w-3.5" />
                                        Penghasilan Tambahan Toko
                                    </span>
                                    <h2 className="mt-4 text-2xl font-extrabold tracking-tight sm:text-3xl lg:text-4xl">
                                        Buka Layanan PPOB Langsung dari Kasir
                                    </h2>
                                    <p className="mt-4 text-sm leading-relaxed text-slate-300 sm:text-base">
                                        Layani pembelian Pulsa, Paket Data,
                                        Listrik PLN, Top-Up E-Wallet, Voucher
                                        Game, hingga cek & bayar tagihan{' '}
                                        <strong className="text-white">
                                            BPJS & PDAM
                                        </strong>
                                        . Atur margin keuntungan toko dan
                                        pembulatan harga secara otomatis.
                                    </p>

                                    <ul className="mt-6 space-y-2.5 text-sm text-slate-200">
                                        <li className="flex items-center gap-2.5">
                                            <Check className="h-4 w-4 shrink-0 text-[#F4B942]" />
                                            Atur margin untung sendiri +
                                            pembulatan otomatis Rp 500 / Rp
                                            1.000
                                        </li>
                                        <li className="flex items-center gap-2.5">
                                            <Check className="h-4 w-4 shrink-0 text-[#F4B942]" />
                                            Isi saldo dompet PPOB instan via
                                            QRIS & Virtual Account
                                        </li>
                                        <li className="flex items-center gap-2.5">
                                            <Check className="h-4 w-4 shrink-0 text-[#F4B942]" />
                                            Struk digital siap cetak & kirim ke
                                            pelanggan
                                        </li>
                                    </ul>

                                    <div className="mt-7">
                                        <Link
                                            href="/register"
                                            className="inline-flex items-center gap-2 rounded-xl bg-[#F4B942] px-5 py-3 text-sm font-extrabold text-[#131A38] transition hover:bg-[#f7c55c]"
                                        >
                                            Aktifkan PPOB di Toko Kamu
                                            <ArrowRight className="h-4 w-4" />
                                        </Link>
                                    </div>
                                </div>

                                <div className="lg:col-span-7">
                                    <div className="grid grid-cols-2 gap-3 sm:grid-cols-4 sm:gap-4">
                                        {PPOB_SERVICES.map((srv) => (
                                            <div
                                                key={srv.label}
                                                className="flex flex-col items-center justify-center rounded-2xl border border-white/10 bg-white/5 p-4 text-center backdrop-blur-sm transition hover:border-[#F4B942]/40 hover:bg-white/10"
                                            >
                                                <div className="flex h-14 w-14 items-center justify-center rounded-2xl bg-white p-2.5 shadow-sm">
                                                    <img
                                                        src={srv.icon}
                                                        alt={`Ikon layanan ${srv.label}`}
                                                        loading="lazy"
                                                        width={40}
                                                        height={40}
                                                        className="h-10 w-10 object-contain"
                                                    />
                                                </div>
                                                <span className="mt-3 text-xs font-bold text-white sm:text-sm">
                                                    {srv.label}
                                                </span>
                                            </div>
                                        ))}
                                    </div>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* Suitable for Business Types */}
                    <section className="mx-auto max-w-7xl px-4 pb-16 sm:px-6 sm:pb-24 lg:px-8">
                        <div className="mx-auto max-w-2xl text-center">
                            <h2 className="text-2xl font-extrabold tracking-tight text-[#131A38] sm:text-3xl">
                                Dirancang untuk Berbagai Jenis Usaha UMKM
                            </h2>
                            <p className="mt-2 text-sm text-slate-600 sm:text-base">
                                Ringan untuk warung kecil, cukup tangguh untuk
                                toko berkembang dengan banyak karyawan.
                            </p>
                        </div>

                        <div className="mt-10 grid gap-5 sm:grid-cols-2 lg:grid-cols-4">
                            {BUSINESS_TYPES.map((b) => {
                                const Icon = b.icon;
                                return (
                                    <div
                                        key={b.title}
                                        className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm"
                                    >
                                        <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-[#131A38] text-[#F4B942]">
                                            <Icon className="h-5 w-5" />
                                        </div>
                                        <h3 className="mt-4 text-base font-extrabold text-[#131A38]">
                                            {b.title}
                                        </h3>
                                        <p className="mt-1.5 text-sm leading-relaxed text-slate-600">
                                            {b.desc}
                                        </p>
                                    </div>
                                );
                            })}
                        </div>
                    </section>

                    {/* Pricing Section */}
                    <section
                        id="harga"
                        className="border-t border-slate-200/80 bg-white py-16 sm:py-24"
                    >
                        <div className="mx-auto max-w-5xl px-4 sm:px-6 lg:px-8">
                            <div className="mx-auto max-w-2xl text-center">
                                <span className="text-xs font-bold tracking-wider text-[#B7791F] uppercase">
                                    Harga Transparan
                                </span>
                                <h2 className="mt-2 text-2xl font-extrabold tracking-tight text-[#131A38] sm:text-4xl">
                                    Mulai Gratis, Upgrade Kapan Saja
                                </h2>
                                <p className="mt-3 text-sm text-slate-600 sm:text-base">
                                    Tidak ada biaya tersembunyi. Coba gratis{' '}
                                    {trialDays} hari dulu sebelum memutuskan.
                                </p>

                                {/* Billing Cycle Toggle */}
                                <div className="mt-7 inline-flex items-center rounded-2xl border border-slate-200 bg-slate-100 p-1">
                                    <button
                                        type="button"
                                        onClick={() =>
                                            setBillingCycle('monthly')
                                        }
                                        className={`rounded-xl px-4 py-2 text-xs font-bold transition sm:text-sm ${
                                            billingCycle === 'monthly'
                                                ? 'bg-white text-[#131A38] shadow-sm'
                                                : 'text-slate-600 hover:text-[#131A38]'
                                        }`}
                                    >
                                        Bulanan
                                    </button>
                                    <button
                                        type="button"
                                        onClick={() =>
                                            setBillingCycle('yearly')
                                        }
                                        className={`inline-flex items-center gap-1.5 rounded-xl px-4 py-2 text-xs font-bold transition sm:text-sm ${
                                            billingCycle === 'yearly'
                                                ? 'bg-[#131A38] text-white shadow-sm'
                                                : 'text-slate-600 hover:text-[#131A38]'
                                        }`}
                                    >
                                        Tahunan
                                        {yearlySavings > 0 && (
                                            <span className="rounded-full bg-[#F4B942] px-2 py-0.5 text-[10px] font-extrabold text-[#131A38]">
                                                Hemat{' '}
                                                {formatRupiah(yearlySavings)}
                                            </span>
                                        )}
                                    </button>
                                </div>
                            </div>

                            <div className="mt-10 grid gap-6 md:grid-cols-2">
                                {/* Free / Starter Card */}
                                <div className="flex flex-col justify-between rounded-3xl border border-slate-200 bg-[#F8FAFC] p-7">
                                    <div>
                                        <span className="inline-block rounded-full bg-slate-200/80 px-3 py-1 text-xs font-bold text-slate-700">
                                            Starter / Uji Coba
                                        </span>
                                        <h3 className="mt-4 text-xl font-extrabold text-[#131A38]">
                                            Gratis Mulai
                                        </h3>
                                        <div className="mt-3 flex items-baseline gap-1">
                                            <span className="text-4xl font-extrabold tracking-tight text-[#131A38]">
                                                Rp 0
                                            </span>
                                            <span className="text-sm font-medium text-slate-500">
                                                / {trialDays} hari uji coba
                                            </span>
                                        </div>
                                        <p className="mt-2 text-sm text-slate-600">
                                            Cocok untuk warung & toko baru yang
                                            ingin langsung mencoba kasir digital
                                            MejaKas.
                                        </p>

                                        <ul className="mt-6 space-y-3 text-sm text-slate-700">
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" />
                                                Hingga{' '}
                                                {limitProducts.toLocaleString(
                                                    'id-ID',
                                                )}{' '}
                                                produk aktif
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" />
                                                Hingga {limitStaff} akun
                                                karyawan / kasir
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" />
                                                Kasir Barcode, Kasbon & Tagih
                                                WhatsApp
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" />
                                                Akses penuh menu PPOB (margin
                                                platform Rp 400)
                                            </li>
                                        </ul>
                                    </div>

                                    <Link
                                        href="/register"
                                        className="mt-8 inline-flex w-full items-center justify-center rounded-xl border-2 border-[#131A38] bg-white px-5 py-3 text-sm font-extrabold text-[#131A38] transition hover:bg-slate-50"
                                    >
                                        Daftar Gratis Sekarang
                                    </Link>
                                </div>

                                {/* Pro Card */}
                                <div className="relative flex flex-col justify-between rounded-3xl border-2 border-[#131A38] bg-[#131A38] p-7 text-white shadow-xl">
                                    <span className="absolute -top-3.5 right-6 rounded-full bg-[#F4B942] px-3.5 py-1 text-xs font-extrabold text-[#131A38] shadow">
                                        Paling Populer
                                    </span>

                                    <div>
                                        <span className="inline-block rounded-full bg-white/10 px-3 py-1 text-xs font-bold text-[#F4B942]">
                                            MejaKas Pro
                                        </span>
                                        <h3 className="mt-4 text-xl font-extrabold text-white">
                                            Paket Pro UMKM
                                        </h3>
                                        <div className="mt-3 flex items-baseline gap-1.5">
                                            <span className="text-4xl font-extrabold tracking-tight text-white tabular-nums">
                                                {formatRupiah(
                                                    billingCycle === 'monthly'
                                                        ? monthlyPrice
                                                        : yearlyPrice,
                                                )}
                                            </span>
                                            <span className="text-sm font-medium text-slate-300">
                                                /{' '}
                                                {billingCycle === 'monthly'
                                                    ? 'bulan'
                                                    : 'tahun'}
                                            </span>
                                        </div>
                                        <p className="mt-2 text-sm text-slate-300">
                                            {billingCycle === 'yearly'
                                                ? `Setara ${formatRupiah(Math.round(yearlyPrice / 12))}/bulan — hemat 2 bulan langganan.`
                                                : 'Fleksibel bayar per bulan, bisa upgrade ke tahunan kapan saja.'}
                                        </p>

                                        <ul className="mt-6 space-y-3 text-sm text-slate-100">
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Semua fitur Starter tanpa batas
                                                harian
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                AI Kamera Foto Barang & Mode
                                                Offline Auto-Sync
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Promo & Voucher tersinkron
                                                otomatis ke Kasir
                                            </li>
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Biaya platform PPOB lebih hemat
                                                (hanya Rp 200/trx)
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
                                        className="mt-8 inline-flex w-full items-center justify-center gap-2 rounded-xl bg-[#F4B942] px-5 py-3 text-sm font-extrabold text-[#131A38] transition hover:bg-[#f7c55c]"
                                    >
                                        Mulai Uji Coba Pro {trialDays} Hari
                                        <ArrowRight className="h-4 w-4" />
                                    </Link>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* FAQ Section using Native Semantic <details> Accordion (Modern Web Guidance) */}
                    <section
                        id="faq"
                        aria-labelledby="faq-heading"
                        className="mk-faq mx-auto max-w-3xl px-4 py-16 sm:px-6 sm:py-24 lg:px-8"
                    >
                        <div className="text-center">
                            <span className="text-xs font-bold tracking-wider text-[#B7791F] uppercase">
                                Pertanyaan Umum
                            </span>
                            <h2
                                id="faq-heading"
                                className="mt-2 text-2xl font-extrabold tracking-tight text-[#131A38] sm:text-3xl"
                            >
                                Sering Ditanyakan Pemilik Toko
                            </h2>
                        </div>

                        <div className="mt-10 space-y-3">
                            {FAQS.map((item) => (
                                <details
                                    key={item.q}
                                    className="rounded-2xl border border-slate-200 bg-white px-5 py-4 shadow-sm"
                                >
                                    <summary className="text-sm font-bold text-[#131A38] sm:text-base">
                                        {item.q}
                                    </summary>
                                    <p className="mt-3 pl-7 text-sm leading-relaxed text-slate-600">
                                        {item.a}
                                    </p>
                                </details>
                            ))}
                        </div>
                    </section>

                    {/* Final CTA Banner */}
                    <section className="mx-auto max-w-7xl px-4 pb-16 sm:px-6 sm:pb-24 lg:px-8">
                        <div className="relative overflow-hidden rounded-3xl bg-gradient-to-r from-[#131A38] to-[#1D2856] px-6 py-10 text-white shadow-xl sm:px-12 sm:py-14">
                            <div className="grid items-center gap-8 md:grid-cols-12">
                                <div className="md:col-span-8">
                                    <div className="inline-flex items-center gap-2 text-xs font-bold text-[#F4B942]">
                                        <ShieldCheck className="h-4 w-4" />
                                        Siap dipakai hari ini juga
                                    </div>
                                    <h2 className="mt-2 text-2xl font-extrabold tracking-tight sm:text-3xl lg:text-4xl">
                                        Saatnya Toko Kamu Naik Kelas Bersama
                                        MejaKas.
                                    </h2>
                                    <p className="mt-3 max-w-xl text-sm text-slate-300 sm:text-base">
                                        Daftar gratis sekarang, rasakan cepatnya
                                        kasir offline-ready, AI Kamera Produk,
                                        dan layanan PPOB dalam satu genggaman.
                                    </p>
                                    <div className="mt-6 flex flex-wrap gap-3">
                                        <Link
                                            href={
                                                isLoggedIn
                                                    ? '/dashboard'
                                                    : '/register'
                                            }
                                            className="inline-flex items-center gap-2 rounded-xl bg-[#F4B942] px-6 py-3.5 text-sm font-extrabold text-[#131A38] transition hover:bg-[#f7c55c]"
                                        >
                                            {isLoggedIn
                                                ? 'Buka Dashboard'
                                                : 'Buat Akun Toko Gratis'}
                                            <ArrowRight className="h-4 w-4" />
                                        </Link>
                                        <Link
                                            href="/login"
                                            className="inline-flex items-center justify-center rounded-xl border border-white/25 px-5 py-3.5 text-sm font-bold text-white transition hover:bg-white/10"
                                        >
                                            Sudah Punya Akun? Masuk
                                        </Link>
                                    </div>
                                </div>

                                <div className="flex justify-center md:col-span-4 md:justify-end">
                                    <img
                                        src="/images/landing/capybara-hero.jpg"
                                        alt="Ilustrasi maskot MejaKas"
                                        loading="lazy"
                                        width={180}
                                        height={180}
                                        className="h-40 w-40 rounded-3xl border-4 border-white/15 bg-white object-cover shadow-2xl sm:h-44 sm:w-44"
                                    />
                                </div>
                            </div>
                        </div>
                    </section>
                </main>

                {/* Clean Footer */}
                <footer className="border-t border-slate-200 bg-white">
                    <div className="mx-auto max-w-7xl px-4 py-10 sm:px-6 lg:px-8">
                        <div className="flex flex-col items-start justify-between gap-8 md:flex-row md:items-center">
                            <div className="flex items-center gap-3">
                                <img
                                    src="/mejakas-terang.png"
                                    alt="Logo MejaKas"
                                    loading="lazy"
                                    width={36}
                                    height={36}
                                    className="h-9 w-9 rounded-xl object-contain"
                                />
                                <div>
                                    <div className="text-base font-extrabold text-[#131A38]">
                                        MejaKas
                                    </div>
                                    <div className="text-xs text-slate-500">
                                        Aplikasi Kasir POS, AI Kamera, Mode
                                        Offline & PPOB untuk UMKM Indonesia.
                                    </div>
                                </div>
                            </div>

                            <div className="flex flex-wrap items-center gap-x-6 gap-y-2 text-xs font-semibold text-slate-600 sm:text-sm">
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

                        <div className="mt-8 border-t border-slate-100 pt-6 text-center text-xs text-slate-400 sm:text-left">
                            © {new Date().getFullYear()} MejaKas. Seluruh hak
                            cipta dilindungi.
                        </div>
                    </div>
                </footer>
            </div>
        </>
    );
}

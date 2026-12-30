'use client';

import { Head, Link, usePage } from '@inertiajs/react';
import {
    ArrowRight,
    Check,
    Lock,
    Menu,
    MessageCircle,
    ScanBarcode,
    Smartphone,
    WifiOff,
    X,
} from 'lucide-react';
import { useEffect, useState } from 'react';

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

const HOME_ICONS = [
    { label: 'Katalog', src: '/images/landing/home/katalog.svg' },
    { label: 'Laporan', src: '/images/landing/home/laporan.svg' },
    { label: 'Shift', src: '/images/landing/home/shift.svg' },
    { label: 'Pelanggan', src: '/images/landing/home/pelanggan.svg' },
    { label: 'Promo', src: '/images/landing/home/promo.svg' },
    { label: 'Karyawan', src: '/images/landing/home/karyawan.svg' },
    { label: 'Stok', src: '/images/landing/home/stok.svg' },
    { label: 'Riwayat', src: '/images/landing/home/riwayat.svg' },
];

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

const CHART_BARS = [
    { label: 'Mei', height: 42, active: false },
    { label: 'Jun', height: 54, active: false },
    { label: 'Jul', height: 86, active: false },
    { label: 'Agu', height: 48, active: false },
    { label: 'Sep', height: 64, active: false },
    { label: 'Okt', height: 96, active: true },
];

const FAQS = [
    {
        q: 'Apakah harus beli mesin kasir khusus untuk memakai MejaKas?',
        a: 'Tidak. MejaKas berjalan di HP Android, iPhone, maupun browser laptop yang sudah kamu punya. Scan barcode langsung memakai kamera HP, dan struk bisa dicetak lewat printer thermal Bluetooth atau dikirim digital.',
    },
    {
        q: 'Bagaimana kalau sinyal di toko tiba-tiba mati saat ada pembeli?',
        a: 'Mode Offline Kasir langsung aktif. Transaksi tetap diproses, stok berkurang di perangkat, dan seluruh antrean transaksi otomatis terkirim ke server begitu internet kembali menyala.',
    },
    {
        q: 'Bagaimana cara kerja fitur Kasbon & Tagih WhatsApp?',
        a: 'Saat checkout, pilih Catat sebagai Kasbon lalu pilih pelanggan. Total piutang tampil otomatis di Home, dan kamu bisa kirim pengingat tagihan ke WhatsApp pelanggan dalam satu ketukan.',
    },
    {
        q: 'Bagaimana skema keuntungan dari layanan PPOB?',
        a: 'Kamu bebas atur margin keuntungan sendiri (misal Rp 1.500 atau Rp 2.000) plus pembulatan harga otomatis Rp 500/Rp 1.000. Isi saldo dompet PPOB instan via QRIS atau Virtual Account.',
    },
    {
        q: 'Apakah bisa mencoba gratis dulu sebelum berlangganan?',
        a: 'Bisa! Setiap toko baru langsung mendapatkan uji coba gratis selama 14 hari tanpa kartu kredit.',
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
    const [scrolled, setScrolled] = useState(false);
    const [billingCycle, setBillingCycle] = useState<'monthly' | 'yearly'>(
        'yearly',
    );

    const monthlyPrice = pricing?.monthly ?? 50000;
    const yearlyPrice = pricing?.yearly ?? 500000;
    const trialDays = pricing?.trial_days ?? 14;
    const limitProducts = pricing?.limit_products ?? 1300;
    const limitStaff = pricing?.limit_staff ?? 2;
    const yearlySavings = Math.max(0, monthlyPrice * 12 - yearlyPrice);

    useEffect(() => {
        const onScroll = () => setScrolled(window.scrollY > 120);
        window.addEventListener('scroll', onScroll, { passive: true });
        return () => window.removeEventListener('scroll', onScroll);
    }, []);

    return (
        <>
            <Head title="MejaKas — Aplikasi Kasir UMKM, Mode Offline, Kasbon WA & PPOB" />

            <div className="min-h-screen bg-[#F1F3F6] text-[#111827] antialiased selection:bg-[#F4B942]/40 selection:text-[#131A38]">
                {/* Sticky Scrolled Header (GoPay-style white bar on scroll) */}
                <header
                    className={`fixed inset-x-0 top-0 z-50 border-b border-slate-200/80 bg-white/95 backdrop-blur-md transition-all duration-300 ${
                        scrolled
                            ? 'translate-y-0 opacity-100 shadow-sm'
                            : 'pointer-events-none -translate-y-full opacity-0'
                    }`}
                >
                    <div className="mx-auto flex h-16 max-w-6xl items-center justify-between px-4 sm:px-6 lg:px-8">
                        <Link href="/" className="flex items-center gap-2.5">
                            <span className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-[#131A38] p-1">
                                <img
                                    src="/images/landing/logo-landing.png"
                                    alt="MejaKas"
                                    width={24}
                                    height={24}
                                    className="h-6 w-6 object-contain"
                                />
                            </span>
                            <span className="text-lg font-extrabold tracking-tight text-[#131A38]">
                                mejakas
                            </span>
                        </Link>

                        <nav
                            aria-label="Navigasi sticky"
                            className="hidden items-center gap-7 text-sm font-semibold text-slate-700 md:flex"
                        >
                            <a href="#kasir" className="hover:text-[#131A38]">
                                Kasir Offline
                            </a>
                            <a href="#ppob" className="hover:text-[#131A38]">
                                PPOB
                            </a>
                            <a href="#kasbon" className="hover:text-[#131A38]">
                                Kasbon WA
                            </a>
                            <a href="#harga" className="hover:text-[#131A38]">
                                Harga
                            </a>
                            <Link
                                href="/stores"
                                className="hover:text-[#131A38]"
                            >
                                Marketplace
                            </Link>
                        </nav>

                        <div className="flex items-center gap-2.5">
                            {!isLoggedIn && (
                                <Link
                                    href="/login"
                                    className="hidden rounded-full px-4 py-2 text-sm font-bold text-[#131A38] transition hover:bg-slate-100 sm:inline-flex"
                                >
                                    Masuk
                                </Link>
                            )}
                            <Link
                                href={isLoggedIn ? '/dashboard' : '/register'}
                                className="inline-flex items-center justify-center rounded-full bg-[#3F20FB] px-5 py-2.5 text-sm font-bold text-white shadow-sm transition hover:bg-[#3217D6]"
                            >
                                {isLoggedIn ? 'Dashboard' : 'Daftar Gratis'}
                            </Link>
                        </div>
                    </div>
                </header>

                {/* Main Modular Canvas Container */}
                <div className="mx-auto max-w-6xl px-3 pt-4 pb-16 sm:px-6 sm:pt-6 lg:px-8">
                    {/* Mobile Top Header (below lg) */}
                    <div className="mb-3 flex items-center justify-between rounded-full bg-white px-4 py-2.5 shadow-xs lg:hidden">
                        <Link href="/" className="flex items-center gap-2">
                            <span className="inline-flex h-7 w-7 items-center justify-center rounded-lg bg-[#131A38] p-1">
                                <img
                                    src="/images/landing/logo-landing.png"
                                    alt="MejaKas"
                                    width={20}
                                    height={20}
                                    className="h-5 w-5 object-contain"
                                />
                            </span>
                            <span className="text-base font-extrabold tracking-tight text-[#131A38]">
                                mejakas
                            </span>
                        </Link>

                        <div className="flex items-center gap-2">
                            <Link
                                href={isLoggedIn ? '/dashboard' : '/register'}
                                className="rounded-full bg-[#3F20FB] px-4 py-1.5 text-xs font-bold text-white"
                            >
                                {isLoggedIn ? 'Dashboard' : 'Daftar'}
                            </Link>
                            <button
                                type="button"
                                onClick={() => setMobileMenuOpen((v) => !v)}
                                aria-label="Buka menu"
                                aria-expanded={mobileMenuOpen}
                                className="inline-flex h-8 w-8 items-center justify-center rounded-full border border-slate-200 text-[#131A38]"
                            >
                                {mobileMenuOpen ? (
                                    <X className="h-4 w-4" />
                                ) : (
                                    <Menu className="h-4 w-4" />
                                )}
                            </button>
                        </div>
                    </div>

                    {mobileMenuOpen && (
                        <div className="mb-4 rounded-3xl bg-white p-4 shadow-md lg:hidden">
                            <nav className="flex flex-col gap-1 text-sm font-semibold text-slate-700">
                                {[
                                    ['#kasir', 'Kasir & Mode Offline'],
                                    ['#ppob', 'Layanan PPOB'],
                                    ['#kasbon', 'Kasbon & Tagih WA'],
                                    ['#fitur-lain', 'Pembayaran & Laporan'],
                                    ['#harga', 'Harga Paket'],
                                    ['#faq', 'FAQ'],
                                ].map(([href, label]) => (
                                    <a
                                        key={href}
                                        href={href}
                                        onClick={() => setMobileMenuOpen(false)}
                                        className="rounded-xl px-3 py-2.5 hover:bg-slate-50"
                                    >
                                        {label}
                                    </a>
                                ))}
                                <Link
                                    href="/stores"
                                    className="rounded-xl px-3 py-2.5 hover:bg-slate-50"
                                >
                                    Marketplace UMKM
                                </Link>
                            </nav>
                            {!isLoggedIn && (
                                <div className="mt-3 grid grid-cols-2 gap-2">
                                    <Link
                                        href="/login"
                                        className="rounded-full border border-slate-200 py-2.5 text-center text-sm font-bold text-[#131A38]"
                                    >
                                        Masuk
                                    </Link>
                                    <Link
                                        href="/register"
                                        className="rounded-full bg-[#3F20FB] py-2.5 text-center text-sm font-bold text-white"
                                    >
                                        Daftar Gratis
                                    </Link>
                                </div>
                            )}
                        </div>
                    )}

                    {/* ===================================================== */}
                    {/* 1. SIGNATURE GOPAY-STYLE NOTCHED HERO CARD            */}
                    {/* ===================================================== */}
                    <section className="relative">
                        {/* Desktop Notched Header Row seamlessly attached to Hero */}
                        <div className="hidden items-end justify-between lg:flex">
                            {/* Left Navy Brand Ear + Concave SVG Fillet */}
                            <div className="relative flex items-end">
                                <Link
                                    href="/"
                                    className="flex h-[74px] items-center gap-3 rounded-t-[32px] bg-[#131A38] px-8 text-white"
                                >
                                    <img
                                        src="/images/landing/logo-landing.png"
                                        alt="MejaKas"
                                        width={34}
                                        height={34}
                                        className="h-8 w-8 object-contain"
                                    />
                                    <span className="text-[22px] font-extrabold tracking-tight text-white">
                                        mejakas
                                    </span>
                                </Link>
                                {/* Smooth concave curve connecting ear to hero top */}
                                <svg
                                    width="36"
                                    height="36"
                                    viewBox="0 0 36 36"
                                    aria-hidden="true"
                                    className="block shrink-0 text-[#131A38]"
                                >
                                    <path
                                        d="M0 0 C0 20 16 36 36 36 L0 36 Z"
                                        fill="currentColor"
                                    />
                                </svg>
                            </div>

                            {/* Center Navigation Links floating on #F1F3F6 canvas */}
                            <nav
                                aria-label="Navigasi desktop"
                                className="flex h-[74px] items-center gap-8 text-[14px] font-semibold text-slate-800"
                            >
                                <a
                                    href="#kasir"
                                    className="transition-colors hover:text-[#3F20FB]"
                                >
                                    Produk
                                </a>
                                <a
                                    href="#ppob"
                                    className="transition-colors hover:text-[#3F20FB]"
                                >
                                    PPOB
                                </a>
                                <a
                                    href="#harga"
                                    className="transition-colors hover:text-[#3F20FB]"
                                >
                                    Harga
                                </a>
                                <Link
                                    href="/stores"
                                    className="transition-colors hover:text-[#3F20FB]"
                                >
                                    Marketplace
                                </Link>
                                <a
                                    href="#faq"
                                    className="transition-colors hover:text-[#3F20FB]"
                                >
                                    Bantuan
                                </a>
                            </nav>

                            {/* Right Electric Pill CTA */}
                            <div className="flex h-[74px] items-center gap-3">
                                {!isLoggedIn && (
                                    <Link
                                        href="/login"
                                        className="rounded-full px-4 py-2 text-sm font-bold text-[#131A38] transition hover:bg-slate-200/70"
                                    >
                                        Masuk
                                    </Link>
                                )}
                                <Link
                                    href={
                                        isLoggedIn ? '/dashboard' : '/register'
                                    }
                                    className="inline-flex h-12 items-center justify-center rounded-full bg-[#3F20FB] px-8 text-sm font-bold text-white shadow-sm transition hover:bg-[#3217D6]"
                                >
                                    {isLoggedIn ? 'Dashboard' : 'Daftar Gratis'}
                                </Link>
                            </div>
                        </div>

                        {/* Main Two-Tone Split Hero Body */}
                        <div className="relative overflow-hidden rounded-[32px] bg-[#131A38] text-white shadow-[0_24px_50px_-28px_rgba(19,26,56,0.38)] lg:rounded-tl-none lg:rounded-[36px]">
                            {/* Bottom MejaKas Gold Band (2-tone horizon) */}
                            <div
                                aria-hidden="true"
                                className="pointer-events-none absolute inset-x-0 bottom-0 h-[31%] bg-[#F4B942]"
                            />

                            <div className="relative z-10 grid items-center gap-10 px-6 pt-10 pb-8 sm:px-10 sm:pt-14 sm:pb-10 lg:grid-cols-12 lg:px-14 lg:pt-14 lg:pb-12">
                                {/* Left Hero Copy */}
                                <div className="lg:col-span-6">
                                    <h1 className="text-4xl leading-[1.08] font-black tracking-[-0.03em] text-white sm:text-5xl lg:text-[3.4rem]">
                                        Baru! Aplikasi MejaKas
                                    </h1>
                                    <p className="mt-4 max-w-md text-base leading-relaxed font-medium text-white/90 sm:text-lg">
                                        Aplikasi kasir ringan untuk jualan
                                        online maupun offline, catat kasbon WA,
                                        dan jualan PPOB. Coba gratis {trialDays}{' '}
                                        hari sekarang!
                                    </p>

                                    {/* Dual Black Action Badges (mirroring Google Play / App Store badges) */}
                                    <div className="mt-7 flex flex-wrap items-center gap-3">
                                        <Link
                                            href={
                                                isLoggedIn
                                                    ? '/dashboard'
                                                    : '/register'
                                            }
                                            className="inline-flex items-center gap-2.5 rounded-xl bg-black px-5 py-3 text-white shadow-md transition hover:bg-neutral-900"
                                        >
                                            <Smartphone className="h-5 w-5 text-[#F4B942]" />
                                            <div className="text-left leading-tight">
                                                <span className="block text-[10px] font-medium text-white/70">
                                                    MULAI GRATIS {trialDays} HARI
                                                </span>
                                                <span className="block text-sm font-extrabold">
                                                    {isLoggedIn
                                                        ? 'Buka Dashboard'
                                                        : 'Daftar Toko'}
                                                </span>
                                            </div>
                                        </Link>

                                        <Link
                                            href="/login"
                                            className="inline-flex items-center gap-2.5 rounded-xl bg-black/85 px-5 py-3 text-white ring-1 ring-white/20 transition hover:bg-black"
                                        >
                                            <ScanBarcode className="h-5 w-5 text-[#F4B942]" />
                                            <div className="text-left leading-tight">
                                                <span className="block text-[10px] font-medium text-white/70">
                                                    ANDROID, IOS & WEB
                                                </span>
                                                <span className="block text-sm font-extrabold">
                                                    Masuk Akun
                                                </span>
                                            </div>
                                        </Link>
                                    </div>

                                    {/* Bottom-left "mejakas aman" Trust Pill sitting inside the bright green bottom band */}
                                    <div className="mt-12 inline-flex items-center gap-2.5 rounded-full bg-white py-2 pr-5 pl-2.5 text-[#131A38] shadow-[0_10px_25px_-8px_rgba(0,0,0,0.22)] lg:mt-16">
                                        <span className="flex h-8 w-8 items-center justify-center rounded-full bg-[#131A38] text-[#F4B942]">
                                            <Lock className="h-4 w-4" />
                                        </span>
                                        <span className="text-base font-extrabold tracking-tight text-[#131A38]">
                                            mejakas{' '}
                                            <span className="font-semibold italic text-[#B7791F]">
                                                aman
                                            </span>
                                        </span>
                                    </div>
                                </div>

                                {/* Right Column: Tilted Realistic Smartphone Mockup */}
                                <div className="flex justify-center lg:col-span-6 lg:justify-end">
                                    <div className="relative py-2">
                                        {/* Realistic angled ground shadow on green floor */}
                                        <div
                                            aria-hidden="true"
                                            className="pointer-events-none absolute -right-4 bottom-2 h-4 w-44 rounded-full bg-black/30 blur-md"
                                        />

                                        {/* Tilted Smartphone Frame */}
                                        <div className="relative w-[275px] -rotate-6 rounded-[36px] border-[7px] border-[#0D111C] bg-[#F8FAFC] p-3 text-[#131A38] shadow-[0_30px_60px_-15px_rgba(0,0,0,0.5)] transition-transform duration-500 hover:rotate-0 sm:w-[300px] lg:-rotate-[10deg]">
                                            {/* Camera punch hole */}
                                            <div className="mx-auto mb-2.5 h-2.5 w-14 rounded-full bg-[#0D111C]" />

                                            {/* Real MejaKas Navy Omzet Card */}
                                            <div className="relative overflow-hidden rounded-2xl bg-[#131A38] p-3.5 text-white">
                                                <div className="relative z-10 max-w-[66%]">
                                                    <div className="text-[8.5px] font-bold tracking-wider text-white/65 uppercase">
                                                        OMZET HARI INI
                                                    </div>
                                                    <div className="mt-0.5 text-lg font-extrabold tracking-tight tabular-nums">
                                                        Rp 4.850.000
                                                    </div>
                                                    <div className="mt-1 h-[2.5px] w-7 rounded-full bg-[#F4B942]" />
                                                    <div className="mt-2 inline-block rounded-full bg-white/15 px-2 py-0.5 text-[8.5px] font-semibold">
                                                        Tunai • Rp 3,12 jt
                                                    </div>
                                                </div>

                                                <img
                                                    src="/images/landing/capybara-omzet.jpeg"
                                                    alt="Maskot Capybara MejaKas"
                                                    fetchPriority="high"
                                                    width={110}
                                                    height={110}
                                                    className="pointer-events-none absolute right-0 bottom-8 h-20 w-20 object-contain select-none"
                                                />

                                                <div className="relative z-10 mt-3 grid grid-cols-3 divide-x divide-white/15 border-t border-white/15 pt-2 text-[8.5px]">
                                                    <div>
                                                        <div className="text-white/60">
                                                            Trx
                                                        </div>
                                                        <div className="font-extrabold">
                                                            128
                                                        </div>
                                                    </div>
                                                    <div className="pl-2">
                                                        <div className="text-white/60">
                                                            Produk
                                                        </div>
                                                        <div className="font-extrabold">
                                                            462
                                                        </div>
                                                    </div>
                                                    <div className="pl-2">
                                                        <div className="text-white/60">
                                                            Tipis
                                                        </div>
                                                        <div className="font-extrabold text-[#F4B942]">
                                                            6
                                                        </div>
                                                    </div>
                                                </div>
                                            </div>

                                            {/* Real 8 Home SVG Icons Grid inside Hero Phone */}
                                            <div className="mt-3 grid grid-cols-4 gap-2">
                                                {HOME_ICONS.map((icon) => (
                                                    <div
                                                        key={icon.label}
                                                        className="flex flex-col items-center rounded-xl bg-white py-2 shadow-2xs"
                                                    >
                                                        <img
                                                            src={icon.src}
                                                            alt={icon.label}
                                                            width={22}
                                                            height={22}
                                                            className="h-5 w-5 object-contain"
                                                        />
                                                        <span className="mt-1 text-[8px] font-bold text-[#131A38]">
                                                            {icon.label}
                                                        </span>
                                                    </div>
                                                ))}
                                            </div>

                                            {/* Bottom Kasir Bar */}
                                            <div className="mt-3 flex items-center justify-between rounded-xl bg-[#F4B942] px-3 py-2 text-[#131A38]">
                                                <span className="text-[10px] font-extrabold">
                                                    Buka Kasir Cepat
                                                </span>
                                                <ArrowRight className="h-3.5 w-3.5" />
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </section>

                    <main className="mt-6 space-y-6 sm:mt-8 sm:space-y-8">
                        {/* ===================================================== */}
                        {/* 2. WHITE SPLIT CARD — KASIR & MODE OFFLINE (SCREEN 2) */}
                        {/* ===================================================== */}
                        <section
                            id="kasir"
                            className="overflow-hidden rounded-[36px] bg-white p-5 shadow-[0_12px_36px_-24px_rgba(15,23,42,0.12)] sm:p-8 lg:p-10"
                        >
                            <div className="grid items-center gap-8 lg:grid-cols-12 lg:gap-12">
                                {/* Left Pastel Blush Stage with Cropped Phone (exact GoPay Screen 2!) */}
                                <div className="lg:col-span-5">
                                    <div className="overflow-hidden rounded-[28px] bg-[#FFB8CE] px-6 pt-8 pb-0">
                                        <div className="mx-auto max-w-[270px] rounded-t-[32px] border-x-[6px] border-t-[6px] border-[#111827] bg-white px-4 pt-4 pb-6 shadow-xl">
                                            {/* Punch hole */}
                                            <div className="mx-auto mb-3 h-2 w-2 rounded-full bg-[#111827]" />

                                            <div className="flex items-center justify-between">
                                                <span className="text-xs font-extrabold text-[#131A38]">
                                                    Pesanan Aktif
                                                </span>
                                                <span className="inline-flex items-center gap-1 rounded-full bg-amber-100 px-2 py-0.5 text-[10px] font-bold text-amber-800">
                                                    <WifiOff className="h-2.5 w-2.5" />
                                                    Offline Siap
                                                </span>
                                            </div>

                                            <div className="mt-3 space-y-2 rounded-2xl bg-[#F8FAFC] p-3">
                                                <div className="flex items-center justify-between text-xs">
                                                    <div>
                                                        <div className="font-bold text-[#131A38]">
                                                            Beras Pandan 5kg
                                                        </div>
                                                        <div className="text-[10px] text-slate-500">
                                                            2 × Rp 74.000
                                                        </div>
                                                    </div>
                                                    <span className="font-extrabold text-[#131A38] tabular-nums">
                                                        Rp 148.000
                                                    </span>
                                                </div>
                                                <div className="border-t border-slate-200/80 pt-2 flex items-center justify-between text-xs">
                                                    <div>
                                                        <div className="font-bold text-[#131A38]">
                                                            Minyak Goreng 2L
                                                        </div>
                                                        <div className="text-[10px] text-slate-500">
                                                            1 × Rp 36.500
                                                        </div>
                                                    </div>
                                                    <span className="font-extrabold text-[#131A38] tabular-nums">
                                                        Rp 36.500
                                                    </span>
                                                </div>
                                            </div>

                                            <div className="mt-3 rounded-xl bg-emerald-50 px-3 py-2 text-[10.5px] font-semibold text-emerald-800">
                                                ✓ Tersimpan aman lokal ·
                                                Auto-sync saat sinyal kembali
                                            </div>

                                            <div className="mt-3 rounded-xl bg-[#131A38] py-2.5 text-center text-xs font-extrabold text-white">
                                                Konfirmasi Bayar · Rp 184.500
                                            </div>
                                        </div>
                                    </div>
                                </div>

                                {/* Right Bold Editorial Copy + Electric Pill CTA */}
                                <div className="px-2 lg:col-span-7 lg:pr-8">
                                    <h2 className="text-3xl leading-[1.12] font-black tracking-[-0.03em] text-[#111827] sm:text-4xl lg:text-[2.75rem]">
                                        Kasir tetap jalan, meski internet mati &
                                        auto-sync
                                    </h2>
                                    <p className="mt-4 max-w-lg text-base leading-relaxed text-slate-600">
                                        Scan barcode, terapkan Promo & Voucher
                                        otomatis, dan cetak struk hitungan
                                        detik. Saat Wi-Fi putus, transaksi tetap
                                        tersimpan aman lalu sinkron otomatis.
                                    </p>
                                    <div className="mt-7">
                                        <Link
                                            href="/register"
                                            className="inline-flex items-center gap-2 rounded-full bg-[#3F20FB] px-7 py-3.5 text-sm font-bold text-white shadow-sm transition hover:bg-[#3217D6]"
                                        >
                                            Coba Kasir Gratis
                                            <ArrowRight className="h-4 w-4" />
                                        </Link>
                                    </div>
                                </div>
                            </div>
                        </section>

                        {/* ===================================================== */}
                        {/* 3. FULL-WIDTH VIBRANT YELLOW PPOB BANNER (SCREEN 3A)  */}
                        {/* ===================================================== */}
                        <section
                            id="ppob"
                            className="overflow-hidden rounded-[36px] bg-[#FCE336] px-6 py-12 text-center text-[#111827] sm:px-10 sm:py-16"
                        >
                            <h2 className="text-3xl leading-tight font-black tracking-[-0.03em] text-[#111827] sm:text-4xl lg:text-[2.75rem]">
                                Jual apa aja pakai PPOB MejaKas
                            </h2>
                            <p className="mx-auto mt-3 max-w-xl text-sm leading-relaxed font-medium text-[#111827]/80 sm:text-base">
                                Mulai dari Pulsa, Paket Data, Token Listrik PLN,
                                E-Wallet, Voucher Game, BPJS hingga cek & bayar
                                tagihan PDAM—atur margin keuntungan sendiri!
                            </p>

                            {/* Centered Row of Real Custom PPOB Icons */}
                            <div className="mx-auto mt-8 flex max-w-3xl flex-wrap items-center justify-center gap-3 sm:gap-4">
                                {PPOB_SERVICES.map((srv) => (
                                    <div
                                        key={srv.label}
                                        className="flex flex-col items-center gap-1.5"
                                    >
                                        <div className="flex h-14 w-14 items-center justify-center rounded-2xl bg-white p-2.5 shadow-sm transition hover:-translate-y-0.5">
                                            <img
                                                src={srv.icon}
                                                alt={srv.label}
                                                loading="lazy"
                                                width={36}
                                                height={36}
                                                className="h-9 w-9 object-contain"
                                            />
                                        </div>
                                        <span className="text-[11px] font-bold text-[#131A38]">
                                            {srv.label}
                                        </span>
                                    </div>
                                ))}
                            </div>

                            <div className="mt-8">
                                <Link
                                    href="/register"
                                    className="inline-flex items-center gap-2 rounded-full bg-[#3F20FB] px-7 py-3.5 text-sm font-bold text-white shadow-sm transition hover:bg-[#3217D6]"
                                >
                                    Aktifkan PPOB Sekarang
                                    <ArrowRight className="h-4 w-4" />
                                </Link>
                            </div>
                        </section>

                        {/* ===================================================== */}
                        {/* 4. TWO-TONE NAVY + GOLD KASBON BANNER (SCREEN 3B)     */}
                        {/* ===================================================== */}
                        <section
                            id="kasbon"
                            className="relative overflow-hidden rounded-[36px] bg-[#131A38] text-white"
                        >
                            {/* Right Vertical Gold Block */}
                            <div
                                aria-hidden="true"
                                className="pointer-events-none absolute inset-y-0 right-0 hidden w-[36%] bg-[#F4B942] lg:block"
                            />

                            <div className="relative z-10 grid items-center gap-8 px-6 py-10 sm:px-10 sm:py-14 lg:grid-cols-12 lg:px-14">
                                <div className="lg:col-span-7">
                                    <h2 className="text-3xl leading-[1.12] font-black tracking-[-0.03em] text-white sm:text-4xl lg:text-[2.75rem]">
                                        Catat kasbon rapi & tagih cepat lewat
                                        WhatsApp
                                    </h2>
                                    <p className="mt-4 max-w-md text-base leading-relaxed font-medium text-white/80">
                                        Total piutang pelanggan langsung tampil
                                        di halaman Home. Kirim pesan pengingat
                                        tagihan sopan ke WhatsApp hanya dalam 1
                                        klik.
                                    </p>
                                    <div className="mt-7">
                                        <Link
                                            href="/register"
                                            className="inline-flex items-center gap-2 rounded-full bg-[#F4B942] px-7 py-3.5 text-sm font-extrabold text-[#131A38] shadow-sm transition hover:bg-[#f6c45b]"
                                        >
                                            Coba Fitur Kasbon
                                            <ArrowRight className="h-4 w-4" />
                                        </Link>
                                    </div>
                                </div>

                                {/* Right Floating Kasbon Stack */}
                                <div className="lg:col-span-5">
                                    <div className="mx-auto max-w-sm space-y-3">
                                        {[
                                            {
                                                name: 'Ibu Wartini · Warung Sebelah',
                                                amount: 'Rp 285.000',
                                                meta: 'Jatuh tempo besok',
                                            },
                                            {
                                                name: 'Pak Hendra · Bengkel',
                                                amount: 'Rp 210.000',
                                                meta: '2 catatan kasbon',
                                            },
                                            {
                                                name: 'Mbak Rina · Kos Melati',
                                                amount: 'Rp 145.000',
                                                meta: 'Dicatat kemarin',
                                            },
                                        ].map((item) => (
                                            <div
                                                key={item.name}
                                                className="flex items-center justify-between gap-3 rounded-2xl bg-white px-4 py-3.5 shadow-lg"
                                            >
                                                <div className="min-w-0">
                                                    <div className="truncate text-xs font-extrabold text-[#131A38]">
                                                        {item.name}
                                                    </div>
                                                    <div className="text-[11px] text-slate-500">
                                                        {item.meta} ·{' '}
                                                        <strong className="text-[#131A38]">
                                                            {item.amount}
                                                        </strong>
                                                    </div>
                                                </div>
                                                <span className="inline-flex shrink-0 items-center gap-1 rounded-full bg-[#E7F7EE] px-3 py-1.5 text-[11px] font-extrabold text-[#0B7A43]">
                                                    <MessageCircle className="h-3.5 w-3.5" />
                                                    Tagih WA
                                                </span>
                                            </div>
                                        ))}
                                    </div>
                                </div>
                            </div>
                        </section>

                        {/* ===================================================== */}
                        {/* 5. CENTERED HEADING + 2-COL PHONE CARDS (SCREEN 4!)   */}
                        {/* ===================================================== */}
                        <section id="fitur-lain" className="pt-8 sm:pt-12">
                            <h2 className="mx-auto max-w-3xl text-center text-3xl leading-tight font-black tracking-[-0.03em] text-[#111827] sm:text-4xl lg:text-[2.85rem]">
                                Aplikasi kasir untuk semua kebutuhan tokomu
                            </h2>

                            <div className="mt-8 grid gap-6 md:grid-cols-2">
                                {/* Left Card: Text Top + Phone Bottom on Cyan Stage */}
                                <div className="flex flex-col justify-between overflow-hidden rounded-[36px] bg-white p-6 shadow-[0_12px_36px_-24px_rgba(15,23,42,0.12)] sm:p-8">
                                    <div>
                                        <h3 className="text-2xl font-extrabold tracking-tight text-[#111827] sm:text-[1.7rem]">
                                            Berbagai metode pembayaran
                                        </h3>
                                        <p className="mt-2.5 text-sm leading-relaxed text-slate-600 sm:text-base">
                                            Terima Tunai, QRIS, Transfer Bank,
                                            Promo/Voucher otomatis, sampai
                                            Kasbon dalam satu layar checkout.
                                        </p>
                                        <div className="mt-5">
                                            <Link
                                                href="/register"
                                                className="inline-flex items-center gap-2 rounded-full bg-[#3F20FB] px-6 py-3 text-sm font-bold text-white transition hover:bg-[#3217D6]"
                                            >
                                                Mulai Gratis
                                                <ArrowRight className="h-4 w-4" />
                                            </Link>
                                        </div>
                                    </div>

                                    {/* Bottom Colored Stage with Phone */}
                                    <div className="mt-8 overflow-hidden rounded-[28px] bg-[#131A38] px-6 pt-7 pb-0">
                                        <div className="mx-auto max-w-[260px] rounded-t-[28px] border-x-[6px] border-t-[6px] border-[#111827] bg-white px-4 pt-4 pb-5 shadow-xl">
                                            <div className="mx-auto mb-3 h-2 w-2 rounded-full bg-[#111827]" />
                                            <div className="text-xs font-extrabold text-[#131A38]">
                                                Metode Pembayaran
                                            </div>
                                            <div className="mt-3 space-y-2">
                                                {[
                                                    {
                                                        name: 'Tunai (Cash)',
                                                        tag: 'Utama',
                                                        sub: 'Hitung kembalian otomatis',
                                                    },
                                                    {
                                                        name: 'QRIS & Transfer',
                                                        tag: 'Instan',
                                                        sub: 'Tercatat rapi di arus kas',
                                                    },
                                                    {
                                                        name: 'Catat sebagai Kasbon',
                                                        tag: 'Piutang',
                                                        sub: 'Terhubung ke Tagih WA',
                                                    },
                                                ].map((m) => (
                                                    <div
                                                        key={m.name}
                                                        className="flex items-center justify-between rounded-xl border border-slate-100 bg-[#F8FAFC] px-3 py-2.5"
                                                    >
                                                        <div>
                                                            <div className="text-[11.5px] font-bold text-[#131A38]">
                                                                {m.name}
                                                            </div>
                                                            <div className="text-[9.5px] text-slate-500">
                                                                {m.sub}
                                                            </div>
                                                        </div>
                                                        <span className="rounded-full bg-[#131A38]/8 px-2 py-0.5 text-[9px] font-bold text-[#131A38]">
                                                            {m.tag}
                                                        </span>
                                                    </div>
                                                ))}
                                            </div>
                                        </div>
                                    </div>
                                </div>

                                {/* Right Card: Phone Top on Bright Emerald Stage + Text Bottom (Exact GoPay Mirror!) */}
                                <div className="flex flex-col justify-between overflow-hidden rounded-[36px] bg-white p-6 shadow-[0_12px_36px_-24px_rgba(15,23,42,0.12)] sm:p-8">
                                    {/* Top Colored Stage with Phone */}
                                    <div className="overflow-hidden rounded-[28px] bg-[#F4B942] px-6 pt-0 pb-7">
                                        <div className="mx-auto max-w-[260px] rounded-b-[28px] border-x-[6px] border-b-[6px] border-[#111827] bg-white px-4 pt-5 pb-5 shadow-xl">
                                            <div className="text-center">
                                                <div className="text-[10px] font-semibold text-slate-500">
                                                    Laporan Omzet Bulanan
                                                </div>
                                                <div className="mt-0.5 text-xl font-black tracking-tight text-[#131A38] tabular-nums">
                                                    Rp 28.450.000
                                                </div>
                                            </div>

                                            {/* Clean Bar Chart mirroring GoPay Screen 4 */}
                                            <div className="mt-5 flex h-28 items-end justify-between gap-2 px-1">
                                                {CHART_BARS.map((bar) => (
                                                    <div
                                                        key={bar.label}
                                                        className="flex flex-1 flex-col items-center gap-1.5"
                                                    >
                                                        <div
                                                            style={{
                                                                height: `${bar.height}px`,
                                                            }}
                                                            className={`w-full rounded-t-lg ${
                                                                bar.active
                                                                    ? 'bg-[#131A38]'
                                                                    : 'bg-[#7AD6EE]'
                                                            }`}
                                                        />
                                                        <span className="text-[9px] font-bold text-slate-500">
                                                            {bar.label}
                                                        </span>
                                                    </div>
                                                ))}
                                            </div>

                                            <div className="mt-3 flex items-center justify-between rounded-xl bg-[#F8FAFC] px-3 py-2 text-[10px]">
                                                <span className="font-semibold text-slate-500">
                                                    Stok Menipis
                                                </span>
                                                <span className="font-extrabold text-[#D97706]">
                                                    6 produk perlu restok
                                                </span>
                                            </div>
                                        </div>
                                    </div>

                                    <div className="mt-7">
                                        <h3 className="text-2xl font-extrabold tracking-tight text-[#111827] sm:text-[1.7rem]">
                                            Laporan omzet & stok real-time
                                        </h3>
                                        <p className="mt-2.5 text-sm leading-relaxed text-slate-600 sm:text-base">
                                            Pemasukan harian, shift karyawan,
                                            dan peringatan stok menipis tercatat
                                            otomatis—bisa dipantau kapan saja
                                            dari HP pemilik toko.
                                        </p>
                                        <div className="mt-5">
                                            <a
                                                href="#harga"
                                                className="inline-flex items-center gap-2 rounded-full bg-[#3F20FB] px-6 py-3 text-sm font-bold text-white transition hover:bg-[#3217D6]"
                                            >
                                                Lihat Harga Paket
                                                <ArrowRight className="h-4 w-4" />
                                            </a>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </section>

                        {/* ===================================================== */}
                        {/* 6. MODULAR PRICING CARD (GOPAY ROUNDED STYLE)         */}
                        {/* ===================================================== */}
                        <section
                            id="harga"
                            className="rounded-[36px] bg-white p-6 shadow-[0_12px_36px_-24px_rgba(15,23,42,0.12)] sm:p-10"
                        >
                            <div className="flex flex-col justify-between gap-5 md:flex-row md:items-end">
                                <div>
                                    <h2 className="text-3xl font-black tracking-[-0.03em] text-[#111827] sm:text-4xl">
                                        Harga jelas, mulai gratis
                                    </h2>
                                    <p className="mt-2 text-sm text-slate-600 sm:text-base">
                                        Uji coba gratis {trialDays} hari tanpa
                                        kartu kredit. Upgrade kapan saja.
                                    </p>
                                </div>

                                <div className="inline-flex self-start rounded-full bg-[#F1F3F6] p-1">
                                    <button
                                        type="button"
                                        onClick={() =>
                                            setBillingCycle('monthly')
                                        }
                                        className={`rounded-full px-5 py-2 text-xs font-bold transition ${
                                            billingCycle === 'monthly'
                                                ? 'bg-white text-[#131A38] shadow-xs'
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
                                        className={`inline-flex items-center gap-1.5 rounded-full px-5 py-2 text-xs font-bold transition ${
                                            billingCycle === 'yearly'
                                                ? 'bg-[#131A38] text-white'
                                                : 'text-slate-600 hover:text-[#131A38]'
                                        }`}
                                    >
                                        Tahunan
                                        {yearlySavings > 0 && (
                                            <span className="rounded-full bg-[#F4B942] px-2 py-0.5 text-[10px] font-extrabold text-[#131A38]">
                                                Hemat 2 bln
                                            </span>
                                        )}
                                    </button>
                                </div>
                            </div>

                            <div className="mt-8 grid gap-6 md:grid-cols-2">
                                {/* Starter */}
                                <div className="flex flex-col justify-between rounded-[28px] bg-[#F1F3F6] p-7">
                                    <div>
                                        <span className="inline-block rounded-full bg-white px-3.5 py-1 text-xs font-bold text-[#131A38]">
                                            Starter · Uji Coba
                                        </span>
                                        <div className="mt-4 flex items-baseline gap-1.5">
                                            <span className="text-4xl font-black tracking-tight text-[#131A38]">
                                                Rp 0
                                            </span>
                                            <span className="text-sm text-slate-500">
                                                / {trialDays} hari pertama
                                            </span>
                                        </div>
                                        <ul className="mt-6 space-y-2.5 text-sm font-medium text-slate-700">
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
                                                Menu PPOB lengkap (platform fee
                                                Rp 400/trx)
                                            </li>
                                        </ul>
                                    </div>

                                    <Link
                                        href="/register"
                                        className="mt-8 inline-flex w-full items-center justify-center rounded-full bg-[#131A38] px-6 py-3.5 text-sm font-bold text-white transition hover:bg-[#1E2852]"
                                    >
                                        Daftar Gratis Sekarang
                                    </Link>
                                </div>

                                {/* Pro */}
                                <div className="flex flex-col justify-between rounded-[28px] bg-[#131A38] p-7 text-white">
                                    <div>
                                        <span className="inline-block rounded-full bg-[#F4B942] px-3.5 py-1 text-xs font-extrabold text-[#131A38]">
                                            MejaKas Pro
                                        </span>
                                        <div className="mt-4 flex items-baseline gap-1.5">
                                            <span className="text-4xl font-black tracking-tight text-white tabular-nums">
                                                {formatRupiah(
                                                    billingCycle === 'monthly'
                                                        ? monthlyPrice
                                                        : yearlyPrice,
                                                )}
                                            </span>
                                            <span className="text-sm text-white/70">
                                                /{' '}
                                                {billingCycle === 'monthly'
                                                    ? 'bulan'
                                                    : 'tahun'}
                                            </span>
                                        </div>
                                        <p className="mt-1.5 text-xs text-white/70">
                                            {billingCycle === 'yearly'
                                                ? `Setara ${formatRupiah(Math.round(yearlyPrice / 12))}/bulan — hemat ${formatRupiah(yearlySavings)} per tahun.`
                                                : 'Fleksibel bayar per bulan, bebas berhenti kapan saja.'}
                                        </p>

                                        <ul className="mt-5 space-y-2.5 text-sm font-medium text-white/90">
                                            <li className="flex items-start gap-2.5">
                                                <Check className="mt-0.5 h-4 w-4 shrink-0 text-[#F4B942]" />
                                                Semua fitur Kasir, Mode Offline
                                                & Kasbon WA penuh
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
                                        className="mt-8 inline-flex w-full items-center justify-center gap-2 rounded-full bg-[#3F20FB] px-6 py-3.5 text-sm font-bold text-white transition hover:bg-[#3217D6]"
                                    >
                                        Coba Pro Gratis {trialDays} Hari
                                        <ArrowRight className="h-4 w-4" />
                                    </Link>
                                </div>
                            </div>
                        </section>

                        {/* ===================================================== */}
                        {/* 7. FAQ ACCORDION CARD (Native <details>, MWG)         */}
                        {/* ===================================================== */}
                        <section
                            id="faq"
                            aria-labelledby="faq-heading"
                            className="mk-faq rounded-[36px] bg-white p-6 shadow-[0_12px_36px_-24px_rgba(15,23,42,0.12)] sm:p-10"
                        >
                            <div className="grid gap-8 lg:grid-cols-12">
                                <div className="lg:col-span-4">
                                    <h2
                                        id="faq-heading"
                                        className="text-2xl font-black tracking-[-0.03em] text-[#111827] sm:text-3xl"
                                    >
                                        Pertanyaan yang sering muncul
                                    </h2>
                                    <p className="mt-2.5 text-sm leading-relaxed text-slate-600">
                                        Semua yang perlu kamu tahu sebelum mulai
                                        pakai MejaKas di toko.
                                    </p>
                                </div>

                                <div className="divide-y divide-slate-200 lg:col-span-8">
                                    {FAQS.map((item) => (
                                        <details
                                            key={item.q}
                                            className="py-4 first:pt-0 last:pb-0"
                                        >
                                            <summary className="text-sm font-bold text-[#131A38] sm:text-base">
                                                {item.q}
                                            </summary>
                                            <p className="mt-2.5 pl-7 text-sm leading-relaxed text-slate-600">
                                                {item.a}
                                            </p>
                                        </details>
                                    ))}
                                </div>
                            </div>
                        </section>
                    </main>

                    {/* ===================================================== */}
                    {/* 8. PRE-FOOTER DOWNLOAD / CTA CARD (GOPAY REFERENCE)   */}
                    {/* ===================================================== */}
                    <section className="mt-6 overflow-hidden rounded-[36px] bg-white px-6 pt-10 pb-0 shadow-[0_12px_36px_-24px_rgba(15,23,42,0.12)] sm:mt-8 sm:px-10 sm:pt-12 lg:px-14">
                        <div className="grid items-center gap-8 lg:grid-cols-12">
                            <div className="pb-10 lg:col-span-7 lg:pb-12">
                                <h2 className="text-3xl leading-[1.12] font-black tracking-[-0.03em] text-[#111827] sm:text-4xl lg:text-[2.6rem]">
                                    Baru! Aplikasi MejaKas untuk tokomu
                                </h2>
                                <p className="mt-3.5 max-w-lg text-base leading-relaxed text-slate-600">
                                    Catat transaksi kasir walau offline, kelola
                                    stok & kasbon WA, sampai jualan PPOB dengan
                                    aman. Mulai pakai aplikasinya sekarang!
                                </p>

                                <div className="mt-7 flex flex-wrap items-center gap-3">
                                    <Link
                                        href={
                                            isLoggedIn
                                                ? '/dashboard'
                                                : '/register'
                                        }
                                        className="inline-flex items-center gap-2.5 rounded-xl bg-black px-5 py-3 text-white shadow-sm transition hover:bg-neutral-800"
                                    >
                                        <Smartphone className="h-5 w-5 text-[#F4B942]" />
                                        <div className="text-left leading-tight">
                                            <span className="block text-[10px] font-medium text-white/70">
                                                GRATIS {trialDays} HARI
                                            </span>
                                            <span className="block text-sm font-extrabold">
                                                {isLoggedIn
                                                    ? 'Buka Dashboard'
                                                    : 'Daftar Toko'}
                                            </span>
                                        </div>
                                    </Link>

                                    <Link
                                        href="/login"
                                        className="inline-flex items-center gap-2.5 rounded-xl bg-black px-5 py-3 text-white shadow-sm transition hover:bg-neutral-800"
                                    >
                                        <ScanBarcode className="h-5 w-5 text-[#F4B942]" />
                                        <div className="text-left leading-tight">
                                            <span className="block text-[10px] font-medium text-white/70">
                                                ANDROID, IOS & WEB
                                            </span>
                                            <span className="block text-sm font-extrabold">
                                                Masuk Akun
                                            </span>
                                        </div>
                                    </Link>
                                </div>
                            </div>

                            {/* Right Tilted Cropped Phone (mirroring GoPay Pre-Footer!) */}
                            <div className="flex justify-center lg:col-span-5 lg:justify-end">
                                <div className="-mb-12 w-[235px] rotate-[10deg] rounded-t-[32px] border-x-[6px] border-t-[6px] border-[#111827] bg-[#F8FAFC] p-3 pb-14 text-[#131A38] shadow-2xl sm:w-[255px]">
                                    <div className="mx-auto mb-2 h-2 w-12 rounded-full bg-[#111827]" />
                                    <div className="rounded-2xl bg-[#131A38] p-3 text-white">
                                        <div className="text-[8px] font-bold tracking-wider text-white/65 uppercase">
                                            OMZET HARI INI
                                        </div>
                                        <div className="mt-0.5 text-base font-extrabold tabular-nums">
                                            Rp 4.850.000
                                        </div>
                                        <div className="mt-1 h-[2px] w-6 rounded-full bg-[#F4B942]" />
                                    </div>
                                    <div className="mt-2.5 grid grid-cols-4 gap-1.5">
                                        {HOME_ICONS.map((icon) => (
                                            <div
                                                key={`ft-${icon.label}`}
                                                className="flex flex-col items-center rounded-lg bg-white py-1.5 shadow-2xs"
                                            >
                                                <img
                                                    src={icon.src}
                                                    alt={icon.label}
                                                    loading="lazy"
                                                    width={18}
                                                    height={18}
                                                    className="h-4 w-4 object-contain"
                                                />
                                                <span className="mt-0.5 text-[7px] font-bold text-[#131A38]">
                                                    {icon.label}
                                                </span>
                                            </div>
                                        ))}
                                    </div>
                                </div>
                            </div>
                        </div>
                    </section>

                    {/* ===================================================== */}
                    {/* 9. MULTI-COLUMN DARK NAVY FOOTER CARD (GOPAY STYLE)   */}
                    {/* ===================================================== */}
                    <footer className="mt-6 rounded-[36px] bg-[#131A38] px-6 py-12 text-white sm:mt-8 sm:px-10 sm:py-14 lg:px-14">
                        <div className="grid gap-10 sm:grid-cols-2 lg:grid-cols-12">
                            {/* Column 1: Brand, Contact & Social Icons */}
                            <div className="lg:col-span-3">
                                <Link
                                    href="/"
                                    className="inline-flex items-center gap-2.5"
                                >
                                    <img
                                        src="/images/landing/logo-landing.png"
                                        alt="MejaKas"
                                        loading="lazy"
                                        width={34}
                                        height={34}
                                        className="h-8 w-8 object-contain"
                                    />
                                    <span className="text-2xl font-extrabold tracking-tight text-white">
                                        mejakas
                                    </span>
                                </Link>

                                <div className="mt-4 space-y-1 text-xs text-white/75">
                                    <p>Layanan UMKM: mejakas.com</p>
                                    <p>
                                        <a
                                            href="mailto:support@mejakas.com"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            support@mejakas.com
                                        </a>
                                    </p>
                                </div>

                                {/* Social Icons Row */}
                                <div className="mt-5 flex items-center gap-3 text-white/85">
                                    <a
                                        href="https://mejakas.com"
                                        aria-label="Instagram MejaKas"
                                        className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-white/10 transition hover:bg-[#F4B942] hover:text-[#131A38]"
                                    >
                                        <svg
                                            viewBox="0 0 24 24"
                                            className="h-4 w-4 fill-current"
                                            aria-hidden="true"
                                        >
                                            <path d="M7.75 2h8.5A5.75 5.75 0 0 1 22 7.75v8.5A5.75 5.75 0 0 1 16.25 22h-8.5A5.75 5.75 0 0 1 2 16.25v-8.5A5.75 5.75 0 0 1 7.75 2Zm0 1.8A3.95 3.95 0 0 0 3.8 7.75v8.5a3.95 3.95 0 0 0 3.95 3.95h8.5a3.95 3.95 0 0 0 3.95-3.95v-8.5a3.95 3.95 0 0 0-3.95-3.95h-8.5ZM12 7a5 5 0 1 1 0 10 5 5 0 0 1 0-10Zm0 1.8a3.2 3.2 0 1 0 0 6.4 3.2 3.2 0 0 0 0-6.4Zm5.25-2.35a1.15 1.15 0 1 1 0 2.3 1.15 1.15 0 0 1 0-2.3Z" />
                                        </svg>
                                    </a>
                                    <a
                                        href="https://mejakas.com"
                                        aria-label="Facebook MejaKas"
                                        className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-white/10 transition hover:bg-[#F4B942] hover:text-[#131A38]"
                                    >
                                        <svg
                                            viewBox="0 0 24 24"
                                            className="h-4 w-4 fill-current"
                                            aria-hidden="true"
                                        >
                                            <path d="M13.5 21v-7.5h2.55l.4-3h-2.95V8.6c0-.87.24-1.46 1.49-1.46H16.6V4.45c-.28-.04-1.24-.12-2.36-.12-2.34 0-3.94 1.43-3.94 4.05v2.12H7.7v3h2.6V21h3.2Z" />
                                        </svg>
                                    </a>
                                    <a
                                        href="https://mejakas.com"
                                        aria-label="YouTube MejaKas"
                                        className="inline-flex h-8 w-8 items-center justify-center rounded-lg bg-white/10 transition hover:bg-[#F4B942] hover:text-[#131A38]"
                                    >
                                        <svg
                                            viewBox="0 0 24 24"
                                            className="h-4 w-4 fill-current"
                                            aria-hidden="true"
                                        >
                                            <path d="M21.58 7.19a2.75 2.75 0 0 0-1.94-1.95C17.93 4.78 12 4.78 12 4.78s-5.93 0-7.64.46a2.75 2.75 0 0 0-1.94 1.95A28.7 28.7 0 0 0 2 12a28.7 28.7 0 0 0 .42 4.81 2.75 2.75 0 0 0 1.94 1.95c1.71.46 7.64.46 7.64.46s5.93 0 7.64-.46a2.75 2.75 0 0 0 1.94-1.95A28.7 28.7 0 0 0 22 12a28.7 28.7 0 0 0-.42-4.81ZM10 15.15V8.85L15.45 12 10 15.15Z" />
                                        </svg>
                                    </a>
                                </div>
                            </div>

                            {/* Column 2: Produk */}
                            <div className="lg:col-span-2">
                                <h3 className="text-sm font-extrabold text-white">
                                    Produk
                                </h3>
                                <ul className="mt-4 space-y-2.5 text-xs text-white/75">
                                    <li>
                                        <a
                                            href="#kasir"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Kasir & Mode Offline
                                        </a>
                                    </li>
                                    <li>
                                        <a
                                            href="#ppob"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Pulsa & PPOB
                                        </a>
                                    </li>
                                    <li>
                                        <a
                                            href="#kasbon"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Kasbon & Tagih WA
                                        </a>
                                    </li>
                                    <li>
                                        <a
                                            href="#fitur-lain"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Metode Pembayaran
                                        </a>
                                    </li>
                                    <li>
                                        <a
                                            href="#fitur-lain"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Laporan & Stok
                                        </a>
                                    </li>
                                </ul>
                            </div>

                            {/* Column 3: Untuk Toko */}
                            <div className="lg:col-span-2">
                                <h3 className="text-sm font-extrabold text-white">
                                    Untuk Toko
                                </h3>
                                <ul className="mt-4 space-y-2.5 text-xs text-white/75">
                                    <li>
                                        <Link
                                            href="/register"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Daftar Toko Gratis
                                        </Link>
                                    </li>
                                    <li>
                                        <Link
                                            href="/login"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Masuk Dashboard
                                        </Link>
                                    </li>
                                    <li>
                                        <a
                                            href="#harga"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Harga Paket Pro
                                        </a>
                                    </li>
                                    <li>
                                        <Link
                                            href="/stores"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Marketplace UMKM
                                        </Link>
                                    </li>
                                </ul>
                            </div>

                            {/* Column 4: Lainnya */}
                            <div className="lg:col-span-2">
                                <h3 className="text-sm font-extrabold text-white">
                                    Lainnya
                                </h3>
                                <ul className="mt-4 space-y-2.5 text-xs text-white/75">
                                    <li>
                                        <a
                                            href="#faq"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Bantuan & FAQ
                                        </a>
                                    </li>
                                    <li>
                                        <Link
                                            href="/privacy-policy"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Kebijakan Privasi
                                        </Link>
                                    </li>
                                    <li>
                                        <Link
                                            href="/delete-account"
                                            className="transition hover:text-[#F4B942]"
                                        >
                                            Hapus Akun
                                        </Link>
                                    </li>
                                </ul>
                            </div>

                            {/* Column 5: Hubungi Kami */}
                            <div className="lg:col-span-3">
                                <h3 className="text-sm font-extrabold text-white">
                                    Hubungi Kami
                                </h3>
                                <div className="mt-4 space-y-2.5 text-xs leading-relaxed text-white/75">
                                    <p>
                                        Tim Dukungan MejaKas UMKM Indonesia.
                                        Siap membantu aktivasi toko, pengaturan
                                        kasir, dan layanan PPOB.
                                    </p>
                                    <p className="font-semibold text-white/90">
                                        Senin – Minggu · 08.00 – 21.00 WIB
                                    </p>
                                    <p>
                                        <a
                                            href="mailto:support@mejakas.com"
                                            className="font-semibold text-[#F4B942] hover:underline"
                                        >
                                            support@mejakas.com
                                        </a>
                                    </p>
                                </div>
                            </div>
                        </div>

                        {/* Centered Bottom Legal & Copyright (exact GoPay footer rhythm) */}
                        <div className="mt-12 border-t border-white/10 pt-8 text-center text-xs leading-relaxed text-white/60">
                            <p className="mx-auto max-w-3xl">
                                MejaKas adalah platform kasir digital (POS),
                                pengelolaan stok, pencatatan piutang kasbon, dan
                                layanan PPOB terintegrasi untuk mendukung
                                pertumbuhan UMKM Indonesia.
                            </p>
                            <p className="mt-3 font-medium text-white/75">
                                © {new Date().getFullYear()} MejaKas. Seluruh
                                hak cipta dilindungi.
                            </p>
                        </div>
                    </footer>
                </div>
            </div>
        </>
    );
}

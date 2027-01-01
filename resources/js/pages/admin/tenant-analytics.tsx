'use client';

import { Head, Link, router } from '@inertiajs/react';
import {
    AlertTriangle,
    ArrowUpRight,
    Check,
    Copy,
    Crown,
    MessageCircle,
    RefreshCw,
    Search,
    Store,
    TrendingUp,
    Wallet,
    Zap,
} from 'lucide-react';
import { useState } from 'react';
import { toast } from 'sonner';

interface FunnelStep {
    key: string;
    label: string;
    count: number;
    rate: number;
    segment: string;
}

interface SummaryData {
    kpis: {
        total_tenants: number;
        recent_30d_signups: number;
        activation_product_rate: number;
        activation_trx_rate: number;
        paid_pro_count: number;
        paid_conversion_rate: number;
        stuck_zero_products: number;
        expiring_soon: number;
        total_pos_trx: number;
        total_pos_gmv: number;
        ppob_platform_revenue: number;
        subscription_revenue_30d: number;
    };
    funnel: FunnelStep[];
    segment_counts: Record<string, number>;
    feature_adoption: {
        kasbon_tenants: number;
        ppob_tenants: number;
    };
    generated_at: string;
}

interface TenantRow {
    id: number;
    name: string;
    slug: string;
    city: string | null;
    phone: string | null;
    owner_name: string | null;
    owner_email: string | null;
    subscription_status: string;
    subscription_tier: string;
    is_paid_pro: boolean;
    is_expiring_soon: boolean;
    subscription_expires_at: string | null;
    expires_human: string | null;
    ppob_balance: number;
    products_count: number;
    pos_trx_count: number;
    pos_gmv: number;
    last_trx_human: string | null;
    ppob_trx_count: number;
    ppob_platform_revenue: number;
    kasbon_count: number;
    kasbon_outstanding: number;
    created_at_human: string;
    stage_key: string;
    stage_label: string;
    recommended_action: string;
    whatsapp_url: string | null;
    whatsapp_message: string;
}

interface PaginatedTenants {
    data: TenantRow[];
    current_page: number;
    last_page: number;
    total: number;
    from: number | null;
    to: number | null;
    links: { url: string | null; label: string; active: boolean }[];
}

interface PageProps {
    summary: SummaryData;
    tenants: PaginatedTenants;
    topTenants: TenantRow[];
    filters: {
        segment: string;
        search: string;
        sort: string;
    };
}

const SEGMENTS = [
    { key: 'all', label: 'Semua Toko' },
    { key: 'stuck_zero_products', label: 'Macet 0 Produk' },
    { key: 'no_transactions', label: 'Belum Transaksi' },
    { key: 'expiring_soon', label: 'Hampir Habis (≤7h)' },
    { key: 'active_pos', label: 'Aktif Kasir' },
    { key: 'ppob_active', label: 'Aktif PPOB' },
    { key: 'paid_pro', label: 'Pelanggan Pro' },
];

const SORTS = [
    { key: 'newest', label: 'Terbaru Daftar' },
    { key: 'gmv_desc', label: 'GMV Tertinggi' },
    { key: 'trx_desc', label: 'Transaksi Terbanyak' },
    { key: 'products_desc', label: 'Produk Terbanyak' },
    { key: 'last_active', label: 'Terakhir Aktif' },
];

function formatRupiah(amount: number): string {
    return new Intl.NumberFormat('id-ID', {
        style: 'currency',
        currency: 'IDR',
        maximumFractionDigits: 0,
    }).format(amount);
}

function stageBadgeClass(stageKey: string): string {
    switch (stageKey) {
        case 'stuck_zero_products':
            return 'bg-rose-50 text-rose-700 border-rose-200 dark:bg-rose-950/50 dark:text-rose-300 dark:border-rose-800';
        case 'expiring_soon':
            return 'bg-amber-50 text-amber-800 border-amber-200 dark:bg-amber-950/50 dark:text-amber-300 dark:border-amber-800';
        case 'no_transactions':
            return 'bg-orange-50 text-orange-700 border-orange-200 dark:bg-orange-950/50 dark:text-orange-300 dark:border-orange-800';
        case 'paid_pro':
            return 'bg-indigo-50 text-indigo-700 border-indigo-200 dark:bg-indigo-950/50 dark:text-indigo-300 dark:border-indigo-800';
        case 'power_user':
            return 'bg-emerald-50 text-emerald-700 border-emerald-200 dark:bg-emerald-950/50 dark:text-emerald-300 dark:border-emerald-800';
        default:
            return 'bg-sky-50 text-sky-700 border-sky-200 dark:bg-sky-950/50 dark:text-sky-300 dark:border-sky-800';
    }
}

export default function AdminTenantAnalytics({
    summary,
    tenants,
    topTenants,
    filters,
}: PageProps) {
    const [search, setSearch] = useState(filters.search);
    const [copiedId, setCopiedId] = useState<number | null>(null);
    const [refreshing, setRefreshing] = useState(false);

    const applyFilters = (next: Partial<typeof filters>, refresh = false) => {
        router.get(
            '/admin/tenant-analytics',
            {
                segment: next.segment ?? filters.segment,
                search: next.search ?? search,
                sort: next.sort ?? filters.sort,
                ...(refresh ? { refresh: 1 } : {}),
            },
            {
                preserveState: true,
                preserveScroll: true,
                replace: true,
                onStart: () => {
                    if (refresh) setRefreshing(true);
                },
                onFinish: () => setRefreshing(false),
            },
        );
    };

    const handleSearchSubmit = (e: React.FormEvent) => {
        e.preventDefault();
        applyFilters({ search });
    };

    const handleCopyMessage = async (row: TenantRow) => {
        try {
            await navigator.clipboard.writeText(row.whatsapp_message);
            setCopiedId(row.id);
            toast.success(`Pesan follow-up untuk ${row.name} disalin.`);
            setTimeout(() => setCopiedId(null), 2000);
        } catch {
            toast.error('Gagal menyalin pesan ke clipboard.');
        }
    };

    const { kpis } = summary;

    return (
        <>
            <Head title="Analitik & Funnel Tenant — Admin MejaKas" />

            <div className="mx-auto max-w-7xl space-y-6 p-4 sm:p-6">
                {/* Header */}
                <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
                    <div>
                        <h1 className="text-2xl font-extrabold tracking-tight text-[#131A38] dark:text-white">
                            Analitik & Funnel Tenant
                        </h1>
                        <p className="mt-1 text-sm text-muted-foreground">
                            Pantau pola aktivasi toko, deteksi pendaftar yang
                            macet di 0 produk, dan lakukan follow-up WhatsApp 1
                            klik.
                        </p>
                    </div>

                    <button
                        type="button"
                        onClick={() => applyFilters({}, true)}
                        disabled={refreshing}
                        className="inline-flex items-center gap-2 self-start rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-[#131A38] shadow-xs transition hover:bg-slate-50 disabled:opacity-60 dark:border-slate-700 dark:bg-slate-900 dark:text-white"
                    >
                        <RefreshCw
                            className={`h-4 w-4 ${refreshing ? 'animate-spin' : ''}`}
                        />
                        Segarkan Data
                    </button>
                </div>

                {/* 4 Top KPI Cards */}
                <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                    <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-xs dark:border-slate-800 dark:bg-slate-900">
                        <div className="flex items-center justify-between text-xs font-semibold text-muted-foreground">
                            <span>Total Toko Terdaftar</span>
                            <Store className="h-4 w-4 text-[#131A38] dark:text-[#F4B942]" />
                        </div>
                        <div className="mt-2 text-3xl font-black tracking-tight tabular-nums">
                            {kpis.total_tenants}
                        </div>
                        <div className="mt-1 text-xs font-medium text-emerald-600 dark:text-emerald-400">
                            +{kpis.recent_30d_signups} toko dalam 30 hari
                            terakhir
                        </div>
                    </div>

                    <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-xs dark:border-slate-800 dark:bg-slate-900">
                        <div className="flex items-center justify-between text-xs font-semibold text-muted-foreground">
                            <span>Aktivasi Produk → Kasir</span>
                            <TrendingUp className="h-4 w-4 text-emerald-600" />
                        </div>
                        <div className="mt-2 text-3xl font-black tracking-tight tabular-nums">
                            {kpis.activation_product_rate}%
                        </div>
                        <div className="mt-1 text-xs text-muted-foreground">
                            Transaksi kasir aktif:{' '}
                            <strong className="text-foreground">
                                {kpis.activation_trx_rate}%
                            </strong>{' '}
                            ({kpis.total_pos_trx} trx)
                        </div>
                    </div>

                    <button
                        type="button"
                        onClick={() =>
                            applyFilters({ segment: 'stuck_zero_products' })
                        }
                        className="rounded-2xl border border-rose-200 bg-rose-50/60 p-5 text-left shadow-xs transition hover:border-rose-300 hover:bg-rose-50 dark:border-rose-900 dark:bg-rose-950/30"
                    >
                        <div className="flex items-center justify-between text-xs font-semibold text-rose-700 dark:text-rose-300">
                            <span>Prioritas Follow-Up (0 Produk)</span>
                            <AlertTriangle className="h-4 w-4 text-rose-600" />
                        </div>
                        <div className="mt-2 text-3xl font-black tracking-tight text-rose-700 tabular-nums dark:text-rose-300">
                            {kpis.stuck_zero_products}
                        </div>
                        <div className="mt-1 text-xs text-rose-700/80 dark:text-rose-300/80">
                            Hampir habis (≤7h):{' '}
                            <strong>{kpis.expiring_soon} toko</strong> · Klik
                            untuk filter
                        </div>
                    </button>

                    <div className="rounded-2xl border border-[#131A38] bg-[#131A38] p-5 text-white shadow-xs">
                        <div className="flex items-center justify-between text-xs font-semibold text-white/75">
                            <span>GMV Kasir & Pro Aktif</span>
                            <Crown className="h-4 w-4 text-[#F4B942]" />
                        </div>
                        <div className="mt-2 text-2xl font-black tracking-tight text-[#F4B942] tabular-nums">
                            {formatRupiah(kpis.total_pos_gmv)}
                        </div>
                        <div className="mt-1 text-xs text-white/80">
                            Pro aktif: <strong>{kpis.paid_pro_count}</strong> (
                            {kpis.paid_conversion_rate}%) · Margin PPOB:{' '}
                            <strong>
                                {formatRupiah(kpis.ppob_platform_revenue)}
                            </strong>
                        </div>
                    </div>
                </div>

                {/* Funnel Visualization + Top 5 Leaderboard */}
                <div className="grid gap-6 lg:grid-cols-12">
                    {/* 5-Stage Activation Funnel */}
                    <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-xs lg:col-span-7 dark:border-slate-800 dark:bg-slate-900">
                        <div className="flex items-center justify-between">
                            <div>
                                <h2 className="text-base font-extrabold text-[#131A38] dark:text-white">
                                    Funnel Konversi Tenant
                                </h2>
                                <p className="text-xs text-muted-foreground">
                                    Klik tahap mana pun untuk memfilter daftar
                                    toko di bawah.
                                </p>
                            </div>
                            <span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-bold text-slate-600 dark:bg-slate-800 dark:text-slate-300">
                                Kasbon: {summary.feature_adoption.kasbon_tenants}{' '}
                                · PPOB: {summary.feature_adoption.ppob_tenants}
                            </span>
                        </div>

                        <div className="mt-5 space-y-3.5">
                            {summary.funnel.map((step, idx) => (
                                <button
                                    key={step.key}
                                    type="button"
                                    onClick={() =>
                                        applyFilters({ segment: step.segment })
                                    }
                                    className="group block w-full text-left"
                                >
                                    <div className="mb-1 flex items-center justify-between text-xs font-bold">
                                        <span className="text-[#131A38] group-hover:text-[#3F20FB] dark:text-slate-200">
                                            {idx + 1}. {step.label}
                                        </span>
                                        <span className="tabular-nums text-muted-foreground">
                                            <strong className="text-foreground">
                                                {step.count} toko
                                            </strong>{' '}
                                            ({step.rate}%)
                                        </span>
                                    </div>
                                    <div className="h-3 w-full overflow-hidden rounded-full bg-slate-100 dark:bg-slate-800">
                                        <div
                                            style={{
                                                width: `${Math.max(step.rate, step.count > 0 ? 4 : 0)}%`,
                                            }}
                                            className={`h-full rounded-full transition-all duration-500 ${
                                                idx === 0
                                                    ? 'bg-[#131A38] dark:bg-slate-300'
                                                    : idx === 1
                                                      ? 'bg-sky-500'
                                                      : idx === 2
                                                        ? 'bg-emerald-500'
                                                        : idx === 3
                                                          ? 'bg-[#F4B942]'
                                                          : 'bg-[#3F20FB]'
                                            }`}
                                        />
                                    </div>
                                </button>
                            ))}
                        </div>
                    </div>

                    {/* Top 5 Active Stores Leaderboard */}
                    <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-xs lg:col-span-5 dark:border-slate-800 dark:bg-slate-900">
                        <div className="flex items-center justify-between">
                            <div>
                                <h2 className="text-base font-extrabold text-[#131A38] dark:text-white">
                                    Top 5 Toko Paling Aktif
                                </h2>
                                <p className="text-xs text-muted-foreground">
                                    Kandidat utama upgrade Pro & program
                                    referral.
                                </p>
                            </div>
                            <Zap className="h-4 w-4 text-[#F4B942]" />
                        </div>

                        {topTenants.length === 0 ? (
                            <p className="mt-6 text-center text-sm text-muted-foreground">
                                Belum ada toko dengan transaksi kasir atau PPOB.
                            </p>
                        ) : (
                            <div className="mt-4 divide-y divide-slate-100 dark:divide-slate-800">
                                {topTenants.map((t, index) => (
                                    <div
                                        key={t.id}
                                        className="flex items-center justify-between gap-3 py-3 first:pt-0 last:pb-0"
                                    >
                                        <div className="flex min-w-0 items-center gap-3">
                                            <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-[#131A38] text-xs font-extrabold text-[#F4B942]">
                                                {index + 1}
                                            </span>
                                            <div className="min-w-0">
                                                <div className="truncate text-sm font-bold text-[#131A38] dark:text-white">
                                                    {t.name}
                                                </div>
                                                <div className="truncate text-xs text-muted-foreground">
                                                    {t.pos_trx_count} trx ·{' '}
                                                    {t.kasbon_count} kasbon ·{' '}
                                                    {t.ppob_trx_count} PPOB
                                                </div>
                                            </div>
                                        </div>
                                        <div className="text-right">
                                            <div className="text-xs font-extrabold text-[#131A38] tabular-nums dark:text-[#F4B942]">
                                                {formatRupiah(t.pos_gmv)}
                                            </div>
                                            <div className="text-[11px] text-muted-foreground">
                                                {t.products_count} produk
                                            </div>
                                        </div>
                                    </div>
                                ))}
                            </div>
                        )}
                    </div>
                </div>

                {/* Actionable Tenant Table Card */}
                <div className="rounded-2xl border border-slate-200 bg-white shadow-xs dark:border-slate-800 dark:bg-slate-900">
                    {/* Segment Tabs + Search & Sort */}
                    <div className="space-y-4 border-b border-slate-200 p-4 sm:p-5 dark:border-slate-800">
                        <div className="flex flex-wrap gap-2">
                            {SEGMENTS.map((seg) => {
                                const active = filters.segment === seg.key;
                                const count =
                                    summary.segment_counts[seg.key] ?? 0;
                                return (
                                    <button
                                        key={seg.key}
                                        type="button"
                                        onClick={() =>
                                            applyFilters({ segment: seg.key })
                                        }
                                        className={`inline-flex items-center gap-1.5 rounded-full px-3.5 py-1.5 text-xs font-bold transition ${
                                            active
                                                ? 'bg-[#131A38] text-white dark:bg-[#F4B942] dark:text-[#131A38]'
                                                : 'bg-slate-100 text-slate-700 hover:bg-slate-200 dark:bg-slate-800 dark:text-slate-300'
                                        }`}
                                    >
                                        <span>{seg.label}</span>
                                        <span
                                            className={`rounded-full px-1.5 py-0.5 text-[10px] tabular-nums ${
                                                active
                                                    ? 'bg-white/20 text-white dark:bg-[#131A38]/20 dark:text-[#131A38]'
                                                    : 'bg-white text-slate-600 dark:bg-slate-700 dark:text-slate-200'
                                            }`}
                                        >
                                            {count}
                                        </span>
                                    </button>
                                );
                            })}
                        </div>

                        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
                            <form
                                onSubmit={handleSearchSubmit}
                                className="relative flex-1 sm:max-w-sm"
                            >
                                <Search className="pointer-events-none absolute top-1/2 left-3 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                                <input
                                    type="search"
                                    value={search}
                                    onChange={(e) => setSearch(e.target.value)}
                                    placeholder="Cari nama toko, pemilik, email, atau HP..."
                                    className="w-full rounded-xl border border-slate-200 bg-slate-50 py-2 pr-3 pl-9 text-sm focus:border-[#131A38] focus:bg-white focus:outline-none dark:border-slate-700 dark:bg-slate-800"
                                />
                            </form>

                            <div className="flex items-center gap-2">
                                <label
                                    htmlFor="tenant-sort"
                                    className="text-xs font-semibold text-muted-foreground"
                                >
                                    Urutkan:
                                </label>
                                <select
                                    id="tenant-sort"
                                    value={filters.sort}
                                    onChange={(e) =>
                                        applyFilters({ sort: e.target.value })
                                    }
                                    className="rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs font-bold text-[#131A38] dark:border-slate-700 dark:bg-slate-800 dark:text-white"
                                >
                                    {SORTS.map((s) => (
                                        <option key={s.key} value={s.key}>
                                            {s.label}
                                        </option>
                                    ))}
                                </select>
                            </div>
                        </div>
                    </div>

                    {/* Table */}
                    <div className="overflow-x-auto">
                        <table className="w-full text-left text-sm">
                            <thead className="border-b border-slate-200 bg-slate-50/70 text-[11px] font-bold tracking-wider text-muted-foreground uppercase dark:border-slate-800 dark:bg-slate-800/50">
                                <tr>
                                    <th className="px-4 py-3">
                                        Toko & Pemilik
                                    </th>
                                    <th className="px-4 py-3">
                                        Tahap Funnel & Aksi
                                    </th>
                                    <th className="px-4 py-3">
                                        Produk & Kasir
                                    </th>
                                    <th className="px-4 py-3">
                                        Kasbon & PPOB
                                    </th>
                                    <th className="px-4 py-3 text-right">
                                        Follow-Up
                                    </th>
                                </tr>
                            </thead>
                            <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                                {tenants.data.length === 0 ? (
                                    <tr>
                                        <td
                                            colSpan={5}
                                            className="px-4 py-12 text-center text-sm text-muted-foreground"
                                        >
                                            Tidak ada toko yang cocok dengan
                                            filter ini.
                                        </td>
                                    </tr>
                                ) : (
                                    tenants.data.map((row) => (
                                        <tr
                                            key={row.id}
                                            className="transition hover:bg-slate-50/70 dark:hover:bg-slate-800/40"
                                        >
                                            <td className="px-4 py-3.5 align-top">
                                                <div className="font-bold text-[#131A38] dark:text-white">
                                                    {row.name}
                                                </div>
                                                <div className="text-xs text-muted-foreground">
                                                    {row.owner_name ?? '-'} ·{' '}
                                                    {row.owner_email ?? '-'}
                                                </div>
                                                <div className="mt-0.5 text-[11px] text-muted-foreground">
                                                    {row.phone || 'Belum ada HP'}{' '}
                                                    · Daftar{' '}
                                                    {row.created_at_human}
                                                </div>
                                            </td>

                                            <td className="px-4 py-3.5 align-top">
                                                <span
                                                    className={`inline-flex items-center rounded-full border px-2.5 py-0.5 text-[11px] font-bold ${stageBadgeClass(row.stage_key)}`}
                                                >
                                                    {row.stage_label}
                                                </span>
                                                <p className="mt-1.5 max-w-[220px] text-xs text-muted-foreground">
                                                    {row.recommended_action}
                                                </p>
                                            </td>

                                            <td className="px-4 py-3.5 align-top tabular-nums">
                                                <div className="text-xs font-bold text-[#131A38] dark:text-white">
                                                    {row.products_count} produk
                                                    · {row.pos_trx_count} trx
                                                </div>
                                                <div className="mt-0.5 text-xs font-extrabold text-emerald-700 dark:text-emerald-400">
                                                    {formatRupiah(row.pos_gmv)}
                                                </div>
                                                <div className="mt-0.5 text-[11px] text-muted-foreground">
                                                    {row.last_trx_human
                                                        ? `Aktif ${row.last_trx_human}`
                                                        : 'Belum ada transaksi'}
                                                </div>
                                            </td>

                                            <td className="px-4 py-3.5 align-top tabular-nums">
                                                <div className="flex items-center gap-1.5 text-xs font-semibold">
                                                    <Wallet className="h-3.5 w-3.5 text-[#F4B942]" />
                                                    <span>
                                                        PPOB:{' '}
                                                        {row.ppob_trx_count} trx
                                                    </span>
                                                </div>
                                                <div className="mt-0.5 text-[11px] text-muted-foreground">
                                                    Saldo:{' '}
                                                    {formatRupiah(
                                                        row.ppob_balance,
                                                    )}
                                                </div>
                                                <div className="mt-0.5 text-[11px] text-muted-foreground">
                                                    Kasbon: {row.kasbon_count}{' '}
                                                    catatan (
                                                    {formatRupiah(
                                                        row.kasbon_outstanding,
                                                    )}
                                                    )
                                                </div>
                                            </td>

                                            <td className="px-4 py-3.5 align-top text-right">
                                                <div className="flex flex-wrap justify-end gap-1.5">
                                                    {row.whatsapp_url ? (
                                                        <a
                                                            href={
                                                                row.whatsapp_url
                                                            }
                                                            target="_blank"
                                                            rel="noopener noreferrer"
                                                            className="inline-flex items-center gap-1 rounded-lg bg-[#16A34A] px-2.5 py-1.5 text-xs font-bold text-white transition hover:bg-[#15803D]"
                                                        >
                                                            <MessageCircle className="h-3.5 w-3.5" />
                                                            Follow-Up WA
                                                        </a>
                                                    ) : (
                                                        <button
                                                            type="button"
                                                            onClick={() =>
                                                                handleCopyMessage(
                                                                    row,
                                                                )
                                                            }
                                                            className="inline-flex items-center gap-1 rounded-lg border border-slate-200 bg-white px-2.5 py-1.5 text-xs font-bold text-slate-700 transition hover:bg-slate-50 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200"
                                                        >
                                                            {copiedId ===
                                                            row.id ? (
                                                                <Check className="h-3.5 w-3.5 text-emerald-600" />
                                                            ) : (
                                                                <Copy className="h-3.5 w-3.5" />
                                                            )}
                                                            Salin Pesan
                                                        </button>
                                                    )}

                                                    <Link
                                                        href={`/admin/enter-store/${row.slug}`}
                                                        className="inline-flex items-center gap-1 rounded-lg border border-slate-200 px-2.5 py-1.5 text-xs font-semibold text-[#131A38] transition hover:bg-slate-100 dark:border-slate-700 dark:text-slate-200 dark:hover:bg-slate-800"
                                                    >
                                                        Masuk
                                                        <ArrowUpRight className="h-3.5 w-3.5" />
                                                    </Link>
                                                </div>
                                            </td>
                                        </tr>
                                    ))
                                )}
                            </tbody>
                        </table>
                    </div>

                    {/* Pagination Footer */}
                    {tenants.last_page > 1 && (
                        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-slate-200 px-4 py-3 text-xs text-muted-foreground dark:border-slate-800">
                            <span>
                                Menampilkan {tenants.from ?? 0}–
                                {tenants.to ?? 0} dari {tenants.total} toko
                            </span>
                            <div className="flex flex-wrap gap-1">
                                {tenants.links.map((link, idx) => (
                                    <button
                                        key={`${link.label}-${idx}`}
                                        type="button"
                                        disabled={!link.url || link.active}
                                        onClick={() => {
                                            if (link.url) {
                                                router.visit(link.url, {
                                                    preserveState: true,
                                                    preserveScroll: true,
                                                });
                                            }
                                        }}
                                        dangerouslySetInnerHTML={{
                                            __html: link.label,
                                        }}
                                        className={`rounded-lg px-2.5 py-1 font-semibold transition ${
                                            link.active
                                                ? 'bg-[#131A38] text-white'
                                                : link.url
                                                  ? 'border border-slate-200 bg-white text-slate-700 hover:bg-slate-50 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-200'
                                                  : 'opacity-40'
                                        }`}
                                    />
                                ))}
                            </div>
                        </div>
                    )}
                </div>
            </div>
        </>
    );
}

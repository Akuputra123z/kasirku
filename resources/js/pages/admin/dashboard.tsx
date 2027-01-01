'use client';

import { Head, Link, router } from '@inertiajs/react';
import {
    Activity,
    ArrowDownRight,
    ArrowUpRight,
    Calendar,
    Clock,
    Crown,
    Download,
    Layers,
    Percent,
    PieChart as PieChartIcon,
    Store,
    TrendingUp,
    Wallet,
} from 'lucide-react';
import { useMemo, useState } from 'react';
import {
    Area,
    AreaChart,
    CartesianGrid,
    Cell,
    Pie,
    PieChart,
    ResponsiveContainer,
    Tooltip,
    XAxis,
    YAxis,
} from 'recharts';
import { toast } from 'sonner';

import { cn } from '@/lib/utils';

type KpiItem = {
    key: string;
    label: string;
    value: number;
    format: 'currency' | 'count' | 'percent';
    delta: number;
    sparkline: number[];
};

type MonthlySeriesPoint = {
    monthKey: string;
    month: string;
    fullMonth: string;
    offline: number;
    online: number;
    total: number;
    orders: number;
};

type RankItem = {
    name: string;
    units: number;
    value: number;
};

type CategorySlice = {
    name: string;
    value: number;
    color: string;
};

type TenantItem = {
    id: number;
    name: string;
    slug: string;
    status: string;
    created_at: string;
};

interface AdminDashboardProps {
    dateLabel: string;
    rangeLabel: string;
    range: number;
    stats: {
        total: number;
        active: number;
        suspended: number;
        ppobRevenue: number;
        ppobThisMonth: number;
        ppobCount: number;
    };
    kpis: KpiItem[];
    monthlySeries: MonthlySeriesPoint[];
    revenueSummary: {
        tenMonthTotal: number;
        tenMonthOnlineTotal: number;
        gmvDelta: number;
        onlineDelta: number;
    };
    topStores: {
        total: number;
        delta: number;
        items: RankItem[];
    };
    topPpob: {
        total: number;
        delta: number;
        items: RankItem[];
    };
    categoryDistribution: CategorySlice[];
    latestTenants: TenantItem[];
    subscriptionEnabled: boolean;
}

function formatRp(amount: number): string {
    return new Intl.NumberFormat('id-ID', {
        style: 'currency',
        currency: 'IDR',
        minimumFractionDigits: 0,
        maximumFractionDigits: 0,
    }).format(amount || 0);
}

function formatCompactRp(amount: number): string {
    const abs = Math.abs(amount);
    if (abs >= 1_000_000_000) {
        return `Rp ${(amount / 1_000_000_000).toFixed(1).replace('.', ',')}M`;
    }
    if (abs >= 1_000_000) {
        return `Rp ${(amount / 1_000_000).toFixed(1).replace('.', ',')}Jt`;
    }
    if (abs >= 1_000) {
        return `Rp ${(amount / 1_000).toFixed(0)}Rb`;
    }
    return `Rp ${Math.round(amount)}`;
}

function formatCompactAxis(val: number): string {
    if (val >= 1_000_000_000) return `${(val / 1_000_000_000).toFixed(1)}M`;
    if (val >= 1_000_000) return `${(val / 1_000_000).toFixed(1)}Jt`;
    if (val >= 1_000) return `${Math.round(val / 1_000)}Rb`;
    return String(val);
}

function DeltaBadge({ delta, suffix = 'vs periode lalu' }: { delta: number; suffix?: string }) {
    const positive = delta >= 0;
    return (
        <div className="flex items-center gap-1 text-xs">
            <span
                className={cn(
                    'inline-flex items-center gap-0.5 font-semibold tabular-nums',
                    positive ? 'text-emerald-600' : 'text-rose-600',
                )}
            >
                {positive ? (
                    <ArrowUpRight className="h-3.5 w-3.5" />
                ) : (
                    <ArrowDownRight className="h-3.5 w-3.5" />
                )}
                {Math.abs(delta).toFixed(1).replace('.0', '')}%
            </span>
            {suffix && <span className="text-slate-400">{suffix}</span>}
        </div>
    );
}

function MiniSparklineBars({ values }: { values: number[] }) {
    const safe = values.length > 0 ? values : [0, 0, 0, 0, 0, 0];
    const max = Math.max(...safe, 1);
    const peakIndex = safe.reduce(
        (best, val, idx, arr) => (val >= arr[best] ? idx : best),
        0,
    );

    return (
        <div className="flex h-11 items-end gap-1.5" aria-hidden="true">
            {safe.map((v, idx) => {
                const ratio = max > 0 ? v / max : 0;
                const heightPct = Math.max(18, Math.round(ratio * 100));
                const isPeak = idx === peakIndex && v > 0;
                return (
                    <div
                        key={idx}
                        className="relative flex h-full w-2 items-end overflow-hidden rounded-full bg-slate-100"
                    >
                        <div
                            style={{ height: `${heightPct}%` }}
                            className={cn(
                                'w-full rounded-full transition-all duration-300',
                                isPeak
                                    ? 'bg-[#131A38]'
                                    : v > 0
                                      ? 'bg-[#3B5284]/45'
                                      : 'bg-slate-200',
                            )}
                        />
                    </div>
                );
            })}
        </div>
    );
}

function DotMatrixRevenueChart({ data }: { data: MonthlySeriesPoint[] }) {
    const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);
    const maxTotal = useMemo(
        () => Math.max(...data.map((d) => d.total), 1),
        [data],
    );

    const rows = 8;
    const yTicks = [maxTotal, maxTotal * 0.75, maxTotal * 0.5, maxTotal * 0.25, 0];
    const activePoint = hoveredIdx !== null ? data[hoveredIdx] : null;

    return (
        <div className="relative">
            {/* Floating hover readout */}
            {activePoint && (
                <div className="pointer-events-none absolute -top-2 right-0 z-10 rounded-xl border border-slate-200 bg-white px-3 py-2 text-xs shadow-md">
                    <div className="font-bold text-[#131A38]">{activePoint.fullMonth}</div>
                    <div className="mt-0.5 font-semibold text-slate-700 tabular-nums">
                        {formatRp(activePoint.total)}
                    </div>
                    <div className="text-[11px] text-slate-400 tabular-nums">
                        {activePoint.orders.toLocaleString('id-ID')} transaksi
                    </div>
                </div>
            )}

            <div className="flex gap-3 pt-4">
                {/* Y-Axis Labels */}
                <div className="flex w-10 shrink-0 flex-col justify-between pb-6 text-right text-[11px] font-medium text-slate-400 tabular-nums">
                    {yTicks.map((tick, idx) => (
                        <span key={idx}>{formatCompactAxis(Math.round(tick))}</span>
                    ))}
                </div>

                {/* Dot Columns */}
                <div className="grid flex-1 grid-cols-10 gap-1.5 sm:gap-2">
                    {data.map((point, colIdx) => {
                        const filledDots =
                            point.total <= 0
                                ? 0
                                : Math.max(1, Math.round((point.total / maxTotal) * rows));
                        const isHovered = hoveredIdx === colIdx;

                        return (
                            <div
                                key={point.monthKey}
                                onMouseEnter={() => setHoveredIdx(colIdx)}
                                onMouseLeave={() => setHoveredIdx(null)}
                                className="group flex cursor-pointer flex-col items-center gap-2"
                            >
                                <div className="flex flex-col-reverse items-center gap-1.5">
                                    {Array.from({ length: rows }).map((_, rowIdx) => {
                                        const isFilled = rowIdx < filledDots;
                                        const isBottomBand = rowIdx < 3;
                                        const isMidBand = rowIdx >= 3 && rowIdx < 6;

                                        return (
                                            <span
                                                key={rowIdx}
                                                className={cn(
                                                    'h-2.5 w-2.5 rounded-full transition-all duration-200 sm:h-3 sm:w-3',
                                                    isFilled
                                                        ? isHovered
                                                            ? 'scale-110 bg-[#F4B942]'
                                                            : isBottomBand
                                                              ? 'bg-[#131A38]'
                                                              : isMidBand
                                                                ? 'bg-[#2E4272]'
                                                                : 'bg-[#6379AD]'
                                                        : 'bg-slate-100 group-hover:bg-slate-200/80',
                                                )}
                                            />
                                        );
                                    })}
                                </div>
                                <span
                                    className={cn(
                                        'text-[11px] font-medium transition-colors',
                                        isHovered ? 'font-bold text-[#131A38]' : 'text-slate-400',
                                    )}
                                >
                                    {point.month}
                                </span>
                            </div>
                        );
                    })}
                </div>
            </div>
        </div>
    );
}

export default function AdminDashboard({
    dateLabel,
    rangeLabel,
    range,
    stats,
    kpis,
    monthlySeries,
    revenueSummary,
    topStores,
    topPpob,
    categoryDistribution,
    latestTenants,
    subscriptionEnabled,
}: AdminDashboardProps) {
    const kpiIcons: Record<string, React.ElementType> = {
        gmv: Wallet,
        profit: TrendingUp,
        pending: Clock,
        active_rate: Percent,
    };

    const handleRangeChange = (nextDays: number) => {
        if (nextDays === range) return;
        router.get(
            route('admin.dashboard'),
            { range: nextDays },
            { preserveState: true, preserveScroll: true },
        );
    };

    const toggleSubscription = () => {
        const next = !subscriptionEnabled;
        if (
            !window.confirm(
                next
                    ? 'Aktifkan fitur langganan? Semua store akan kembali melihat menu Billing dan batasan paket.'
                    : 'Nonaktifkan fitur langganan? Menu Billing disembunyikan dan semua store tampak Premium aktif.',
            )
        ) {
            return;
        }

        router.post(
            route('admin.subscription.toggle'),
            { enabled: next },
            {
                preserveState: true,
                preserveScroll: true,
                onSuccess: () =>
                    toast.success(
                        next
                            ? 'Fitur langganan diaktifkan.'
                            : 'Fitur langganan dinonaktifkan.',
                    ),
                onError: () => toast.error('Gagal mengubah status langganan.'),
            },
        );
    };

    const donutTotal = useMemo(
        () => categoryDistribution.reduce((sum, s) => sum + s.value, 0),
        [categoryDistribution],
    );

    const donutDisplayData = useMemo(() => {
        if (donutTotal > 0) return categoryDistribution;
        return [{ name: 'Belum ada transaksi', value: 1, color: '#E2E8F0' }];
    }, [categoryDistribution, donutTotal]);

    return (
        <>
            <Head title="Super Admin — Dashboard" />

            <div className="min-h-screen bg-[#F8FAFC] px-4 py-6 sm:px-6 lg:px-8">
                <div className="mx-auto max-w-[1440px] space-y-5">
                    {/* TOP HEADER BAR */}
                    <div className="flex flex-col justify-between gap-4 lg:flex-row lg:items-center">
                        <div>
                            <h1 className="text-2xl font-extrabold tracking-tight text-[#131A38]">
                                Dashboard
                            </h1>
                            <p className="mt-0.5 text-xs font-medium text-slate-500">
                                {dateLabel}
                            </p>
                        </div>

                        <div className="flex flex-wrap items-center gap-2.5">
                            {/* Period Range Selector */}
                            <div className="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-3 py-1.5 text-xs font-medium text-slate-600 shadow-2xs">
                                <Calendar className="h-3.5 w-3.5 text-slate-400" />
                                <span className="hidden sm:inline">{rangeLabel}</span>
                                <select
                                    aria-label="Pilih rentang waktu"
                                    value={range}
                                    onChange={(e) => handleRangeChange(Number(e.target.value))}
                                    className="cursor-pointer bg-transparent font-bold text-[#131A38] focus:outline-none"
                                >
                                    <option value={7}>7 Hari</option>
                                    <option value={30}>30 Hari</option>
                                    <option value={90}>90 Hari</option>
                                    <option value={365}>1 Tahun</option>
                                </select>
                            </div>

                            {/* Compact Subscription Switch */}
                            <button
                                type="button"
                                onClick={toggleSubscription}
                                className="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-3 py-1.5 text-xs font-semibold text-slate-700 shadow-2xs transition hover:border-slate-300"
                                title={
                                    subscriptionEnabled
                                        ? 'Klik untuk menonaktifkan fitur langganan'
                                        : 'Klik untuk mengaktifkan fitur langganan'
                                }
                            >
                                <Crown
                                    className={cn(
                                        'h-3.5 w-3.5',
                                        subscriptionEnabled
                                            ? 'text-[#F4B942]'
                                            : 'text-slate-400',
                                    )}
                                />
                                <span>Langganan</span>
                                <span
                                    className={cn(
                                        'inline-flex h-4 w-7 items-center rounded-full p-0.5 transition-colors',
                                        subscriptionEnabled
                                            ? 'bg-emerald-500'
                                            : 'bg-slate-300',
                                    )}
                                >
                                    <span
                                        className={cn(
                                            'h-3 w-3 rounded-full bg-white shadow-xs transition-transform',
                                            subscriptionEnabled
                                                ? 'translate-x-3'
                                                : 'translate-x-0',
                                        )}
                                    />
                                </span>
                            </button>

                            {/* Export CSV CTA (MejaKas Navy) */}
                            <a
                                href={`${route('admin.dashboard.export')}?range=${range}`}
                                className="inline-flex items-center gap-2 rounded-xl bg-[#131A38] px-3.5 py-2 text-xs font-semibold text-white shadow-xs transition hover:bg-[#1E2852]"
                            >
                                <Download className="h-3.5 w-3.5" />
                                Export
                            </a>
                        </div>
                    </div>

                    {/* ROW 1: 4 KPI CARDS + MINI SPARKLINE BARS */}
                    <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
                        {kpis.map((kpi) => {
                            const Icon = kpiIcons[kpi.key] ?? Activity;
                            const formattedVal =
                                kpi.format === 'currency'
                                    ? formatCompactRp(kpi.value)
                                    : kpi.format === 'percent'
                                      ? `${kpi.value.toFixed(1).replace('.', ',')}%`
                                      : `${kpi.value.toLocaleString('id-ID')}`;

                            return (
                                <div
                                    key={kpi.key}
                                    className="flex flex-col justify-between rounded-2xl border border-slate-200/80 bg-white p-5 shadow-2xs transition hover:border-slate-300/90"
                                >
                                    <div>
                                        <div className="flex items-center gap-2 text-xs font-semibold text-slate-600">
                                            <span className="flex h-6 w-6 items-center justify-center rounded-lg bg-[#131A38]/[0.06] text-[#131A38]">
                                                <Icon className="h-3.5 w-3.5" />
                                            </span>
                                            <span>{kpi.label}</span>
                                        </div>
                                        <div className="mt-2">
                                            <DeltaBadge delta={kpi.delta} />
                                        </div>
                                    </div>

                                    <div className="mt-4 flex items-end justify-between gap-3">
                                        <div
                                            title={
                                                kpi.format === 'currency'
                                                    ? formatRp(kpi.value)
                                                    : undefined
                                            }
                                            className="truncate text-2xl font-extrabold tracking-tight text-[#131A38] tabular-nums"
                                        >
                                            {formattedVal}
                                        </div>
                                        <MiniSparklineBars values={kpi.sparkline} />
                                    </div>
                                </div>
                            );
                        })}
                    </div>

                    {/* ROW 2: REVENUE OVER TIME (DOT MATRIX) + REVENUE BREAKDOWN (DUAL LINE) */}
                    <div className="grid grid-cols-1 gap-4 xl:grid-cols-2">
                        {/* Left: Dot-Matrix Stacked Revenue Over Time */}
                        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-2xs">
                            <div className="flex items-start justify-between gap-3">
                                <div>
                                    <div className="flex items-center gap-2 text-sm font-bold text-[#131A38]">
                                        <Layers className="h-4 w-4 text-[#3B5284]" />
                                        <span>Revenue Over Time</span>
                                    </div>
                                    <div className="mt-2 flex flex-wrap items-baseline gap-2.5">
                                        <span className="text-2xl font-extrabold tracking-tight text-[#131A38] tabular-nums">
                                            {formatRp(revenueSummary.tenMonthTotal)}
                                        </span>
                                        <DeltaBadge
                                            delta={revenueSummary.gmvDelta}
                                            suffix="vs periode lalu"
                                        />
                                    </div>
                                </div>
                                <span className="rounded-lg border border-slate-200 bg-slate-50 px-2.5 py-1 text-[11px] font-semibold text-slate-500">
                                    10 Bulan
                                </span>
                            </div>

                            <div className="mt-4">
                                <DotMatrixRevenueChart data={monthlySeries} />
                            </div>
                        </div>

                        {/* Right: Revenue Breakdown (POS Offline vs Online & PPOB) */}
                        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-2xs">
                            <div className="flex items-start justify-between gap-3">
                                <div>
                                    <div className="flex items-center gap-2 text-sm font-bold text-[#131A38]">
                                        <TrendingUp className="h-4 w-4 text-[#3B5284]" />
                                        <span>Revenue Breakdown</span>
                                    </div>
                                    <div className="mt-2 flex flex-wrap items-baseline gap-2.5">
                                        <span className="text-2xl font-extrabold tracking-tight text-[#131A38] tabular-nums">
                                            {formatRp(revenueSummary.tenMonthOnlineTotal)}
                                        </span>
                                        <DeltaBadge
                                            delta={revenueSummary.onlineDelta}
                                            suffix="Online & PPOB"
                                        />
                                    </div>
                                </div>
                                <div className="flex items-center gap-3 text-[11px] font-semibold text-slate-500">
                                    <span className="inline-flex items-center gap-1.5">
                                        <span className="h-2 w-2 rounded-full bg-[#131A38]" />
                                        POS Offline
                                    </span>
                                    <span className="inline-flex items-center gap-1.5">
                                        <span className="h-2 w-2 rounded-full bg-[#F4B942]" />
                                        Online &amp; PPOB
                                    </span>
                                </div>
                            </div>

                            <div className="mt-4 h-[230px] w-full">
                                <ResponsiveContainer width="100%" height="100%">
                                    <AreaChart
                                        data={monthlySeries}
                                        margin={{ top: 10, right: 8, left: -12, bottom: 0 }}
                                    >
                                        <defs>
                                            <linearGradient
                                                id="mejakasNavyFill"
                                                x1="0"
                                                y1="0"
                                                x2="0"
                                                y2="1"
                                            >
                                                <stop
                                                    offset="0%"
                                                    stopColor="#131A38"
                                                    stopOpacity={0.18}
                                                />
                                                <stop
                                                    offset="100%"
                                                    stopColor="#131A38"
                                                    stopOpacity={0.01}
                                                />
                                            </linearGradient>
                                            <linearGradient
                                                id="mejakasGoldFill"
                                                x1="0"
                                                y1="0"
                                                x2="0"
                                                y2="1"
                                            >
                                                <stop
                                                    offset="0%"
                                                    stopColor="#F4B942"
                                                    stopOpacity={0.2}
                                                />
                                                <stop
                                                    offset="100%"
                                                    stopColor="#F4B942"
                                                    stopOpacity={0.01}
                                                />
                                            </linearGradient>
                                        </defs>
                                        <CartesianGrid
                                            strokeDasharray="3 3"
                                            vertical={false}
                                            stroke="#F1F5F9"
                                        />
                                        <XAxis
                                            dataKey="month"
                                            axisLine={false}
                                            tickLine={false}
                                            tick={{ fill: '#94A3B8', fontSize: 11 }}
                                        />
                                        <YAxis
                                            axisLine={false}
                                            tickLine={false}
                                            tickFormatter={formatCompactAxis}
                                            tick={{ fill: '#94A3B8', fontSize: 11 }}
                                        />
                                        <Tooltip
                                            content={({ active, payload }) => {
                                                if (!active || !payload?.length) return null;
                                                const row = payload[0]
                                                    .payload as MonthlySeriesPoint;
                                                return (
                                                    <div className="rounded-xl border border-slate-200 bg-white px-3.5 py-2.5 text-xs shadow-lg">
                                                        <div className="font-bold text-[#131A38]">
                                                            {row.fullMonth}
                                                        </div>
                                                        <div className="mt-1.5 space-y-1">
                                                            <div className="flex items-center justify-between gap-4">
                                                                <span className="inline-flex items-center gap-1.5 text-slate-500">
                                                                    <span className="h-2 w-2 rounded-full bg-[#131A38]" />
                                                                    POS Offline
                                                                </span>
                                                                <span className="font-bold text-[#131A38] tabular-nums">
                                                                    {formatRp(row.offline)}
                                                                </span>
                                                            </div>
                                                            <div className="flex items-center justify-between gap-4">
                                                                <span className="inline-flex items-center gap-1.5 text-slate-500">
                                                                    <span className="h-2 w-2 rounded-full bg-[#F4B942]" />
                                                                    Online &amp; PPOB
                                                                </span>
                                                                <span className="font-bold text-[#131A38] tabular-nums">
                                                                    {formatRp(row.online)}
                                                                </span>
                                                            </div>
                                                        </div>
                                                    </div>
                                                );
                                            }}
                                        />
                                        <Area
                                            type="monotone"
                                            dataKey="offline"
                                            stroke="#131A38"
                                            strokeWidth={2}
                                            fill="url(#mejakasNavyFill)"
                                        />
                                        <Area
                                            type="monotone"
                                            dataKey="online"
                                            stroke="#F4B942"
                                            strokeWidth={2}
                                            fill="url(#mejakasGoldFill)"
                                        />
                                    </AreaChart>
                                </ResponsiveContainer>
                            </div>
                        </div>
                    </div>

                    {/* ROW 3: 3-COLUMN PLATFORM SALES + SALES BY CHANNEL DONUT */}
                    <div className="grid grid-cols-1 gap-4 xl:grid-cols-12">
                        {/* Left (8 cols): 3-Column Platform Breakdown */}
                        <div className="rounded-2xl border border-slate-200/80 bg-white p-5 shadow-2xs xl:col-span-8">
                            <div className="flex items-center justify-between gap-2 pb-4">
                                <div className="flex items-center gap-2 text-sm font-bold text-[#131A38]">
                                    <Store className="h-4 w-4 text-[#3B5284]" />
                                    <span>Performa Toko &amp; Layanan</span>
                                </div>
                                <Link
                                    href={route('admin.tenants')}
                                    className="text-xs font-semibold text-[#3B5284] hover:text-[#131A38]"
                                >
                                    Kelola Toko →
                                </Link>
                            </div>

                            <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
                                {/* Column 1: Top Stores */}
                                <div className="rounded-xl border border-slate-100 bg-slate-50/60 p-4">
                                    <div className="flex items-baseline justify-between gap-2">
                                        <span className="text-lg font-extrabold text-[#131A38] tabular-nums">
                                            {formatCompactRp(topStores.total)}
                                        </span>
                                        <DeltaBadge delta={topStores.delta} suffix="" />
                                    </div>
                                    <div className="mt-1 flex items-center justify-between border-b border-slate-200/70 pb-2 text-[11px] font-semibold text-slate-400">
                                        <span>Top Toko (POS)</span>
                                        <span>Transaksi</span>
                                    </div>
                                    <div className="mt-2.5 space-y-2.5">
                                        {topStores.items.length === 0 ? (
                                            <p className="py-4 text-center text-xs text-slate-400">
                                                Belum ada transaksi POS
                                            </p>
                                        ) : (
                                            topStores.items.map((item, idx) => (
                                                <div
                                                    key={idx}
                                                    className="flex items-center justify-between gap-2 text-xs"
                                                >
                                                    <span className="truncate font-medium text-slate-700">
                                                        {item.name}
                                                    </span>
                                                    <span className="shrink-0 font-bold text-[#131A38] tabular-nums">
                                                        {item.units.toLocaleString('id-ID')} trx
                                                    </span>
                                                </div>
                                            ))
                                        )}
                                    </div>
                                </div>

                                {/* Column 2: Top PPOB Services */}
                                <div className="rounded-xl border border-slate-100 bg-slate-50/60 p-4">
                                    <div className="flex items-baseline justify-between gap-2">
                                        <span className="text-lg font-extrabold text-[#131A38] tabular-nums">
                                            {formatCompactRp(topPpob.total)}
                                        </span>
                                        <DeltaBadge delta={topPpob.delta} suffix="" />
                                    </div>
                                    <div className="mt-1 flex items-center justify-between border-b border-slate-200/70 pb-2 text-[11px] font-semibold text-slate-400">
                                        <span>Layanan PPOB</span>
                                        <span>Order</span>
                                    </div>
                                    <div className="mt-2.5 space-y-2.5">
                                        {topPpob.items.length === 0 ? (
                                            <p className="py-4 text-center text-xs text-slate-400">
                                                Belum ada transaksi PPOB
                                            </p>
                                        ) : (
                                            topPpob.items.map((item, idx) => (
                                                <div
                                                    key={idx}
                                                    className="flex items-center justify-between gap-2 text-xs"
                                                >
                                                    <span className="truncate font-medium text-slate-700">
                                                        {item.name}
                                                    </span>
                                                    <span className="shrink-0 font-bold text-[#3B5284] tabular-nums">
                                                        {item.units.toLocaleString('id-ID')}+
                                                    </span>
                                                </div>
                                            ))
                                        )}
                                    </div>
                                </div>

                                {/* Column 3: Latest Registered Stores */}
                                <div className="rounded-xl border border-slate-100 bg-slate-50/60 p-4">
                                    <div className="flex items-baseline justify-between gap-2">
                                        <span className="text-lg font-extrabold text-[#131A38] tabular-nums">
                                            {stats.total.toLocaleString('id-ID')}{' '}
                                            <span className="text-xs font-semibold text-slate-400">
                                                Toko
                                            </span>
                                        </span>
                                        <span className="text-xs font-semibold text-emerald-600 tabular-nums">
                                            {stats.active} aktif
                                        </span>
                                    </div>
                                    <div className="mt-1 flex items-center justify-between border-b border-slate-200/70 pb-2 text-[11px] font-semibold text-slate-400">
                                        <span>Toko Terbaru</span>
                                        <span>Status</span>
                                    </div>
                                    <div className="mt-2.5 space-y-2.5">
                                        {latestTenants.length === 0 ? (
                                            <p className="py-4 text-center text-xs text-slate-400">
                                                Belum ada toko terdaftar
                                            </p>
                                        ) : (
                                            latestTenants.map((t) => (
                                                <div
                                                    key={t.id}
                                                    className="flex items-center justify-between gap-2 text-xs"
                                                >
                                                    <span className="truncate font-medium text-slate-700">
                                                        {t.name}
                                                    </span>
                                                    <span
                                                        className={cn(
                                                            'shrink-0 rounded-full px-2 py-0.5 text-[10px] font-bold capitalize',
                                                            t.status === 'active'
                                                                ? 'bg-emerald-50 text-emerald-700'
                                                                : 'bg-amber-50 text-amber-700',
                                                        )}
                                                    >
                                                        {t.status}
                                                    </span>
                                                </div>
                                            ))
                                        )}
                                    </div>
                                </div>
                            </div>
                        </div>

                        {/* Right (4 cols): Sales by Channel Donut Chart */}
                        <div className="flex flex-col justify-between rounded-2xl border border-slate-200/80 bg-white p-5 shadow-2xs xl:col-span-4">
                            <div className="flex items-center justify-between">
                                <div className="flex items-center gap-2 text-sm font-bold text-[#131A38]">
                                    <PieChartIcon className="h-4 w-4 text-[#3B5284]" />
                                    <span>Sales by Channel</span>
                                </div>
                                <Link
                                    href={route('admin.ppob-finance.index')}
                                    className="text-xs font-semibold text-[#3B5284] hover:text-[#131A38]"
                                >
                                    Keuangan →
                                </Link>
                            </div>

                            <div className="mt-4 flex flex-col items-center gap-4 sm:flex-row">
                                <div className="relative h-44 w-44 shrink-0">
                                    <ResponsiveContainer width="100%" height="100%">
                                        <PieChart>
                                            <Pie
                                                data={donutDisplayData}
                                                dataKey="value"
                                                nameKey="name"
                                                cx="50%"
                                                cy="50%"
                                                innerRadius={52}
                                                outerRadius={76}
                                                paddingAngle={donutTotal > 0 ? 3 : 0}
                                                stroke="none"
                                            >
                                                {donutDisplayData.map((entry, index) => (
                                                    <Cell key={index} fill={entry.color} />
                                                ))}
                                            </Pie>
                                            {donutTotal > 0 && (
                                                <Tooltip
                                                    formatter={(value: unknown) =>
                                                        formatRp(Number(value ?? 0))
                                                    }
                                                />
                                            )}
                                        </PieChart>
                                    </ResponsiveContainer>
                                    <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center text-center">
                                        <span className="text-[11px] font-medium text-slate-400">
                                            Total
                                        </span>
                                        <span className="text-sm font-extrabold text-[#131A38] tabular-nums">
                                            {formatCompactRp(donutTotal)}
                                        </span>
                                    </div>
                                </div>

                                <div className="flex flex-1 flex-col gap-3.5">
                                    {categoryDistribution.map((slice) => {
                                        const pct =
                                            donutTotal > 0
                                                ? Math.round((slice.value / donutTotal) * 100)
                                                : 0;
                                        return (
                                            <div key={slice.name} className="space-y-0.5">
                                                <div className="flex items-center justify-between gap-2 text-xs">
                                                    <span className="inline-flex items-center gap-1.5 font-medium text-slate-500">
                                                        <span
                                                            className="h-2.5 w-1 rounded-full"
                                                            style={{ backgroundColor: slice.color }}
                                                        />
                                                        {slice.name}
                                                    </span>
                                                    <span className="font-bold text-slate-400 tabular-nums">
                                                        {pct}%
                                                    </span>
                                                </div>
                                                <div className="pl-2.5 text-sm font-extrabold text-[#131A38] tabular-nums">
                                                    {formatCompactRp(slice.value)}
                                                </div>
                                            </div>
                                        );
                                    })}
                                </div>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </>
    );
}

'use client';

import { Head, router } from '@inertiajs/react';
import { Calendar, Crown, Download } from 'lucide-react';
import { useMemo, useState } from 'react';
import { toast } from 'sonner';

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

type BusinessCategoryStat = {
    key: string;
    label: string;
    shortLabel: string;
    stores: number;
    activeStores: number;
    premiumStores: number;
    gmv: number;
    transactions: number;
    sharePct: number;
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
    businessCategoryStats?: BusinessCategoryStat[];
    latestTenants: TenantItem[];
    subscriptionEnabled: boolean;
}

// Palet warna MejaKas yang lebih hidup & berwarna (Navy + Royal Blue + Emerald + Gold + Violet)
const MEJAKAS = {
    bg: '#F4F6FA',
    card: '#FFFFFF',
    line: '#E6EAEF',
    text: '#131A38',
    mute: '#6B7A90',
    navy: '#131A38',
    blue: '#2563EB',
    teal: '#0EA5A4',
    emerald: '#10B981',
    gold: '#F4B942',
    amber: '#F59E0B',
    violet: '#6366F1',
    up: '#059669',
    down: '#E11D48',
} as const;

const KPI_THEMES: Record<
    string,
    { barPeak: string; barSoft: string; badgeBg: string; badgeText: string; topAccent: string }
> = {
    gmv: {
        barPeak: '#2563EB',
        barSoft: '#DBEAFE',
        badgeBg: '#EFF6FF',
        badgeText: '#1D4ED8',
        topAccent: '#2563EB',
    },
    profit: {
        barPeak: '#10B981',
        barSoft: '#D1FAE5',
        badgeBg: '#ECFDF5',
        badgeText: '#047857',
        topAccent: '#10B981',
    },
    pending: {
        barPeak: '#F59E0B',
        barSoft: '#FEF3C7',
        badgeBg: '#FFFBEB',
        badgeText: '#B45309',
        topAccent: '#F4B942',
    },
    active_rate: {
        barPeak: '#6366F1',
        barSoft: '#E0E7FF',
        badgeBg: '#EEF2FF',
        badgeText: '#4338CA',
        topAccent: '#6366F1',
    },
};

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

export default function AdminDashboard({
    dateLabel,
    range,
    stats,
    kpis,
    monthlySeries,
    revenueSummary,
    topStores,
    topPpob,
    categoryDistribution,
    businessCategoryStats = [],
    latestTenants,
    subscriptionEnabled,
}: AdminDashboardProps) {
    const [activeLineIdx, setActiveLineIdx] = useState<number | null>(null);
    const [activeDotIdx, setActiveDotIdx] = useState<number | null>(null);
    const [tableTab, setTableTab] = useState<'stores' | 'ppob' | 'tenants'>('stores');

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

    // --- 1. Dot-Matrix 20-kolom (2 kolom per bulan dari 10 bulan real) persis template ---
    const dotColumns = useMemo(() => {
        const maxVal = Math.max(...monthlySeries.map((m) => m.total), 1);
        const cols: Array<{ dots: number; label: string; value: number; kind: string }> = [];
        monthlySeries.forEach((m) => {
            const offlineDots =
                m.offline <= 0
                    ? 1
                    : Math.max(1, Math.min(8, Math.round((m.offline / maxVal) * 8)));
            const totalDots =
                m.total <= 0
                    ? 1
                    : Math.max(1, Math.min(8, Math.round((m.total / maxVal) * 8)));
            cols.push({
                dots: offlineDots,
                label: m.fullMonth,
                value: m.offline,
                kind: 'POS Offline',
            });
            cols.push({
                dots: totalDots,
                label: m.fullMonth,
                value: m.total,
                kind: 'Total GMV',
            });
        });
        return cols;
    }, [monthlySeries]);

    const dotTierColors = [
        MEJAKAS.navy,
        MEJAKAS.navy,
        MEJAKAS.blue,
        MEJAKAS.blue,
        MEJAKAS.teal,
        MEJAKAS.teal,
        MEJAKAS.gold,
        MEJAKAS.gold,
    ];

    // --- 2. Dual-Line SVG (Online & PPOB vs POS Offline) persis template ---
    const lineMetrics = useMemo(() => {
        const n = Math.max(monthlySeries.length, 1);
        const maxVal = Math.max(
            ...monthlySeries.flatMap((m) => [m.online, m.offline]),
            1,
        );
        const xAt = (i: number) => 10 + i * (414 / Math.max(n - 1, 1));
        const yAt = (v: number) => 140 - (v / maxVal) * 120;
        const buildPath = (vals: number[]) =>
            vals.length === 0
                ? ''
                : 'M' + vals.map((v, i) => `${xAt(i).toFixed(1)},${yAt(v).toFixed(1)}`).join('L');

        const onlinePath = buildPath(monthlySeries.map((m) => m.online));
        const offlinePath = buildPath(monthlySeries.map((m) => m.offline));
        const areaPath =
            offlinePath !== ''
                ? `${offlinePath}L${xAt(n - 1).toFixed(1)},140L10,140Z`
                : '';

        return { n, xAt, yAt, onlinePath, offlinePath, areaPath };
    }, [monthlySeries]);

    const handleLinePointer = (e: React.PointerEvent<SVGSVGElement>) => {
        const rect = e.currentTarget.getBoundingClientRect();
        if (rect.width <= 0 || monthlySeries.length === 0) return;
        const svgX = ((e.clientX - rect.left) / rect.width) * 440;
        const step = 414 / Math.max(monthlySeries.length - 1, 1);
        const idx = Math.max(
            0,
            Math.min(monthlySeries.length - 1, Math.round((svgX - 10) / step)),
        );
        setActiveLineIdx(idx);
    };

    // --- 3. Rounded-Cap SVG Donut (pathLength="100") persis template ---
    const donutSlices = useMemo(() => {
        const palette = [MEJAKAS.blue, MEJAKAS.emerald, MEJAKAS.gold];
        const normalized = categoryDistribution.map((c, idx) => ({
            name: c.name,
            value: Math.max(0, c.value),
            color: palette[idx % palette.length],
        }));
        const total = normalized.reduce((s, c) => s + c.value, 0);

        let offset = 0;
        const arcs = normalized
            .filter((s) => s.value > 0)
            .map((s) => {
                const pct = total > 0 ? (s.value / total) * 100 : 0;
                const gap = normalized.filter((x) => x.value > 0).length > 1 ? 7 : 0;
                const dash = Math.max(1, pct - gap);
                const item = {
                    ...s,
                    pct,
                    dashArray: `${dash.toFixed(2)} ${(100 - dash).toFixed(2)}`,
                    dashOffset: (-offset - gap / 2).toFixed(2),
                };
                offset += pct;
                return item;
            });

        return { normalized, total, arcs };
    }, [categoryDistribution]);

    const activeLinePoint =
        activeLineIdx !== null ? monthlySeries[activeLineIdx] : null;
    const activeDotPoint =
        activeDotIdx !== null ? dotColumns[activeDotIdx] : null;

    return (
        <>
            <Head title="Super Admin — Dashboard" />

            <div
                className="min-h-screen p-5 text-[13px] leading-[1.5]"
                style={{
                    backgroundColor: MEJAKAS.bg,
                    color: MEJAKAS.text,
                }}
            >
                <div className="mx-auto max-w-[1380px]">
                    {/* Header Ringkas */}
                    <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
                        <div>
                            <h1 className="text-[22px] font-bold tracking-tight text-[#131A38]">
                                Dashboard
                            </h1>
                            <p className="text-[11px]" style={{ color: MEJAKAS.mute }}>
                                {dateLabel}
                            </p>
                        </div>

                        <div className="flex flex-wrap items-center gap-2">
                            <div
                                className="inline-flex items-center gap-1.5 rounded-[10px] border bg-white px-2.5 py-1.5 text-[12px]"
                                style={{ borderColor: MEJAKAS.line }}
                            >
                                <Calendar className="h-3.5 w-3.5 text-[#768396]" />
                                <select
                                    aria-label="Rentang waktu"
                                    value={range}
                                    onChange={(e) => handleRangeChange(Number(e.target.value))}
                                    className="cursor-pointer bg-transparent font-semibold text-[#131A38] focus:outline-none"
                                >
                                    <option value={7}>7 Hari</option>
                                    <option value={30}>30 Hari</option>
                                    <option value={90}>90 Hari</option>
                                    <option value={365}>1 Tahun</option>
                                </select>
                            </div>

                            <button
                                type="button"
                                onClick={toggleSubscription}
                                className="inline-flex items-center gap-1.5 rounded-[10px] border bg-white px-2.5 py-1.5 text-[12px] font-semibold text-[#131A38] transition hover:bg-slate-50"
                                style={{ borderColor: MEJAKAS.line }}
                            >
                                <Crown
                                    className="h-3.5 w-3.5"
                                    style={{
                                        color: subscriptionEnabled ? MEJAKAS.gold : MEJAKAS.mute,
                                    }}
                                />
                                <span>Langganan</span>
                                <span
                                    className="inline-flex h-4 w-7 items-center rounded-full p-0.5 transition-colors"
                                    style={{
                                        backgroundColor: subscriptionEnabled
                                            ? MEJAKAS.up
                                            : '#CBD5E1',
                                    }}
                                >
                                    <span
                                        className={`h-3 w-3 rounded-full bg-white transition-transform ${
                                            subscriptionEnabled ? 'translate-x-3' : 'translate-x-0'
                                        }`}
                                    />
                                </span>
                            </button>

                            <a
                                href={`${route('admin.dashboard.export')}?range=${range}`}
                                className="inline-flex items-center gap-1.5 rounded-[10px] px-3 py-1.5 text-[12px] font-semibold text-white shadow-xs transition hover:opacity-90"
                                style={{
                                    background:
                                        'linear-gradient(135deg, #131A38 0%, #2563EB 100%)',
                                }}
                            >
                                <Download className="h-3.5 w-3.5" />
                                Export
                            </a>
                        </div>
                    </div>

                    {/* ROW 1: 4 KARTU KPI + MINI BAR BERWARNA */}
                    <div className="mb-3 grid grid-cols-[repeat(auto-fit,minmax(210px,1fr))] gap-3">
                        {kpis.map((kpi) => {
                            const theme = KPI_THEMES[kpi.key] ?? KPI_THEMES.gmv;
                            const positive = kpi.delta >= 0;
                            const formattedVal =
                                kpi.format === 'currency'
                                    ? formatCompactRp(kpi.value)
                                    : kpi.format === 'percent'
                                      ? `${kpi.value.toFixed(1).replace('.', ',')}%`
                                      : kpi.value.toLocaleString('id-ID');

                            // Pad sparkline ke 7 batang seperti template
                            const rawBars =
                                kpi.sparkline.length >= 7
                                    ? kpi.sparkline.slice(-7)
                                    : [
                                          ...(kpi.sparkline.length > 0 ? [kpi.sparkline[0]] : [0]),
                                          ...kpi.sparkline,
                                      ].slice(0, 7);
                            const maxBar = Math.max(...rawBars, 1);
                            const peakIdx = rawBars.reduce(
                                (best, val, i, arr) => (val >= arr[best] ? i : best),
                                0,
                            );

                            return (
                                <div
                                    key={kpi.key}
                                    className="relative min-w-0 overflow-hidden rounded-[12px] border bg-white p-4 shadow-2xs"
                                    style={{ borderColor: MEJAKAS.line }}
                                >
                                    <span
                                        className="absolute inset-x-0 top-0 h-[3px]"
                                        style={{ backgroundColor: theme.topAccent }}
                                    />
                                    <div className="mb-1.5 flex items-center justify-between gap-2">
                                        <h2 className="text-[13.5px] font-semibold text-[#131A38]">
                                            {kpi.label}
                                        </h2>
                                        <span
                                            className="rounded-full px-2 py-0.5 text-[10.5px] font-bold tabular-nums"
                                            style={{
                                                backgroundColor: positive
                                                    ? '#ECFDF5'
                                                    : '#FFF1F2',
                                                color: positive ? MEJAKAS.up : MEJAKAS.down,
                                            }}
                                        >
                                            {positive ? '↗' : '↘'}{' '}
                                            {Math.abs(kpi.delta).toFixed(1).replace('.0', '')}%
                                        </span>
                                    </div>
                                    <div className="text-[11px]" style={{ color: MEJAKAS.mute }}>
                                        vs periode sebelumnya
                                    </div>
                                    <div className="mt-3.5 flex items-end justify-between gap-2.5">
                                        <span
                                            title={
                                                kpi.format === 'currency'
                                                    ? formatRp(kpi.value)
                                                    : undefined
                                            }
                                            className="truncate text-[24px] leading-none font-bold tabular-nums"
                                        >
                                            {formattedVal}
                                        </span>
                                        <div
                                            className="flex h-[38px] shrink-0 items-end gap-[5px]"
                                            aria-hidden="true"
                                        >
                                            {rawBars.map((val, idx) => {
                                                const hPct =
                                                    val <= 0
                                                        ? 22
                                                        : Math.max(
                                                              25,
                                                              Math.round((val / maxBar) * 100),
                                                          );
                                                const isPeak = idx === peakIdx && val > 0;
                                                return (
                                                    <i
                                                        key={idx}
                                                        className="block w-[6px] rounded-[2px] transition-all"
                                                        style={{
                                                            height: `${hPct}%`,
                                                            backgroundColor: isPeak
                                                                ? theme.barPeak
                                                                : theme.barSoft,
                                                        }}
                                                    />
                                                );
                                            })}
                                        </div>
                                    </div>
                                </div>
                            );
                        })}
                    </div>

                    {/* ROW 2: GRAFIK TITIK BERTUMPUK + GRAFIK GARIS BER-TOOLTIP (PURE SVG) */}
                    <div className="mb-3 grid grid-cols-[repeat(auto-fit,minmax(min(100%,420px),1fr))] gap-3">
                        {/* Kiri: Pendapatan per bulan (20 kolom titik bertumpuk SVG) */}
                        <div
                            className="min-w-0 rounded-[10px] border bg-white p-4"
                            style={{ borderColor: MEJAKAS.line }}
                        >
                            <div className="flex items-start justify-between gap-2">
                                <div>
                                    <h2 className="mb-1 text-[14px] font-semibold">
                                        Pendapatan per bulan
                                    </h2>
                                    <div className="text-[24px] font-semibold tabular-nums">
                                        {formatRp(revenueSummary.tenMonthTotal)}
                                    </div>
                                </div>
                                <div className="text-right text-[11px]" style={{ color: MEJAKAS.mute }}>
                                    {activeDotPoint
                                        ? `${activeDotPoint.label} (${activeDotPoint.kind}): ${formatRp(activeDotPoint.value)}`
                                        : '10 bulan terakhir'}
                                </div>
                            </div>

                            <svg
                                viewBox="0 0 440 180"
                                role="img"
                                aria-label="Grafik titik pendapatan"
                                className="mt-2 block h-auto w-full"
                                onPointerLeave={() => setActiveDotIdx(null)}
                            >
                                {dotColumns.map((col, x) => (
                                    <g
                                        key={x}
                                        className="cursor-pointer"
                                        onPointerEnter={() => setActiveDotIdx(x)}
                                        onPointerDown={() => setActiveDotIdx(x)}
                                    >
                                        {Array.from({ length: col.dots }).map((_, y) => (
                                            <circle
                                                key={y}
                                                cx={14 + x * 21.7}
                                                cy={150 - y * 18}
                                                r={8}
                                                style={{
                                                    fill:
                                                        activeDotIdx === x
                                                            ? MEJAKAS.gold
                                                            : dotTierColors[y],
                                                    transition: 'fill 150ms ease',
                                                }}
                                            />
                                        ))}
                                    </g>
                                ))}
                                {monthlySeries.map((m, i) => (
                                    <text
                                        key={m.monthKey}
                                        x={14 + i * 43.4}
                                        y={175}
                                        fontSize={10}
                                        fill={MEJAKAS.mute}
                                    >
                                        {m.month}
                                    </text>
                                ))}
                            </svg>
                        </div>

                        {/* Kanan: Rincian pendapatan (Dual Line + Area + Cursor SVG) */}
                        <div
                            className="min-w-0 rounded-[10px] border bg-white p-4"
                            style={{ borderColor: MEJAKAS.line }}
                        >
                            <div className="flex items-start justify-between gap-2">
                                <div>
                                    <h2 className="mb-1 text-[14px] font-semibold">
                                        Rincian pendapatan
                                    </h2>
                                    <div className="text-[24px] font-semibold tabular-nums">
                                        {formatRp(revenueSummary.tenMonthOnlineTotal)}
                                    </div>
                                </div>
                                <div className="flex items-center gap-3 text-[11px]" style={{ color: MEJAKAS.mute }}>
                                    <span className="inline-flex items-center gap-1 font-medium">
                                        <span
                                            className="inline-block h-2.5 w-2.5 rounded-full"
                                            style={{ backgroundColor: MEJAKAS.blue }}
                                        />
                                        Offline POS
                                    </span>
                                    <span className="inline-flex items-center gap-1 font-medium">
                                        <span
                                            className="inline-block h-2.5 w-2.5 rounded-full"
                                            style={{ backgroundColor: MEJAKAS.amber }}
                                        />
                                        Online &amp; PPOB
                                    </span>
                                </div>
                            </div>

                            <div className="mt-1 text-[11px] tabular-nums" style={{ color: MEJAKAS.mute }}>
                                {activeLinePoint
                                    ? `${activeLinePoint.fullMonth}: online ${formatRp(activeLinePoint.online)}, offline ${formatRp(activeLinePoint.offline)}`
                                    : 'Arahkan kursor atau sentuh grafik'}
                            </div>

                            <svg
                                viewBox="0 0 440 165"
                                role="img"
                                aria-label="Grafik penjualan online dan offline"
                                className="mt-1 block h-auto w-full cursor-crosshair touch-none"
                                onPointerMove={handleLinePointer}
                                onPointerDown={handleLinePointer}
                                onPointerLeave={() => setActiveLineIdx(null)}
                            >
                                <defs>
                                    <linearGradient id="mejakasAreaBlue" x1="0" y1="0" x2="0" y2="1">
                                        <stop offset="0%" stopColor="#2563EB" stopOpacity={0.22} />
                                        <stop offset="100%" stopColor="#2563EB" stopOpacity={0.02} />
                                    </linearGradient>
                                </defs>
                                {lineMetrics.areaPath && (
                                    <path
                                        d={lineMetrics.areaPath}
                                        fill="url(#mejakasAreaBlue)"
                                    />
                                )}
                                {lineMetrics.onlinePath && (
                                    <path
                                        d={lineMetrics.onlinePath}
                                        fill="none"
                                        stroke={MEJAKAS.amber}
                                        strokeWidth={2}
                                    />
                                )}
                                {lineMetrics.offlinePath && (
                                    <path
                                        d={lineMetrics.offlinePath}
                                        fill="none"
                                        stroke={MEJAKAS.blue}
                                        strokeWidth={2.2}
                                    />
                                )}
                                {activeLineIdx !== null && activeLinePoint && (
                                    <>
                                        <line
                                            x1={lineMetrics.xAt(activeLineIdx)}
                                            x2={lineMetrics.xAt(activeLineIdx)}
                                            y1={15}
                                            y2={140}
                                            stroke={MEJAKAS.navy}
                                            strokeDasharray="3"
                                        />
                                        <circle
                                            cx={lineMetrics.xAt(activeLineIdx)}
                                            cy={lineMetrics.yAt(activeLinePoint.offline)}
                                            r={4}
                                            fill={MEJAKAS.blue}
                                            stroke="#fff"
                                            strokeWidth={1.5}
                                        />
                                        <circle
                                            cx={lineMetrics.xAt(activeLineIdx)}
                                            cy={lineMetrics.yAt(activeLinePoint.online)}
                                            r={4}
                                            fill={MEJAKAS.amber}
                                            stroke="#fff"
                                            strokeWidth={1.5}
                                        />
                                    </>
                                )}
                                {monthlySeries.map((m, i) => (
                                    <text
                                        key={m.monthKey}
                                        x={lineMetrics.xAt(i) - 8}
                                        y={160}
                                        fontSize={10}
                                        fill={
                                            activeLineIdx === i ? MEJAKAS.navy : MEJAKAS.mute
                                        }
                                        fontWeight={activeLineIdx === i ? 700 : 400}
                                    >
                                        {m.month}
                                    </text>
                                ))}
                            </svg>
                        </div>
                    </div>

                    {/* ROW 3: TABEL PERFORMA + DONUT KATEGORI (PURE SVG) */}
                    <div className="grid grid-cols-[repeat(auto-fit,minmax(min(100%,340px),1fr))] gap-3">
                        {/* Kiri: Tabel Top Toko / Layanan PPOB / Toko Terbaru */}
                        <div
                            className="min-w-0 rounded-[10px] border bg-white p-4"
                            style={{ borderColor: MEJAKAS.line }}
                        >
                            <div className="mb-2.5 flex flex-wrap items-center justify-between gap-2">
                                <h2 className="text-[14px] font-semibold">
                                    {tableTab === 'stores'
                                        ? 'Penjualan toko teratas'
                                        : tableTab === 'ppob'
                                          ? 'Layanan PPOB teratas'
                                          : `Toko terbaru (${stats.total} total)`}
                                </h2>
                                <div className="inline-flex rounded-lg bg-[#F6F8FA] p-0.5 text-[11px]">
                                    {(
                                        [
                                            ['stores', 'Top Toko'],
                                            ['ppob', 'PPOB'],
                                            ['tenants', 'Terbaru'],
                                        ] as const
                                    ).map(([key, label]) => (
                                        <button
                                            key={key}
                                            type="button"
                                            onClick={() => setTableTab(key)}
                                            className="rounded-md px-2.5 py-1 font-semibold transition"
                                            style={
                                                tableTab === key
                                                    ? {
                                                          backgroundColor: MEJAKAS.navy,
                                                          color: '#FFFFFF',
                                                      }
                                                    : { color: MEJAKAS.mute }
                                            }
                                        >
                                            {label}
                                        </button>
                                    ))}
                                </div>
                            </div>

                            <table className="w-full border-collapse">
                                <tbody>
                                    {tableTab === 'stores' ? (
                                        topStores.items.length === 0 ? (
                                            <tr>
                                                <td
                                                    colSpan={2}
                                                    className="py-6 text-center text-[12px]"
                                                    style={{
                                                        color: MEJAKAS.mute,
                                                        borderTop: `1px solid ${MEJAKAS.line}`,
                                                    }}
                                                >
                                                    Belum ada transaksi POS pada periode ini
                                                </td>
                                            </tr>
                                        ) : (
                                            topStores.items.map((item, idx) => (
                                                <tr key={idx}>
                                                    <td
                                                        className="py-[7px] font-medium"
                                                        style={{
                                                            borderTop: `1px solid ${MEJAKAS.line}`,
                                                        }}
                                                    >
                                                        {item.name}
                                                    </td>
                                                    <td
                                                        className="py-[7px] text-right font-semibold tabular-nums"
                                                        style={{
                                                            borderTop: `1px solid ${MEJAKAS.line}`,
                                                            color: MEJAKAS.blue,
                                                        }}
                                                    >
                                                        {item.units.toLocaleString('id-ID')}+
                                                    </td>
                                                </tr>
                                            ))
                                        )
                                    ) : tableTab === 'ppob' ? (
                                        topPpob.items.length === 0 ? (
                                            <tr>
                                                <td
                                                    colSpan={2}
                                                    className="py-6 text-center text-[12px]"
                                                    style={{
                                                        color: MEJAKAS.mute,
                                                        borderTop: `1px solid ${MEJAKAS.line}`,
                                                    }}
                                                >
                                                    Belum ada transaksi PPOB pada periode ini
                                                </td>
                                            </tr>
                                        ) : (
                                            topPpob.items.map((item, idx) => (
                                                <tr key={idx}>
                                                    <td
                                                        className="py-[7px] font-medium"
                                                        style={{
                                                            borderTop: `1px solid ${MEJAKAS.line}`,
                                                        }}
                                                    >
                                                        {item.name}
                                                    </td>
                                                    <td
                                                        className="py-[7px] text-right font-semibold tabular-nums"
                                                        style={{
                                                            borderTop: `1px solid ${MEJAKAS.line}`,
                                                            color: MEJAKAS.blue,
                                                        }}
                                                    >
                                                        {item.units.toLocaleString('id-ID')}+
                                                    </td>
                                                </tr>
                                            ))
                                        )
                                    ) : latestTenants.length === 0 ? (
                                        <tr>
                                            <td
                                                colSpan={2}
                                                className="py-6 text-center text-[12px]"
                                                style={{
                                                    color: MEJAKAS.mute,
                                                    borderTop: `1px solid ${MEJAKAS.line}`,
                                                }}
                                            >
                                                Belum ada toko terdaftar
                                            </td>
                                        </tr>
                                    ) : (
                                        latestTenants.map((t) => (
                                            <tr key={t.id}>
                                                <td
                                                    className="py-[7px] font-medium"
                                                    style={{
                                                        borderTop: `1px solid ${MEJAKAS.line}`,
                                                    }}
                                                >
                                                    {t.name}
                                                </td>
                                                <td
                                                    className="py-[7px] text-right text-[12px] font-semibold capitalize"
                                                    style={{
                                                        borderTop: `1px solid ${MEJAKAS.line}`,
                                                        color:
                                                            t.status === 'active'
                                                                ? MEJAKAS.up
                                                                : MEJAKAS.down,
                                                    }}
                                                >
                                                    {t.status}
                                                </td>
                                            </tr>
                                        ))
                                    )}
                                </tbody>
                            </table>
                        </div>

                        {/* Kanan: Penjualan per kategori (Rounded-Cap SVG Donut + Legend) */}
                        <div
                            className="min-w-0 rounded-[10px] border bg-white p-4"
                            style={{ borderColor: MEJAKAS.line }}
                        >
                            <h2 className="mb-2.5 text-[14px] font-semibold">
                                Penjualan per kategori
                            </h2>
                            <div className="flex flex-wrap items-center justify-center gap-6 py-2">
                                <svg
                                    viewBox="0 0 120 120"
                                    role="img"
                                    aria-label="Donut kategori"
                                    className="block h-auto w-[180px]"
                                >
                                    {donutSlices.total <= 0 ? (
                                        <circle
                                            cx={60}
                                            cy={60}
                                            r={47}
                                            fill="none"
                                            stroke="#E2E8F0"
                                            strokeWidth={15}
                                        />
                                    ) : (
                                        donutSlices.arcs.map((arc) => (
                                            <circle
                                                key={arc.name}
                                                cx={60}
                                                cy={60}
                                                r={47}
                                                fill="none"
                                                pathLength={100}
                                                stroke={arc.color}
                                                strokeWidth={15}
                                                strokeLinecap="round"
                                                strokeDasharray={arc.dashArray}
                                                strokeDashoffset={arc.dashOffset}
                                                transform="rotate(-90 60 60)"
                                            />
                                        ))
                                    )}
                                    <text
                                        x={60}
                                        y={55}
                                        textAnchor="middle"
                                        fontSize={10}
                                        fill={MEJAKAS.mute}
                                    >
                                        Total
                                    </text>
                                    <text
                                        x={60}
                                        y={72}
                                        textAnchor="middle"
                                        fontSize={13}
                                        fontWeight={700}
                                        fill={MEJAKAS.navy}
                                    >
                                        {formatCompactRp(donutSlices.total)}
                                    </text>
                                </svg>

                                <div className="min-w-[140px]">
                                    {donutSlices.normalized.map((item) => (
                                        <div
                                            key={item.name}
                                            className="my-2.5 border-l-[3px] pl-2"
                                            style={{ borderColor: item.color }}
                                        >
                                            <span
                                                className="block text-[11px]"
                                                style={{ color: MEJAKAS.mute }}
                                            >
                                                {item.name}
                                            </span>
                                            <b className="text-[14px] tabular-nums">
                                                {formatCompactRp(item.value)}
                                            </b>
                                        </div>
                                    ))}
                                </div>
                            </div>
                        </div>
                    </div>

                    {/* Baris 4: Analitik Distribusi Toko & Omzet per 6 Kategori Usaha */}
                    {businessCategoryStats.length > 0 && (
                        <div
                            className="mt-3 min-w-0 rounded-[10px] border bg-white p-4"
                            style={{ borderColor: MEJAKAS.line }}
                        >
                            <div className="mb-3 flex flex-wrap items-center justify-between gap-2">
                                <div>
                                    <h2 className="text-[14px] font-semibold">
                                        Distribusi Toko &amp; Omzet per Kategori Usaha
                                    </h2>
                                    <p
                                        className="text-[11px]"
                                        style={{ color: MEJAKAS.mute }}
                                    >
                                        Segmen usaha paling aktif &amp; berkontribusi tinggi pada periode {range} hari terakhir
                                    </p>
                                </div>
                                <span
                                    className="rounded-full px-2.5 py-1 text-[11px] font-semibold"
                                    style={{
                                        backgroundColor: '#EFF6FF',
                                        color: MEJAKAS.blue,
                                    }}
                                >
                                    {stats.total} Toko Terdaftar
                                </span>
                            </div>

                            <div className="grid grid-cols-1 gap-3 md:grid-cols-2 lg:grid-cols-3">
                                {businessCategoryStats.map((cat) => {
                                    const maxGmv = Math.max(
                                        ...businessCategoryStats.map((c) => c.gmv),
                                        1,
                                    );
                                    const barWidth =
                                        cat.gmv > 0
                                            ? Math.max(8, Math.round((cat.gmv / maxGmv) * 100))
                                            : Math.max(4, Math.round(cat.sharePct));
                                    return (
                                        <div
                                            key={cat.key}
                                            className="rounded-lg border p-3 transition hover:shadow-xs"
                                            style={{ borderColor: MEJAKAS.line }}
                                        >
                                            <div className="flex items-start justify-between gap-2">
                                                <div className="min-w-0">
                                                    <div className="flex items-center gap-1.5">
                                                        <span
                                                            className="inline-block size-2.5 shrink-0 rounded-full"
                                                            style={{ backgroundColor: cat.color }}
                                                        />
                                                        <span className="truncate text-[13px] font-semibold">
                                                            {cat.shortLabel}
                                                        </span>
                                                    </div>
                                                    <div
                                                        className="mt-1 flex flex-wrap items-center gap-2 text-[11px]"
                                                        style={{ color: MEJAKAS.mute }}
                                                    >
                                                        <span>
                                                            <b style={{ color: MEJAKAS.text }}>
                                                                {cat.stores}
                                                            </b>{' '}
                                                            toko ({cat.sharePct}%)
                                                        </span>
                                                        <span>•</span>
                                                        <span>{cat.premiumStores} Pro</span>
                                                        <span>•</span>
                                                        <span>
                                                            {cat.transactions.toLocaleString('id-ID')} trx
                                                        </span>
                                                    </div>
                                                </div>
                                                <span
                                                    className="shrink-0 text-[13px] font-bold tabular-nums"
                                                    style={{ color: cat.color }}
                                                >
                                                    {formatCompactRp(cat.gmv)}
                                                </span>
                                            </div>
                                            <div className="mt-2.5 h-1.5 w-full overflow-hidden rounded-full bg-[#EEF2F6]">
                                                <div
                                                    className="h-full rounded-full transition-all"
                                                    style={{
                                                        width: `${barWidth}%`,
                                                        backgroundColor: cat.color,
                                                    }}
                                                />
                                            </div>
                                        </div>
                                    );
                                })}
                            </div>
                        </div>
                    )}
                </div>
            </div>
        </>
    );
}

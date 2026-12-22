'use client';

import { Head, router } from '@inertiajs/react';
import {
    AlertTriangle,
    ArrowUpRight,
    Building2,
    CheckCircle2,
    Download,
    RefreshCw,
    RotateCcw,
    ShieldAlert,
    TrendingUp,
    Wallet,
} from 'lucide-react';
import { useState } from 'react';
import { toast } from 'sonner';

import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent } from '@/components/ui/card';
import {
    Table,
    TableBody,
    TableCell,
    TableHead,
    TableHeader,
    TableRow,
} from '@/components/ui/table';
import { cn } from '@/lib/utils';

interface Summary {
    today_profit: number;
    month_profit: number;
    month_b2b_profit: number;
    month_b2c_profit: number;
    month_gmv: number;
    month_trx_count: number;
    total_profit: number;
    total_gmv: number;
    digiflazz_balance: number | null;
    total_store_balances: number;
    liquidity_status: 'healthy' | 'warning' | 'critical' | 'unknown';
    liquidity_message: string;
    pending_refunds_count: number;
}

interface StoreWallet {
    id: number;
    name: string;
    slug: string;
    subscription_status: string | null;
    ppob_balance: number;
}

interface PendingRefund {
    id: number;
    order_number: string;
    buyer_name: string;
    buyer_email: string;
    product_name: string;
    customer_no: string;
    total: number;
    digiflazz_message: string | null;
    created_at: string | null;
}

interface RecentTransaction {
    id: number;
    order_number: string;
    channel: string;
    tenant_name: string;
    product_name: string;
    customer_no: string;
    total: number;
    seller_price: number;
    platform_margin: number;
    payment_status: string;
    digiflazz_status: string;
    created_at: string | null;
}

interface Props {
    month: string;
    summary: Summary;
    storeWallets: StoreWallet[];
    pendingRefunds: PendingRefund[];
    recentTransactions: RecentTransaction[];
}

const formatRp = (val: number | null | undefined) =>
    new Intl.NumberFormat('id-ID', {
        style: 'currency',
        currency: 'IDR',
        minimumFractionDigits: 0,
        maximumFractionDigits: 0,
    }).format(val ?? 0);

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

export default function AdminPpobFinancePage({
    month,
    summary,
    storeWallets,
    pendingRefunds,
    recentTransactions,
}: Props) {
    const [activeTab, setActiveTab] = useState<'transactions' | 'wallets' | 'refunds'>('transactions');
    const [refreshing, setRefreshing] = useState(false);
    const [processingRefundId, setProcessingRefundId] = useState<number | null>(null);

    const handleMonthChange = (nextMonth: string) => {
        router.get(
            '/admin/ppob-finance',
            { month: nextMonth },
            { preserveState: true, preserveScroll: true },
        );
    };

    const handleRefreshBalance = () => {
        setRefreshing(true);
        router.get(
            '/admin/ppob-finance',
            { month, refresh_balance: 1 },
            {
                preserveState: true,
                preserveScroll: true,
                onFinish: () => {
                    setRefreshing(false);
                    toast.success('Saldo Digiflazz & data keuangan diperbarui.');
                },
            },
        );
    };

    const handleMarkRefunded = (orderId: number, orderNumber: string) => {
        setProcessingRefundId(orderId);
        router.post(
            `/admin/ppob-finance/orders/${orderId}/mark-refunded`,
            {},
            {
                preserveScroll: true,
                onSuccess: () => toast.success(`Order ${orderNumber} ditandai sudah di-refund.`),
                onError: () => toast.error('Gagal memperbarui status refund.'),
                onFinish: () => setProcessingRefundId(null),
            },
        );
    };

    const bannerStyle =
        summary.liquidity_status === 'critical'
            ? 'border-rose-300 bg-rose-50 text-rose-900 dark:border-rose-900 dark:bg-rose-950/40 dark:text-rose-200'
            : summary.liquidity_status === 'warning'
              ? 'border-amber-300 bg-amber-50 text-amber-900 dark:border-amber-900 dark:bg-amber-950/40 dark:text-amber-200'
              : summary.liquidity_status === 'healthy'
                ? 'border-emerald-300 bg-emerald-50 text-emerald-900 dark:border-emerald-900 dark:bg-emerald-950/40 dark:text-emerald-200'
                : 'border-slate-300 bg-slate-50 text-slate-800 dark:border-slate-800 dark:bg-slate-900/40 dark:text-slate-200';

    return (
        <div className="min-h-screen space-y-6 bg-muted/30 p-4 md:p-6">
            <Head title="Keuangan & Rekonsiliasi PPOB" />

            {/* Header */}
            <div className="flex flex-col justify-between gap-4 md:flex-row md:items-center">
                <div>
                    <div className="flex items-center gap-2">
                        <h1 className="text-2xl font-semibold tracking-tight text-foreground">
                            Keuangan &amp; Rekonsiliasi PPOB
                        </h1>
                        <Badge variant="secondary">Admin Pusat</Badge>
                    </div>
                    <p className="text-sm text-muted-foreground">
                        Pantau profit bersih Mejakas (objek pajak), likuiditas Digiflazz vs dana titipan toko, dan antrian refund.
                    </p>
                </div>

                <div className="flex flex-wrap items-center gap-2">
                    <input
                        type="month"
                        value={month}
                        onChange={(e) => handleMonthChange(e.target.value)}
                        className="h-9 rounded-lg border bg-background px-3 text-sm font-medium text-foreground"
                    />
                    <Button
                        variant="outline"
                        size="sm"
                        onClick={handleRefreshBalance}
                        disabled={refreshing}
                    >
                        <RefreshCw className={cn('mr-2 h-4 w-4', refreshing && 'animate-spin')} />
                        Refresh Saldo
                    </Button>
                    <a
                        href={`/admin/ppob-finance/export?month=${encodeURIComponent(month)}`}
                        className="inline-flex h-9 items-center gap-2 rounded-lg bg-primary px-4 text-sm font-medium text-primary-foreground shadow-xs transition hover:bg-primary/90"
                    >
                        <Download className="h-4 w-4" />
                        Export CSV ({month})
                    </a>
                </div>
            </div>

            {/* Liquidity Reconciliation Banner */}
            <div className={cn('flex items-start gap-3 rounded-xl border p-4 text-sm', bannerStyle)}>
                {summary.liquidity_status === 'critical' ? (
                    <ShieldAlert className="mt-0.5 h-5 w-5 shrink-0" />
                ) : summary.liquidity_status === 'warning' ? (
                    <AlertTriangle className="mt-0.5 h-5 w-5 shrink-0" />
                ) : (
                    <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0" />
                )}
                <div className="space-y-0.5">
                    <p className="font-semibold">{summary.liquidity_message}</p>
                    <p className="text-xs opacity-85">
                        Rumus Rekonsiliasi: Saldo Digiflazz (
                        {summary.digiflazz_balance !== null
                            ? formatRp(summary.digiflazz_balance)
                            : 'N/A'}
                        ) vs Total Dana Titipan Toko ({formatRp(summary.total_store_balances)}).
                    </p>
                </div>
            </div>

            {/* 4 KPI Cards */}
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
                <Card>
                    <CardContent className="space-y-1.5 p-5">
                        <div className="flex items-center justify-between text-xs font-medium text-muted-foreground">
                            <span>Profit Bersih ({month})</span>
                            <TrendingUp className="h-4 w-4 text-emerald-600" />
                        </div>
                        <div className="text-2xl font-bold text-emerald-600 dark:text-emerald-400">
                            {formatRp(summary.month_profit)}
                        </div>
                        <div className="text-xs text-muted-foreground">
                            B2B: {formatRp(summary.month_b2b_profit)} · B2C:{' '}
                            {formatRp(summary.month_b2c_profit)}
                        </div>
                        <div className="text-[11px] text-muted-foreground">
                            Hari ini: <strong>{formatRp(summary.today_profit)}</strong> ({summary.month_trx_count} trx sukses)
                        </div>
                    </CardContent>
                </Card>

                <Card>
                    <CardContent className="space-y-1.5 p-5">
                        <div className="flex items-center justify-between text-xs font-medium text-muted-foreground">
                            <span>Total Profit Akumulasi</span>
                            <ArrowUpRight className="h-4 w-4 text-indigo-600" />
                        </div>
                        <div className="text-2xl font-bold text-foreground">
                            {formatRp(summary.total_profit)}
                        </div>
                        <div className="text-xs text-muted-foreground">
                            GMV Bulan Ini: {formatRp(summary.month_gmv)}
                        </div>
                        <div className="text-[11px] text-muted-foreground">
                            Total GMV: {formatRp(summary.total_gmv)}
                        </div>
                    </CardContent>
                </Card>

                <Card>
                    <CardContent className="space-y-1.5 p-5">
                        <div className="flex items-center justify-between text-xs font-medium text-muted-foreground">
                            <span>Saldo Digiflazz Pusat</span>
                            <Wallet className="h-4 w-4 text-sky-600" />
                        </div>
                        <div className="text-2xl font-bold text-foreground">
                            {summary.digiflazz_balance !== null
                                ? formatRp(summary.digiflazz_balance)
                                : 'Gagal Memuat'}
                        </div>
                        <div className="text-xs text-muted-foreground">
                            Modal putar aktif di akun Digiflazz Production
                        </div>
                    </CardContent>
                </Card>

                <Card>
                    <CardContent className="space-y-1.5 p-5">
                        <div className="flex items-center justify-between text-xs font-medium text-muted-foreground">
                            <span>Total Dana Titipan Toko</span>
                            <Building2 className="h-4 w-4 text-amber-600" />
                        </div>
                        <div className="text-2xl font-bold text-foreground">
                            {formatRp(summary.total_store_balances)}
                        </div>
                        <div className="text-xs text-muted-foreground">
                            Liabilitas — wajib tersedia di Digiflazz / rekening operasional
                        </div>
                    </CardContent>
                </Card>
            </div>

            {/* Segmented Tabs */}
            <div className="inline-flex rounded-xl border bg-background p-1 shadow-xs">
                {[
                    { id: 'transactions', label: `Transaksi (${recentTransactions.length})` },
                    { id: 'wallets', label: `Saldo per Toko (${storeWallets.length})` },
                    {
                        id: 'refunds',
                        label: `Antrian Refund (${summary.pending_refunds_count})`,
                        alert: summary.pending_refunds_count > 0,
                    },
                ].map((t) => (
                    <button
                        key={t.id}
                        type="button"
                        onClick={() =>
                            setActiveTab(t.id as 'transactions' | 'wallets' | 'refunds')
                        }
                        className={cn(
                            'inline-flex items-center gap-2 rounded-lg px-4 py-2 text-sm font-medium transition',
                            activeTab === t.id
                                ? 'bg-primary text-primary-foreground shadow-xs'
                                : 'text-muted-foreground hover:text-foreground',
                        )}
                    >
                        {t.label}
                        {t.alert && (
                            <span className="h-2 w-2 rounded-full bg-rose-500" />
                        )}
                    </button>
                ))}
            </div>

            {/* TAB 1: TRANSACTIONS */}
            {activeTab === 'transactions' && (
                <Card>
                    <CardContent className="p-0">
                        <div className="overflow-x-auto">
                            <Table>
                                <TableHeader>
                                    <TableRow>
                                        <TableHead>Waktu / Invoice</TableHead>
                                        <TableHead>Channel / Toko</TableHead>
                                        <TableHead>Produk / Tujuan</TableHead>
                                        <TableHead>GMV</TableHead>
                                        <TableHead>Profit Mejakas</TableHead>
                                        <TableHead>Status</TableHead>
                                    </TableRow>
                                </TableHeader>
                                <TableBody>
                                    {recentTransactions.length === 0 ? (
                                        <TableRow>
                                            <TableCell
                                                colSpan={6}
                                                className="py-10 text-center text-sm text-muted-foreground"
                                            >
                                                Belum ada transaksi PPOB di bulan {month}.
                                            </TableCell>
                                        </TableRow>
                                    ) : (
                                        recentTransactions.map((tx) => {
                                            const st = (tx.digiflazz_status || '').toLowerCase();
                                            const ok = st === 'sukses' || st === 'success';
                                            const fail = st === 'gagal' || st === 'failed';
                                            return (
                                                <TableRow key={tx.id}>
                                                    <TableCell>
                                                        <div className="font-mono text-xs font-medium">
                                                            {tx.order_number}
                                                        </div>
                                                        <div className="text-xs text-muted-foreground">
                                                            {formatDateTime(tx.created_at)}
                                                        </div>
                                                    </TableCell>
                                                    <TableCell>
                                                        <Badge variant="outline" className="mb-1 text-[11px]">
                                                            {tx.channel}
                                                        </Badge>
                                                        <div className="text-xs text-muted-foreground">
                                                            {tx.tenant_name}
                                                        </div>
                                                    </TableCell>
                                                    <TableCell>
                                                        <div className="text-sm font-medium">
                                                            {tx.product_name}
                                                        </div>
                                                        <div className="font-mono text-xs text-muted-foreground">
                                                            {tx.customer_no}
                                                        </div>
                                                    </TableCell>
                                                    <TableCell className="font-medium">
                                                        {formatRp(tx.total)}
                                                    </TableCell>
                                                    <TableCell className="font-semibold text-emerald-600 dark:text-emerald-400">
                                                        +{formatRp(tx.platform_margin)}
                                                    </TableCell>
                                                    <TableCell>
                                                        {ok ? (
                                                            <Badge className="bg-emerald-500/15 text-emerald-700 dark:text-emerald-300">
                                                                Sukses
                                                            </Badge>
                                                        ) : fail ? (
                                                            <Badge variant="destructive">
                                                                Gagal
                                                            </Badge>
                                                        ) : (
                                                            <Badge variant="secondary">
                                                                {tx.digiflazz_status || 'Pending'}
                                                            </Badge>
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

            {/* TAB 2: STORE WALLETS */}
            {activeTab === 'wallets' && (
                <Card>
                    <CardContent className="p-0">
                        <div className="overflow-x-auto">
                            <Table>
                                <TableHeader>
                                    <TableRow>
                                        <TableHead>Nama Toko</TableHead>
                                        <TableHead>Slug</TableHead>
                                        <TableHead>Status Paket</TableHead>
                                        <TableHead className="text-right">Saldo Dompet PPOB</TableHead>
                                    </TableRow>
                                </TableHeader>
                                <TableBody>
                                    {storeWallets.length === 0 ? (
                                        <TableRow>
                                            <TableCell
                                                colSpan={4}
                                                className="py-10 text-center text-sm text-muted-foreground"
                                            >
                                                Belum ada toko yang memiliki saldo Dompet PPOB.
                                            </TableCell>
                                        </TableRow>
                                    ) : (
                                        storeWallets.map((w) => (
                                            <TableRow key={w.id}>
                                                <TableCell className="font-medium">
                                                    {w.name}
                                                </TableCell>
                                                <TableCell className="font-mono text-xs text-muted-foreground">
                                                    {w.slug}
                                                </TableCell>
                                                <TableCell>
                                                    <Badge variant="outline" className="capitalize">
                                                        {w.subscription_status || 'free'}
                                                    </Badge>
                                                </TableCell>
                                                <TableCell className="text-right font-semibold">
                                                    {formatRp(w.ppob_balance)}
                                                </TableCell>
                                            </TableRow>
                                        ))
                                    )}
                                </TableBody>
                            </Table>
                        </div>
                    </CardContent>
                </Card>
            )}

            {/* TAB 3: PENDING REFUNDS */}
            {activeTab === 'refunds' && (
                <Card>
                    <CardContent className="p-0">
                        <div className="overflow-x-auto">
                            <Table>
                                <TableHeader>
                                    <TableRow>
                                        <TableHead>Waktu / Invoice</TableHead>
                                        <TableHead>Pembeli</TableHead>
                                        <TableHead>Produk / Tujuan</TableHead>
                                        <TableHead>Nominal Refund</TableHead>
                                        <TableHead>Alasan Provider</TableHead>
                                        <TableHead className="text-right">Aksi</TableHead>
                                    </TableRow>
                                </TableHeader>
                                <TableBody>
                                    {pendingRefunds.length === 0 ? (
                                        <TableRow>
                                            <TableCell
                                                colSpan={6}
                                                className="py-10 text-center text-sm text-muted-foreground"
                                            >
                                                Tidak ada antrian refund. Semua transaksi aman.
                                            </TableCell>
                                        </TableRow>
                                    ) : (
                                        pendingRefunds.map((r) => (
                                            <TableRow key={r.id}>
                                                <TableCell>
                                                    <div className="font-mono text-xs font-medium">
                                                        {r.order_number}
                                                    </div>
                                                    <div className="text-xs text-muted-foreground">
                                                        {formatDateTime(r.created_at)}
                                                    </div>
                                                </TableCell>
                                                <TableCell>
                                                    <div className="font-medium">{r.buyer_name}</div>
                                                    <div className="text-xs text-muted-foreground">
                                                        {r.buyer_email}
                                                    </div>
                                                </TableCell>
                                                <TableCell>
                                                    <div className="text-sm font-medium">
                                                        {r.product_name}
                                                    </div>
                                                    <div className="font-mono text-xs text-muted-foreground">
                                                        {r.customer_no}
                                                    </div>
                                                </TableCell>
                                                <TableCell className="font-bold text-rose-600">
                                                    {formatRp(r.total)}
                                                </TableCell>
                                                <TableCell className="max-w-xs text-xs text-muted-foreground">
                                                    {r.digiflazz_message || '-'}
                                                </TableCell>
                                                <TableCell className="text-right">
                                                    <Button
                                                        size="sm"
                                                        variant="outline"
                                                        disabled={processingRefundId === r.id}
                                                        onClick={() =>
                                                            handleMarkRefunded(r.id, r.order_number)
                                                        }
                                                    >
                                                        <RotateCcw className="mr-1.5 h-3.5 w-3.5" />
                                                        Tandai Sudah Refund
                                                    </Button>
                                                </TableCell>
                                            </TableRow>
                                        ))
                                    )}
                                </TableBody>
                            </Table>
                        </div>
                    </CardContent>
                </Card>
            )}
        </div>
    );
}

import { Head, Link } from '@inertiajs/react';
import React, { useState, useEffect } from 'react';
import { Zap, Clock, ShoppingBag, Store, ChevronLeft } from 'lucide-react';

interface FlashSaleItemData {
    id: number;
    flash_price: number;
    original_price: number;
    stock_limit: number;
    sold_count: number;
    sold_percent: number;
    product: {
        id: number;
        name: string;
        slug: string;
        image_url: string | null;
        store_slug: string;
    };
}

interface FlashSaleData {
    id: number;
    name: string;
    ends_at: string;
    items: FlashSaleItemData[];
}

function formatPrice(amount: number): string {
    return new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'IDR', minimumFractionDigits: 0 }).format(amount);
}

function Timer({ endsAt }: { endsAt: string }) {
    const targetTime = new Date(endsAt).getTime();
    const calculateSecondsLeft = () => Math.max(0, Math.floor((targetTime - Date.now()) / 1000));

    const [secondsLeft, setSecondsLeft] = useState(calculateSecondsLeft);

    useEffect(() => {
        setSecondsLeft(calculateSecondsLeft());
    }, [endsAt]);

    useEffect(() => {
        if (secondsLeft <= 0) return;

        const interval = setInterval(() => {
            const left = calculateSecondsLeft();
            setSecondsLeft(left);
            if (left <= 0) {
                clearInterval(interval);
            }
        }, 1000);

        return () => clearInterval(interval);
    }, [endsAt, secondsLeft]);

    if (secondsLeft <= 0) {
        return <span className="text-xs font-semibold text-rose-100 bg-rose-700/50 px-2.5 py-1 rounded-lg">Telah Berakhir</span>;
    }

    const d = Math.floor(secondsLeft / 86400);
    const h = Math.floor((secondsLeft % 86400) / 3600);
    const m = Math.floor((secondsLeft % 3600) / 60);
    const s = secondsLeft % 60;

    return (
        <div className="flex items-center gap-1.5 font-mono text-slate-800">
            {d > 0 && (
                <>
                    <div className="flex flex-col items-center">
                        <span className="bg-slate-100 border border-slate-200 px-2 py-1 rounded-md text-xs font-bold min-w-[28px] text-center">
                            {String(d).padStart(2, '0')}
                        </span>
                        <span className="text-[8px] font-bold mt-0.5 text-slate-400">HARI</span>
                    </div>
                    <span className="text-xs font-bold -mt-3.5 text-slate-400">:</span>
                </>
            )}
            <div className="flex flex-col items-center">
                <span className="bg-slate-100 border border-slate-200 px-2 py-1 rounded-md text-xs font-bold min-w-[28px] text-center">
                    {String(h).padStart(2, '0')}
                </span>
                <span className="text-[8px] font-bold mt-0.5 text-slate-400">JAM</span>
            </div>
            <span className="text-xs font-bold -mt-3.5 text-slate-400">:</span>
            <div className="flex flex-col items-center">
                <span className="bg-slate-100 border border-slate-200 px-2 py-1 rounded-md text-xs font-bold min-w-[28px] text-center">
                    {String(m).padStart(2, '0')}
                </span>
                <span className="text-[8px] font-bold mt-0.5 text-slate-400">MENIT</span>
            </div>
            <span className="text-xs font-bold -mt-3.5 text-slate-400">:</span>
            <div className="flex flex-col items-center">
                <span className="bg-slate-100 border border-slate-200 px-2 py-1 rounded-md text-xs font-bold min-w-[28px] text-center">
                    {String(s).padStart(2, '0')}
                </span>
                <span className="text-[8px] font-bold mt-0.5 text-slate-400">DETIK</span>
            </div>
        </div>
    );
}

export default function FlashSaleList({ flashSale }: { flashSale: FlashSaleData | null }) {
    return (
        <>
            <Head title="Flash Sale Spesial UMKM - Diskon Terbatas" />
            <div className="max-w-7xl mx-auto px-4 md:px-20 py-8 space-y-6">
                
                {/* Back button and navigation */}
                <div className="flex items-center gap-2">
                    <Link href="/" className="flex items-center text-xs text-slate-500 hover:text-emerald-600 transition-colors font-medium">
                        <ChevronLeft className="size-4" /> Kembali ke Beranda
                    </Link>
                </div>

                {flashSale ? (
                    <div className="space-y-6">
                        
                        {/* Event Promo Header Block */}
                        <div className="bg-white dark:bg-slate-900 border border-slate-150 dark:border-slate-800 rounded-2xl p-6 shadow-xs flex flex-col md:flex-row md:items-center justify-between gap-6">
                            <div className="space-y-2">
                                <div className="flex items-center gap-2">
                                    <span className="bg-amber-100 text-amber-700 dark:bg-amber-950/20 dark:text-amber-400 text-[10px] font-bold uppercase tracking-wider px-2 py-0.5 rounded-full flex items-center shadow-xs">
                                        <Zap className="size-3 mr-1 fill-amber-500 text-amber-500 animate-pulse" /> Terbatas
                                    </span>
                                    <h1 className="text-xl font-bold text-slate-900 dark:text-white">{flashSale.name}</h1>
                                </div>
                                <p className="text-xs text-slate-500 dark:text-slate-400">
                                    Dapatkan penawaran harga termurah khusus hari ini sebelum kehabisan!
                                </p>
                            </div>
                            
                            <div className="flex items-center gap-3 shrink-0 bg-slate-50 dark:bg-slate-900/50 p-4 rounded-xl border border-slate-150 dark:border-slate-800">
                                <span className="text-xs font-semibold uppercase tracking-wider text-slate-500 whitespace-nowrap">Sisa Waktu:</span>
                                <Timer endsAt={flashSale.ends_at} />
                            </div>
                        </div>

                        {/* List Grid Cards */}
                        <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4">
                            {flashSale.items.map((item) => (
                                <Link
                                    key={item.id}
                                    href={`/store/${item.product.store_slug}/products/${item.product.slug}`}
                                    className="bg-white dark:bg-slate-900 rounded-2xl shadow-sm hover:shadow-xl border border-slate-100 dark:border-slate-800 overflow-hidden group transition-all duration-300 hover:-translate-y-1 flex flex-col h-full"
                                >
                                    <div className="relative overflow-hidden aspect-square bg-slate-50 dark:bg-slate-800 shrink-0">
                                        {item.product.image_url ? (
                                            <img
                                                alt={item.product.name}
                                                className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-500"
                                                src={item.product.image_url}
                                            />
                                        ) : (
                                            <div className="w-full h-full flex items-center justify-center text-slate-300 dark:text-slate-600">
                                                <ShoppingBag className="size-12" />
                                            </div>
                                        )}
                                        <div className="absolute top-2 left-2">
                                            <span className="bg-red-500 text-white text-[9px] font-extrabold px-2 py-0.5 rounded-lg flex items-center shadow-xs">
                                                FLASH SALE
                                            </span>
                                        </div>
                                    </div>
                                    <div className="p-3 flex flex-col flex-1">
                                        <h3 className="text-sm font-medium leading-snug line-clamp-2 mb-1.5 h-10 group-hover:text-emerald-600 transition-colors">
                                            {item.product.name}
                                        </h3>
                                        <div className="mt-auto space-y-2">
                                            <div>
                                                <div className="text-rose-600 dark:text-rose-400 font-extrabold text-base">
                                                    {formatPrice(item.flash_price)}
                                                </div>
                                                <div className="text-[10px] text-slate-400 line-through">
                                                    {formatPrice(item.original_price)}
                                                </div>
                                            </div>
                                            
                                            {/* Progress sold bar */}
                                            <div className="space-y-1">
                                                <div className="w-full bg-slate-100 dark:bg-slate-800 h-1.5 rounded-full overflow-hidden">
                                                    <div
                                                        className="bg-gradient-to-r from-red-500 to-orange-500 h-full rounded-full transition-all duration-300"
                                                        style={{ width: `${item.sold_percent}%` }}
                                                    />
                                                </div>
                                                <div className="flex justify-between text-[9px] text-slate-400 font-bold uppercase tracking-wide">
                                                    <span>Terjual {item.sold_count}</span>
                                                    <span>{item.sold_percent}%</span>
                                                </div>
                                            </div>
                                        </div>
                                    </div>
                                </Link>
                            ))}
                        </div>
                    </div>
                ) : (
                    <div className="bg-white dark:bg-slate-900 rounded-2xl border border-slate-150 dark:border-slate-800 p-16 text-center shadow-xs">
                        <ShoppingBag className="size-14 mx-auto text-slate-300 dark:text-slate-600 mb-4" />
                        <h2 className="text-base font-bold text-slate-800 dark:text-slate-200">Tidak Ada Promo Flash Sale</h2>
                        <p className="text-xs text-slate-500 dark:text-slate-400 mt-1 max-w-sm mx-auto">
                            Saat ini belum ada promo Flash Sale aktif. Nantikan promo gila-gilaan produk UMKM berikutnya!
                        </p>
                        <Link href="/" className="inline-block mt-4 bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold px-4 py-2 rounded-xl shadow-xs transition-colors">
                            Kembali ke Beranda
                        </Link>
                    </div>
                )}
            </div>
        </>
    );
}

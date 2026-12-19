'use client';

import { Link } from '@inertiajs/react';
import { Zap, ShoppingBag } from 'lucide-react';
import { useEffect, useState } from 'react';

interface ProductDetails {
    id: number;
    name: string;
    slug: string;
    image_url: string | null;
    store_slug: string;
}

interface FlashSaleItemData {
    id: number;
    flash_price: number;
    original_price: number;
    stock_limit: number | null;
    sold_count: number;
    sold_percent: number;
    product: ProductDetails;
}

interface FlashSaleData {
    id: number;
    name: string;
    ends_at: string;
    seconds_remaining: number;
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
        <div className="flex items-center gap-1.5 font-mono">
            {d > 0 && (
                <>
                    <div className="flex flex-col items-center">
                        <span className="bg-white/20 backdrop-blur-md px-2.5 py-1.5 rounded-lg text-sm font-bold shadow-xs min-w-[34px] text-center">
                            {String(d).padStart(2, '0')}
                        </span>
                        <span className="text-[9px] font-bold tracking-wider mt-1 text-rose-100">HARI</span>
                    </div>
                    <span className="text-sm font-bold -mt-3.5">:</span>
                </>
            )}
            <div className="flex flex-col items-center">
                <span className="bg-white/20 backdrop-blur-md px-2.5 py-1.5 rounded-lg text-sm font-bold shadow-xs min-w-[34px] text-center">
                    {String(h).padStart(2, '0')}
                </span>
                <span className="text-[9px] font-bold tracking-wider mt-1 text-rose-100">JAM</span>
            </div>
            <span className="text-sm font-bold -mt-3.5">:</span>
            <div className="flex flex-col items-center">
                <span className="bg-white/20 backdrop-blur-md px-2.5 py-1.5 rounded-lg text-sm font-bold shadow-xs min-w-[34px] text-center">
                    {String(m).padStart(2, '0')}
                </span>
                <span className="text-[9px] font-bold tracking-wider mt-1 text-rose-100">MENIT</span>
            </div>
            <span className="text-sm font-bold -mt-3.5">:</span>
            <div className="flex flex-col items-center">
                <span className="bg-white/20 backdrop-blur-md px-2.5 py-1.5 rounded-lg text-sm font-bold shadow-xs min-w-[34px] text-center">
                    {String(s).padStart(2, '0')}
                </span>
                <span className="text-[9px] font-bold tracking-wider mt-1 text-rose-100">DETIK</span>
            </div>
        </div>
    );
}

export default function FlashSale({ flashSale }: { flashSale: FlashSaleData }) {
    return (
        <div className="bg-gradient-to-br from-rose-500 to-orange-500 p-6 rounded-2xl text-white shadow-lg overflow-hidden relative">
            <div className="absolute top-0 right-0 p-4 opacity-10">
                <Zap className="size-[120px]" />
            </div>
            <div className="flex flex-wrap items-center justify-between mb-6 gap-4 relative z-10">
                <div className="flex flex-col sm:flex-row sm:items-center gap-4">
                    <h2 className="text-2xl font-bold flex items-center gap-1.5">
                        <Zap className="size-6 text-yellow-300 fill-yellow-300 animate-pulse" /> Flash Sale
                    </h2>
                    <div className="flex items-center gap-3">
                        <span className="text-xs font-semibold uppercase tracking-wider text-rose-100/90 whitespace-nowrap">Sisa Waktu:</span>
                        <Timer endsAt={flashSale.ends_at} />
                    </div>
                </div>
                <div className="flex items-center gap-3">
                    <span className="text-xs bg-white/20 backdrop-blur-md px-3 py-1 rounded-full font-bold hidden md:inline-block">
                        {flashSale.name}
                    </span>
                    <Link href="/flash-sale" className="text-xs bg-white text-rose-600 hover:bg-rose-50 font-bold px-3 py-1.5 rounded-full shadow-xs transition-colors shrink-0">
                        Lihat Semua →
                    </Link>
                </div>
            </div>
            <div className="grid grid-cols-2 md:grid-cols-4 gap-4 relative z-10">
                {flashSale.items.map((item) => (
                    <Link
                        key={item.id}
                        href={`/store/${item.product.store_slug}/products/${item.product.slug}`}
                        className="bg-white dark:bg-slate-900 rounded-xl p-3 text-slate-900 dark:text-white group hover:shadow-xl transition-all duration-300 hover:-translate-y-0.5 block"
                    >
                        <div className="aspect-square bg-slate-50 dark:bg-slate-800 rounded-lg overflow-hidden mb-2 relative flex items-center justify-center">
                            {item.product.image_url ? (
                                <img
                                    alt={item.product.name}
                                    className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-500"
                                    src={item.product.image_url}
                                />
                            ) : (
                                <div className="w-full h-full flex items-center justify-center text-slate-300 dark:text-slate-600">
                                    <ShoppingBag className="size-10" />
                                </div>
                            )}
                        </div>
                        <h3 className="text-xs font-semibold line-clamp-1 mb-1 group-hover:text-rose-500 transition-colors text-slate-800 dark:text-slate-100">
                            {item.product.name}
                        </h3>
                        <div className="text-xs font-bold text-rose-500">{formatPrice(item.flash_price)}</div>
                        <div className="text-[10px] text-slate-400 line-through">{formatPrice(item.original_price)}</div>
                        <div className="mt-2 w-full bg-slate-100 dark:bg-slate-700 h-1.5 rounded-full overflow-hidden">
                            <div
                                className="bg-rose-500 h-full transition-all duration-500"
                                style={{ width: `${item.sold_percent}%` }}
                            />
                        </div>
                        <div className="text-[9px] mt-1 text-slate-500 dark:text-slate-400 font-medium italic text-right">
                            {item.sold_percent >= 90 ? 'Hampir Habis' : `${item.sold_percent}% Terjual`}
                        </div>
                    </Link>
                ))}
            </div>
        </div>
    );
}

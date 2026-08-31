import { Head, router } from '@inertiajs/react';
import React, { useState } from 'react';
import { toast } from 'sonner';
import { 
    Zap, 
    Plus, 
    Trash2, 
    Clock, 
    Tag, 
    Box, 
    ShoppingBag, 
    ArrowRight, 
    AlertCircle,
    CheckCircle,
    UserCheck
} from 'lucide-react';
import Heading from '@/components/heading';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Badge } from '@/components/ui/badge';
import { Separator } from '@/components/ui/separator';
import {
    Table,
    TableBody,
    TableCell,
    TableHead,
    TableHeader,
    TableRow,
} from '@/components/ui/table';

interface CentralEvent {
    id: number;
    name: string;
    description: string | null;
    starts_at: string;
    ends_at: string;
    status: 'upcoming' | 'active' | 'ended';
}

interface RegisteredItem {
    id: number;
    flash_sale_id: number;
    flash_sale_name: string;
    product_id: number;
    product_name: string;
    original_price: number;
    flash_price: number;
    stock_limit: number;
    sold_count: number;
    max_per_customer: number;
    event_status: 'upcoming' | 'active' | 'ended';
}

interface EligibleProduct {
    id: number;
    name: string;
    price: number;
}

function formatPrice(amount: number): string {
    return new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'IDR', minimumFractionDigits: 0 }).format(amount);
}

export default function TenantFlashSales({ 
    events, 
    registeredItems, 
    eligibleProducts 
}: { 
    events: CentralEvent[]; 
    registeredItems: RegisteredItem[]; 
    eligibleProducts: EligibleProduct[]; 
}) {
    // Form states
    const [flashSaleId, setFlashSaleId] = useState('');
    const [productId, setProductId] = useState('');
    const [flashPrice, setFlashPrice] = useState('');
    const [stockLimit, setStockLimit] = useState('');
    const [maxPerCustomer, setMaxPerCustomer] = useState('1');
    const [isRegistering, setIsRegistering] = useState(false);

    // Selected product reference for price validation helper
    const selectedProduct = eligibleProducts.find(p => String(p.id) === productId);

    const handleRegister = (e: React.FormEvent) => {
        e.preventDefault();
        
        if (!flashSaleId) {
            toast.error('Pilih Event Flash Sale terlebih dahulu');
            return;
        }
        if (!productId) {
            toast.error('Pilih produk yang ingin didaftarkan');
            return;
        }
        if (!flashPrice || Number(flashPrice) <= 0) {
            toast.error('Harga flash sale harus lebih besar dari 0');
            return;
        }
        if (selectedProduct && Number(flashPrice) >= selectedProduct.price) {
            toast.error('Harga flash sale harus lebih murah dari harga reguler');
            return;
        }
        if (!stockLimit || Number(stockLimit) <= 0) {
            toast.error('Tentukan batas kuota stok flash sale');
            return;
        }
        if (!maxPerCustomer || Number(maxPerCustomer) <= 0) {
            toast.error('Tentukan batas maksimal pembelian per pelanggan');
            return;
        }

        setIsRegistering(true);
        router.post(route('flash-sales.register'), {
            flash_sale_id: Number(flashSaleId),
            product_id: Number(productId),
            flash_price: Number(flashPrice),
            stock_limit: Number(stockLimit),
            max_per_customer: Number(maxPerCustomer),
        }, {
            onSuccess: () => {
                toast.success('Produk berhasil didaftarkan ke Flash Sale!');
                setProductId('');
                setFlashPrice('');
                setStockLimit('');
                setMaxPerCustomer('1');
            },
            onError: (errors) => {
                const firstError = Object.values(errors)[0];
                toast.error(firstError as string);
            },
            onFinish: () => setIsRegistering(false),
        });
    };

    const handleUnregister = (id: number) => {
        if (confirm('Apakah Anda yakin ingin membatalkan pendaftaran produk ini dari Flash Sale?')) {
            router.delete(route('flash-sales.unregister', id), {
                onSuccess: () => {
                    toast.success('Pendaftaran produk berhasil dibatalkan');
                },
                onError: (errors) => {
                    const firstError = Object.values(errors)[0];
                    toast.error(firstError as string);
                }
            });
        }
    };

    const getStatusBadge = (status: 'upcoming' | 'active' | 'ended') => {
        switch (status) {
            case 'upcoming':
                return <Badge variant="outline" className="bg-blue-50 text-blue-700 border-blue-200">Segera Datang</Badge>;
            case 'active':
                return <Badge className="bg-emerald-500 text-white animate-pulse">Berjalan</Badge>;
            case 'ended':
                return <Badge variant="secondary" className="text-slate-500">Telah Selesai</Badge>;
        }
    };

    const formatDateTimeReadable = (isoString: string) => {
        return new Date(isoString).toLocaleString('id-ID', {
            dateStyle: 'medium',
            timeStyle: 'short',
        });
    };

    return (
        <>
            <Head title="Pendaftaran Flash Sale - Toko Saya" />
            <div className="flex flex-col gap-6 p-6">
                <Heading 
                    title="Pendaftaran Flash Sale" 
                    description="Daftarkan produk unggulan toko Anda ke event Flash Sale yang diselenggarakan oleh Super Admin."
                />

                <div className="grid grid-cols-1 lg:grid-cols-3 gap-6 items-start">
                    {/* Left: Registration Form */}
                    <Card className="lg:col-span-1 border-slate-200 dark:border-slate-800 shadow-xs rounded-2xl">
                        <CardHeader>
                            <CardTitle className="text-sm font-bold flex items-center gap-1.5 text-slate-800">
                                <Zap className="h-4.5 w-4.5 text-yellow-500 fill-yellow-500" />
                                Daftarkan Produk
                            </CardTitle>
                            <CardDescription className="text-xs">
                                Daftarkan produk online Anda untuk ikut serta dalam promo global.
                            </CardDescription>
                        </CardHeader>
                        <CardContent>
                            {eligibleProducts.length === 0 ? (
                                <div className="p-4 bg-amber-50 text-amber-800 border border-amber-200 rounded-xl text-xs flex gap-2">
                                    <AlertCircle className="h-5 w-5 shrink-0" />
                                    <div>
                                        <p className="font-bold">Tidak Ada Produk Eligible</p>
                                        <p className="mt-1">Anda harus memiliki produk berstatus <strong>Active</strong> dan telah diaktifkan fitur <strong>Jual Online (Marketplace)</strong>.</p>
                                    </div>
                                </div>
                            ) : (
                                <form onSubmit={handleRegister} className="space-y-4">
                                    <div className="space-y-1.5">
                                        <Label htmlFor="event_select" className="text-xs font-semibold text-slate-700">Pilih Event Flash Sale *</Label>
                                        <select
                                            id="event_select"
                                            value={flashSaleId}
                                            onChange={(e) => setFlashSaleId(e.target.value)}
                                            className="w-full h-10 rounded-xl border border-slate-200 px-3 text-xs bg-white focus:outline-none focus:ring-1 focus:ring-emerald-500"
                                        >
                                            <option value="">-- Pilih Event Aktif/Mendatang --</option>
                                            {events.filter(ev => ev.status !== 'ended').map(ev => (
                                                <option key={ev.id} value={ev.id}>
                                                    {ev.name} ({ev.status === 'active' ? 'Berjalan' : 'Mendatang'})
                                                </option>
                                            ))}
                                        </select>
                                    </div>

                                    <div className="space-y-1.5">
                                        <Label htmlFor="product_select" className="text-xs font-semibold text-slate-700">Pilih Produk *</Label>
                                        <select
                                            id="product_select"
                                            value={productId}
                                            onChange={(e) => setProductId(e.target.value)}
                                            className="w-full h-10 rounded-xl border border-slate-200 px-3 text-xs bg-white focus:outline-none focus:ring-1 focus:ring-emerald-500"
                                        >
                                            <option value="">-- Pilih Produk Online --</option>
                                            {eligibleProducts.map(p => (
                                                <option key={p.id} value={p.id}>
                                                    {p.name} - ({formatPrice(p.price)})
                                                </option>
                                            ))}
                                        </select>
                                    </div>

                                    {selectedProduct && (
                                        <div className="p-3 bg-slate-50 dark:bg-slate-900 rounded-xl border text-[11px] space-y-1">
                                            <div className="flex justify-between">
                                                <span className="text-slate-400">Harga Reguler:</span>
                                                <span className="font-semibold">{formatPrice(selectedProduct.price)}</span>
                                            </div>
                                        </div>
                                    )}

                                    <div className="space-y-1.5">
                                        <Label htmlFor="flash_price" className="text-xs font-semibold text-slate-700">Harga Flash Sale (Rp) *</Label>
                                        <Input
                                            id="flash_price"
                                            type="number"
                                            value={flashPrice}
                                            onChange={(e) => setFlashPrice(e.target.value)}
                                            placeholder="Contoh: 10000"
                                            className="text-xs h-10 rounded-xl border-slate-200"
                                        />
                                    </div>

                                    <div className="grid grid-cols-2 gap-4">
                                        <div className="space-y-1.5">
                                            <Label htmlFor="stock_limit" className="text-xs font-semibold text-slate-700">Kuota Stok *</Label>
                                            <Input
                                                id="stock_limit"
                                                type="number"
                                                value={stockLimit}
                                                onChange={(e) => setStockLimit(e.target.value)}
                                                placeholder="Contoh: 10"
                                                className="text-xs h-10 rounded-xl border-slate-200"
                                            />
                                        </div>
                                        <div className="space-y-1.5">
                                            <Label htmlFor="max_per_customer" className="text-xs font-semibold text-slate-700">Max Beli/User *</Label>
                                            <Input
                                                id="max_per_customer"
                                                type="number"
                                                value={maxPerCustomer}
                                                onChange={(e) => setMaxPerCustomer(e.target.value)}
                                                placeholder="Contoh: 1"
                                                className="text-xs h-10 rounded-xl border-slate-200"
                                            />
                                        </div>
                                    </div>

                                    <Button
                                        type="submit"
                                        disabled={isRegistering}
                                        className="w-full bg-emerald-600 hover:bg-emerald-700 text-white rounded-xl h-10 text-xs font-bold shadow-xs mt-2"
                                    >
                                        {isRegistering ? 'Mendaftarkan...' : 'Daftarkan Produk'}
                                    </Button>
                                </form>
                            )}
                        </CardContent>
                    </Card>

                    {/* Right: Registration Progress Table */}
                    <Card className="lg:col-span-2 border-slate-200 dark:border-slate-800 shadow-xs rounded-2xl overflow-hidden">
                        <CardHeader className="bg-slate-50/50 dark:bg-slate-900/50 p-6">
                            <CardTitle className="text-sm font-bold flex items-center gap-1.5 text-slate-800">
                                <Box className="h-4.5 w-4.5 text-slate-600" />
                                Produk yang Didaftarkan
                            </CardTitle>
                            <CardDescription className="text-xs">
                                Pantau kuota terjual dan status keaktifan produk dalam promo.
                            </CardDescription>
                        </CardHeader>
                        <CardContent className="p-0">
                            <Table>
                                <TableHeader className="bg-slate-50/30 dark:bg-slate-900/30">
                                    <TableRow>
                                        <TableHead className="text-xs font-bold uppercase tracking-wider text-slate-500">Event & Jadwal</TableHead>
                                        <TableHead className="text-xs font-bold uppercase tracking-wider text-slate-500">Produk</TableHead>
                                        <TableHead className="text-xs font-bold uppercase tracking-wider text-slate-500">Harga Promo</TableHead>
                                        <TableHead className="text-center text-xs font-bold uppercase tracking-wider text-slate-500">Kuota Terjual</TableHead>
                                        <TableHead className="text-center text-xs font-bold uppercase tracking-wider text-slate-500">Status Event</TableHead>
                                        <TableHead className="w-[80px] text-center text-xs font-bold uppercase tracking-wider text-slate-500">Aksi</TableHead>
                                    </TableRow>
                                </TableHeader>
                                <TableBody>
                                    {registeredItems.length > 0 ? (
                                        registeredItems.map((item) => {
                                            const sellPercent = item.stock_limit > 0 ? Math.min(100, Math.round((item.sold_count / item.stock_limit) * 100)) : 0;
                                            return (
                                                <TableRow key={item.id} className="hover:bg-slate-50/30 dark:hover:bg-slate-900/30 transition-colors">
                                                    <TableCell className="p-3 text-xs">
                                                        <div className="space-y-0.5">
                                                            <p className="font-bold text-slate-800">{item.flash_sale_name}</p>
                                                            <p className="text-[10px] text-slate-400 flex items-center gap-1">
                                                                <Clock className="h-3 w-3 shrink-0 text-blue-500" />
                                                                <span>Jadwal Aktif</span>
                                                            </p>
                                                        </div>
                                                    </TableCell>
                                                    <TableCell className="p-3 font-semibold text-slate-800 text-xs">
                                                        {item.product_name}
                                                    </TableCell>
                                                    <TableCell className="p-3 text-xs">
                                                        <div className="space-y-0.5">
                                                            <p className="font-bold text-emerald-600">{formatPrice(item.flash_price)}</p>
                                                            <p className="text-[10px] text-slate-400 line-through">{formatPrice(item.original_price)}</p>
                                                        </div>
                                                    </TableCell>
                                                    <TableCell className="p-3 text-center">
                                                        <div className="inline-block w-full max-w-[120px] text-left">
                                                            <div className="flex justify-between text-[9px] text-slate-400 font-semibold mb-1">
                                                                <span>{item.sold_count} / {item.stock_limit}</span>
                                                                <span>{sellPercent}%</span>
                                                            </div>
                                                            <div className="w-full bg-slate-100 dark:bg-slate-800 h-1.5 rounded-full overflow-hidden">
                                                                <div className="bg-emerald-500 h-full transition-all" style={{ width: `${sellPercent}%` }} />
                                                            </div>
                                                        </div>
                                                    </TableCell>
                                                    <TableCell className="p-3 text-center">
                                                        {getStatusBadge(item.event_status)}
                                                    </TableCell>
                                                    <TableCell className="p-3 text-center">
                                                        <Button
                                                            variant="ghost"
                                                            size="icon"
                                                            onClick={() => handleUnregister(item.id)}
                                                            disabled={item.event_status === 'ended'}
                                                            className="h-8 w-8 text-slate-400 hover:text-rose-600 hover:bg-rose-50 rounded-xl"
                                                            title="Batalkan Pendaftaran"
                                                        >
                                                            <Trash2 className="h-3.5 w-3.5" />
                                                        </Button>
                                                    </TableCell>
                                                </TableRow>
                                            );
                                        })
                                    ) : (
                                        <TableRow>
                                            <TableCell colSpan={6} className="h-32 text-center text-slate-400 text-xs">
                                                <ShoppingBag className="h-8 w-8 text-slate-300 mx-auto mb-2" />
                                                Toko Anda belum mendaftarkan produk ke event Flash Sale mana pun.
                                            </TableCell>
                                        </TableRow>
                                    )}
                                </TableBody>
                            </Table>
                        </CardContent>
                    </Card>
                </div>
            </div>
        </>
    );
}

TenantFlashSales.layout = {
    breadcrumbs: [{ title: 'Flash Sale', href: route('flash-sales.index') }],
};

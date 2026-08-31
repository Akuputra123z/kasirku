import { Head, router } from '@inertiajs/react';
import React, { useState, useRef } from 'react';
import { toast } from 'sonner';
import { 
    Plus, 
    Calendar, 
    Eye, 
    Trash2, 
    Pencil, 
    Zap, 
    Sparkles, 
    Search,
    Clock,
    Tag,
    Image as ImageIcon,
    UploadCloud,
    Check,
    X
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
import {
    Dialog,
    DialogContent,
    DialogDescription,
    DialogFooter,
    DialogHeader,
    DialogTitle,
} from '@/components/ui/dialog';
import { home } from '@/routes';

interface FlashSaleItem {
    id: number;
    name: string;
    description: string | null;
    banner_url: string | null;
    starts_at: string;
    ends_at: string;
    is_published: boolean;
    status: 'upcoming' | 'active' | 'ended';
    items_count: number;
}

interface PaginatedData<T> {
    data: T[];
    current_page: number;
    last_page: number;
    per_page: number;
    total: number;
    links: { url: string | null; label: string; active: boolean }[];
}

export default function FlashSaleManagement({ flashSales }: { flashSales: PaginatedData<FlashSaleItem> }) {
    const [isModalOpen, setIsModalOpen] = useState(false);
    const [isEditMode, setIsEditMode] = useState(false);
    const [selectedSale, setSelectedSale] = useState<FlashSaleItem | null>(null);

    // Form states
    const [name, setName] = useState('');
    const [description, setDescription] = useState('');
    const [startsAt, setStartsAt] = useState('');
    const [endsAt, setEndsAt] = useState('');
    const [isPublished, setIsPublished] = useState(true);
    const [bannerFile, setBannerFile] = useState<File | null>(null);
    const [bannerPreview, setBannerPreview] = useState<string | null>(null);

    const [isSaving, setIsSaving] = useState(false);
    const fileInputRef = useRef<HTMLInputElement>(null);

    const openCreateModal = () => {
        setIsEditMode(false);
        setSelectedSale(null);
        setName('');
        setDescription('');
        
        // Default starts_at to tomorrow, ends_at to tomorrow + 2 hours
        const tomorrow = new Date();
        tomorrow.setDate(tomorrow.getDate() + 1);
        tomorrow.setHours(12, 0, 0, 0);
        
        const ends = new Date(tomorrow.getTime() + 2 * 60 * 60 * 1000);
        
        setStartsAt(formatDateForInput(tomorrow));
        setEndsAt(formatDateForInput(ends));
        
        setIsPublished(true);
        setBannerFile(null);
        setBannerPreview(null);
        setIsModalOpen(true);
    };

    const openEditModal = (sale: FlashSaleItem) => {
        setIsEditMode(true);
        setSelectedSale(sale);
        setName(sale.name);
        setDescription(sale.description || '');
        setStartsAt(formatDateForInput(new Date(sale.starts_at)));
        setEndsAt(formatDateForInput(new Date(sale.ends_at)));
        setIsPublished(sale.is_published);
        setBannerFile(null);
        setBannerPreview(sale.banner_url);
        setIsModalOpen(true);
    };

    const formatDateForInput = (date: Date) => {
        const pad = (num: number) => String(num).padStart(2, '0');
        const y = date.getFullYear();
        const m = pad(date.getMonth() + 1);
        const d = pad(date.getDate());
        const h = pad(date.getHours());
        const min = pad(date.getMinutes());
        return `${y}-${m}-${d}T${h}:${min}`;
    };

    const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
        const file = e.target.files?.[0];
        if (file) {
            if (file.size > 5 * 1024 * 1024) {
                toast.error('File size too large (max 5MB)');
                return;
            }
            setBannerFile(file);
            const reader = new FileReader();
            reader.onloadend = () => {
                setBannerPreview(reader.result as string);
            };
            reader.readAsDataURL(file);
        }
    };

    const handleSubmit = () => {
        if (!name.trim()) {
            toast.error('Nama event wajib diisi');
            return;
        }
        if (!startsAt || !endsAt) {
            toast.error('Waktu mulai dan berakhir wajib diisi');
            return;
        }
        if (new Date(endsAt) <= new Date(startsAt)) {
            toast.error('Waktu berakhir harus setelah waktu mulai');
            return;
        }

        setIsSaving(true);
        const formData = new FormData();
        formData.append('name', name);
        formData.append('description', description);
        formData.append('starts_at', startsAt);
        formData.append('ends_at', endsAt);
        formData.append('is_published', isPublished ? '1' : '0');
        if (bannerFile) {
            formData.append('banner_file', bannerFile);
        }

        if (isEditMode && selectedSale) {
            formData.append('_method', 'PUT');
            router.post(route('admin.flash-sales.update', selectedSale.id), formData, {
                onSuccess: () => {
                    toast.success('Event Flash Sale berhasil diperbarui');
                    setIsModalOpen(false);
                },
                onError: (errors) => {
                    const firstError = Object.values(errors)[0];
                    toast.error(firstError as string);
                },
                onFinish: () => setIsSaving(false),
            });
        } else {
            router.post(route('admin.flash-sales.store'), formData, {
                onSuccess: () => {
                    toast.success('Event Flash Sale berhasil dibuat');
                    setIsModalOpen(false);
                },
                onError: (errors) => {
                    const firstError = Object.values(errors)[0];
                    toast.error(firstError as string);
                },
                onFinish: () => setIsSaving(false),
            });
        }
    };

    const handleDelete = (id: number) => {
        if (confirm('Apakah Anda yakin ingin menghapus event Flash Sale ini? Semua pendaftaran produk tenant terkait akan terhapus.')) {
            router.delete(route('admin.flash-sales.destroy', id), {
                onSuccess: () => {
                    toast.success('Event Flash Sale berhasil dihapus');
                },
                onError: () => {
                    toast.error('Gagal menghapus event Flash Sale');
                }
            });
        }
    };

    const formatDateTimeReadable = (isoString: string) => {
        return new Date(isoString).toLocaleString('id-ID', {
            dateStyle: 'medium',
            timeStyle: 'short',
        });
    };

    const getStatusBadge = (status: 'upcoming' | 'active' | 'ended') => {
        switch (status) {
            case 'upcoming':
                return <Badge variant="outline" className="bg-blue-50 text-blue-700 border-blue-200 dark:bg-blue-900/20 dark:text-blue-400 dark:border-blue-800">Mendatang</Badge>;
            case 'active':
                return <Badge className="bg-emerald-500 hover:bg-emerald-600 text-white animate-pulse">Berjalan</Badge>;
            case 'ended':
                return <Badge variant="secondary" className="bg-slate-100 text-slate-500 dark:bg-slate-800 dark:text-slate-400">Selesai</Badge>;
        }
    };

    return (
        <>
            <Head title="Kelola Flash Sale - Admin Dashboard" />
            <div className="flex flex-col gap-6 p-6">
                <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
                    <Heading 
                        title="Program Flash Sale" 
                        description="Kelola jadwal promo Flash Sale global agar toko/tenant dapat mendaftarkan produk mereka."
                    />
                    <Button 
                        onClick={openCreateModal}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white flex items-center gap-2 text-xs font-semibold rounded-xl px-4 py-2.5 shadow-sm"
                    >
                        <Plus className="h-4 w-4" />
                        <span>Buat Event Baru</span>
                    </Button>
                </div>

                <Card className="border-slate-200 dark:border-slate-800 shadow-sm rounded-2xl overflow-hidden">
                    <CardHeader className="bg-slate-50/50 dark:bg-slate-900/50 p-6">
                        <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
                            <div>
                                <CardTitle className="text-base font-bold flex items-center gap-2">
                                    <Zap className="h-5 w-5 text-yellow-500 fill-yellow-500" />
                                    Daftar Kampanye Flash Sale
                                </CardTitle>
                                <CardDescription className="text-xs">
                                    Total terdapat {flashSales.total} kampanye terjadwal.
                                </CardDescription>
                            </div>
                        </div>
                    </CardHeader>
                    <CardContent className="p-0">
                        <Table>
                            <TableHeader className="bg-slate-50/30 dark:bg-slate-900/30">
                                <TableRow>
                                    <TableHead className="w-[80px] text-center text-xs font-bold uppercase tracking-wider text-slate-500">Banner</TableHead>
                                    <TableHead className="text-xs font-bold uppercase tracking-wider text-slate-500">Nama Event</TableHead>
                                    <TableHead className="text-xs font-bold uppercase tracking-wider text-slate-500">Periode</TableHead>
                                    <TableHead className="text-center text-xs font-bold uppercase tracking-wider text-slate-500">Status</TableHead>
                                    <TableHead className="text-center text-xs font-bold uppercase tracking-wider text-slate-500">Produk</TableHead>
                                    <TableHead className="text-center text-xs font-bold uppercase tracking-wider text-slate-500">Status Publikasi</TableHead>
                                    <TableHead className="w-[120px] text-center text-xs font-bold uppercase tracking-wider text-slate-500">Aksi</TableHead>
                                </TableRow>
                            </TableHeader>
                            <TableBody>
                                {flashSales.data.length > 0 ? (
                                    flashSales.data.map((sale) => (
                                        <TableRow key={sale.id} className="hover:bg-slate-50/50 dark:hover:bg-slate-900/50 transition-colors">
                                            <TableCell className="p-3 text-center">
                                                {sale.banner_url ? (
                                                    <img 
                                                        src={sale.banner_url} 
                                                        alt={sale.name} 
                                                        className="w-14 h-8 object-cover rounded border mx-auto shadow-xs"
                                                    />
                                                ) : (
                                                    <div className="w-14 h-8 bg-slate-100 dark:bg-slate-800 rounded border flex items-center justify-center text-slate-400 mx-auto">
                                                        <ImageIcon className="h-4 w-4" />
                                                    </div>
                                                )}
                                            </TableCell>
                                            <TableCell className="p-3 font-semibold text-slate-900 dark:text-white text-xs">
                                                <div>
                                                    <p>{sale.name}</p>
                                                    {sale.description && (
                                                        <p className="text-[10px] text-slate-400 font-normal mt-0.5 line-clamp-1">{sale.description}</p>
                                                    )}
                                                </div>
                                            </TableCell>
                                            <TableCell className="p-3 text-slate-500 text-xs">
                                                <div className="space-y-1">
                                                    <p className="flex items-center gap-1.5 text-[11px]">
                                                        <Clock className="h-3 w-3 text-blue-500" />
                                                        <span>Mulai: {formatDateTimeReadable(sale.starts_at)}</span>
                                                    </p>
                                                    <p className="flex items-center gap-1.5 text-[11px]">
                                                        <Clock className="h-3 w-3 text-rose-500" />
                                                        <span>Selesai: {formatDateTimeReadable(sale.ends_at)}</span>
                                                    </p>
                                                </div>
                                            </TableCell>
                                            <TableCell className="p-3 text-center">
                                                {getStatusBadge(sale.status)}
                                            </TableCell>
                                            <TableCell className="p-3 text-center">
                                                <Badge variant="outline" className="bg-slate-50 font-bold border-slate-200">
                                                    {sale.items_count} Produk
                                                </Badge>
                                            </TableCell>
                                            <TableCell className="p-3 text-center">
                                                {sale.is_published ? (
                                                    <Badge className="bg-emerald-50 text-emerald-700 border border-emerald-200 shadow-xs dark:bg-emerald-950/20 dark:text-emerald-400 dark:border-emerald-900 text-[10px]">
                                                        <Check className="h-3 w-3 mr-1 text-emerald-600 inline" /> Publik
                                                    </Badge>
                                                ) : (
                                                    <Badge variant="outline" className="text-slate-400 border-slate-200 text-[10px]">
                                                        <X className="h-3 w-3 mr-1 text-slate-400 inline" /> Draft
                                                    </Badge>
                                                )}
                                            </TableCell>
                                            <TableCell className="p-3 text-center">
                                                <div className="flex items-center justify-center gap-2">
                                                    <Button
                                                        variant="ghost"
                                                        size="icon"
                                                        onClick={() => openEditModal(sale)}
                                                        className="h-8 w-8 text-slate-500 hover:text-blue-600 hover:bg-blue-50 dark:hover:bg-blue-900/20"
                                                        title="Edit Event"
                                                    >
                                                        <Pencil className="h-3.5 w-3.5" />
                                                    </Button>
                                                    <Button
                                                        variant="ghost"
                                                        size="icon"
                                                        onClick={() => handleDelete(sale.id)}
                                                        className="h-8 w-8 text-slate-500 hover:text-rose-600 hover:bg-rose-50 dark:hover:bg-rose-900/20"
                                                        title="Hapus Event"
                                                    >
                                                        <Trash2 className="h-3.5 w-3.5" />
                                                    </Button>
                                                </div>
                                            </TableCell>
                                        </TableRow>
                                    ))
                                ) : (
                                    <TableRow>
                                        <TableCell colSpan={7} className="h-32 text-center text-slate-400 text-xs">
                                            <Zap className="h-8 w-8 text-slate-300 mx-auto mb-2" />
                                            Belum ada event Flash Sale terdaftar.
                                        </TableCell>
                                    </TableRow>
                                )}
                            </TableBody>
                        </Table>
                    </CardContent>
                </Card>

                {/* Pagination links */}
                {flashSales.last_page > 1 && (
                    <div className="flex items-center justify-center gap-1.5 mt-2">
                        {flashSales.links.map((link, i) => (
                            <Button
                                key={i}
                                variant={link.active ? 'default' : 'outline'}
                                disabled={!link.url}
                                onClick={() => router.get(link.url!)}
                                dangerouslySetInnerHTML={{ __html: link.label }}
                                className={`h-8 text-xs ${link.active ? 'bg-emerald-600 hover:bg-emerald-700 text-white' : ''}`}
                            />
                        ))}
                    </div>
                )}
            </div>

            {/* Event Form Dialog Modal */}
            <Dialog open={isModalOpen} onOpenChange={setIsModalOpen}>
                <DialogContent className="max-w-md p-6 rounded-2xl dark:border-slate-800">
                    <DialogHeader className="border-b border-slate-100 dark:border-slate-800 pb-3 mb-2">
                        <DialogTitle className="text-base font-bold flex items-center gap-2">
                            <Zap className="h-5 w-5 text-yellow-500 fill-yellow-500" />
                            {isEditMode ? 'Edit Kampanye Flash Sale' : 'Buat Kampanye Flash Sale'}
                        </DialogTitle>
                        <DialogDescription className="text-xs">
                            Isi detail event promo global di bawah ini secara lengkap.
                        </DialogDescription>
                    </DialogHeader>

                    <div className="space-y-4 py-2">
                        <div className="space-y-1.5">
                            <Label htmlFor="name" className="text-xs font-bold text-slate-700">Nama Kampanye *</Label>
                            <Input
                                id="name"
                                value={name}
                                onChange={(e) => setName(e.target.value)}
                                placeholder="Contoh: Flash Sale Kemerdekaan, 11.11 Promo"
                                className="text-xs h-9.5 rounded-xl border-slate-200"
                            />
                        </div>

                        <div className="space-y-1.5">
                            <Label htmlFor="description" className="text-xs font-bold text-slate-700">Deskripsi Singkat</Label>
                            <Input
                                id="description"
                                value={description}
                                onChange={(e) => setDescription(e.target.value)}
                                placeholder="Contoh: Diskon gila-gilaan produk lokal s/d 90%!"
                                className="text-xs h-9.5 rounded-xl border-slate-200"
                            />
                        </div>

                        <div className="grid grid-cols-2 gap-4">
                            <div className="space-y-1.5">
                                <Label htmlFor="starts_at" className="text-xs font-bold text-slate-700">Waktu Mulai *</Label>
                                <Input
                                    id="starts_at"
                                    type="datetime-local"
                                    value={startsAt}
                                    onChange={(e) => setStartsAt(e.target.value)}
                                    className="text-xs h-9.5 rounded-xl border-slate-200"
                                />
                            </div>
                            <div className="space-y-1.5">
                                <Label htmlFor="ends_at" className="text-xs font-bold text-slate-700">Waktu Selesai *</Label>
                                <Input
                                    id="ends_at"
                                    type="datetime-local"
                                    value={endsAt}
                                    onChange={(e) => setEndsAt(e.target.value)}
                                    className="text-xs h-9.5 rounded-xl border-slate-200"
                                />
                            </div>
                        </div>

                        <div className="space-y-1.5">
                            <Label className="text-xs font-bold text-slate-700">Banner Promo (Opsional)</Label>
                            <div 
                                onClick={() => fileInputRef.current?.click()}
                                className="border border-dashed border-slate-300 dark:border-slate-800 rounded-xl p-4 text-center hover:bg-slate-50 dark:hover:bg-slate-900/50 cursor-pointer transition-all flex flex-col items-center justify-center min-h-[110px]"
                            >
                                <input 
                                    type="file" 
                                    ref={fileInputRef}
                                    onChange={handleFileChange}
                                    accept="image/*"
                                    className="hidden"
                                />
                                
                                {bannerPreview ? (
                                    <div className="space-y-2 w-full">
                                        <img 
                                            src={bannerPreview} 
                                            alt="Preview" 
                                            className="max-h-20 object-cover rounded-lg mx-auto border"
                                        />
                                        <div className="text-[10px] text-emerald-600 dark:text-emerald-400 font-medium truncate max-w-[200px] mx-auto">
                                            {bannerFile ? bannerFile.name : 'Menggunakan file banner aktif'}
                                        </div>
                                    </div>
                                ) : (
                                    <>
                                        <UploadCloud className="h-6 w-6 text-slate-400 mb-1" />
                                        <span className="text-[11px] font-semibold text-slate-700 dark:text-slate-300">Klik untuk mencari file</span>
                                        <span className="text-[9px] text-slate-400 mt-0.5">Maksimal 5MB (PNG, JPG, JPEG, WebP)</span>
                                    </>
                                )}
                            </div>
                        </div>

                        <div className="flex items-center justify-between rounded-xl border border-slate-150 bg-slate-50/50 p-4 dark:border-slate-800 dark:bg-slate-900/30">
                            <div className="flex flex-col gap-0.5">
                                <span className="text-xs font-bold">Publikasikan Langsung</span>
                                <span className="text-[10px] text-slate-400">Jika aktif, event langsung tampil di landingpage sesuai waktu mulai.</span>
                            </div>
                            <button
                                type="button"
                                onClick={() => setIsPublished(!isPublished)}
                                className={`relative h-6 w-11 rounded-full transition-all ${isPublished ? 'bg-emerald-500' : 'bg-slate-300 dark:bg-slate-700'}`}
                            >
                                <span className={`absolute top-0.5 left-0.5 size-5 rounded-full bg-white shadow-md transition-transform ${isPublished ? 'translate-x-5' : 'translate-x-0'}`} />
                            </button>
                        </div>
                    </div>

                    <DialogFooter className="gap-2 sm:gap-0 border-t border-slate-100 dark:border-slate-800 pt-3 mt-2">
                        <Button
                            type="button"
                            variant="outline"
                            onClick={() => setIsModalOpen(false)}
                            className="text-xs h-9.5 rounded-xl"
                        >
                            Batal
                        </Button>
                        <Button
                            type="button"
                            onClick={handleSubmit}
                            disabled={isSaving}
                            className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs h-9.5 rounded-xl"
                        >
                            {isSaving ? 'Menyimpan...' : 'Simpan'}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>
        </>
    );
}

FlashSaleManagement.layout = {
    breadcrumbs: [{ title: 'Admin', href: home() }, { title: 'Flash Sale' }],
};

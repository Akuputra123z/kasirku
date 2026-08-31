import { Head, router } from '@inertiajs/react';
import { 
    Globe, 
    UploadCloud, 
    Link2, 
    Trash2, 
    ArrowUp, 
    ArrowDown, 
    Plus, 
    Info, 
    Sparkles, 
    CheckCircle,
    RefreshCw,
    Pencil,
    Image as ImageIcon
} from 'lucide-react';
import React, { useState, useEffect, useRef } from 'react';
import { toast } from 'sonner';
import Heading from '@/components/heading';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Separator } from '@/components/ui/separator';
import { Badge } from '@/components/ui/badge';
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

interface BannerItem {
    id: string;
    type: 'upload' | 'url';
    url: string;
    file_url: string;
    value: string;
    file?: File | null;
    previewUrl?: string | null;
}

interface BannerProps {
    banners: BannerItem[];
}

export default function BannerManagement({ banners }: BannerProps) {
    const generateId = () => Math.random().toString(36).substring(2, 9);

    // Modal state
    const [isModalOpen, setIsModalOpen] = useState(false);
    const [modalMode, setModalMode] = useState<'add' | 'edit'>('add');
    const [editingBannerId, setEditingBannerId] = useState<string | null>(null);

    // Form for adding/editing a single banner inside the Dialog
    const [singleType, setSingleType] = useState<'upload' | 'url'>('upload');
    const [singleUrl, setSingleUrl] = useState('');
    const [singleFile, setSingleFile] = useState<File | null>(null);
    const [singleFilePreview, setSingleFilePreview] = useState<string | null>(null);
    
    const fileInputRef = useRef<HTMLInputElement>(null);

    // Local state for list to support instant updates and syncing with prop
    const [bannersList, setBannersList] = useState<BannerItem[]>([]);
    const [isSaving, setIsSaving] = useState(false);

    // Sync state with props
    useEffect(() => {
        setBannersList(banners.map(b => ({ ...b, file: null, previewUrl: null })));
    }, [banners]);

    // Handle single file preview
    useEffect(() => {
        if (!singleFile) {
            setSingleFilePreview(null);
            return;
        }
        const objectUrl = URL.createObjectURL(singleFile);
        setSingleFilePreview(objectUrl);
        return () => URL.revokeObjectURL(objectUrl);
    }, [singleFile]);

    const handleSingleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
        const file = e.target.files?.[0];
        if (file) {
            if (file.size > 5 * 1024 * 1024) {
                toast.error('File terlalu besar. Maksimal ukuran file adalah 5MB.');
                return;
            }
            setSingleFile(file);
        }
    };

    // Open Modal for adding
    const openAddModal = () => {
        setModalMode('add');
        setEditingBannerId(null);
        setSingleType('upload');
        setSingleUrl('');
        setSingleFile(null);
        setSingleFilePreview(null);
        setIsModalOpen(true);
    };

    // Open Modal for editing
    const openEditModal = (banner: BannerItem) => {
        setModalMode('edit');
        setEditingBannerId(banner.id);
        setSingleType(banner.type);
        setSingleUrl(banner.type === 'url' ? banner.value : '');
        setSingleFile(null);
        setSingleFilePreview(banner.type === 'upload' ? banner.file_url : null);
        setIsModalOpen(true);
    };

    // Save individual banner item to list, and submit immediately
    const saveBanner = () => {
        let updatedBanners = [...bannersList];

        if (modalMode === 'add') {
            const newItemId = generateId();
            const newItem: any = {
                id: newItemId,
                type: singleType,
                url: singleType === 'url' ? singleUrl : '',
                file_url: singleType === 'upload' ? singleFilePreview || '' : '',
                value: singleType === 'url' ? singleUrl : '',
                file: singleType === 'upload' ? singleFile : null,
            };
            updatedBanners.push(newItem);
        } else {
            updatedBanners = updatedBanners.map(item => {
                if (item.id === editingBannerId) {
                    return {
                        ...item,
                        type: singleType,
                        url: singleType === 'url' ? singleUrl : '',
                        file_url: singleType === 'upload' ? (singleFilePreview || item.file_url) : '',
                        value: singleType === 'url' ? singleUrl : item.value,
                        file: singleType === 'upload' ? (singleFile || item.file) : null,
                    };
                }
                return item;
            });
        }

        // Close modal
        setIsModalOpen(false);

        // Submit list immediately to save
        submitBanners(updatedBanners);
    };

    const deleteBanner = (id: string) => {
        if (!confirm('Apakah Anda yakin ingin menghapus banner ini?')) return;
        const filtered = bannersList.filter(item => item.id !== id);
        submitBanners(filtered);
    };

    const moveBanner = (index: number, direction: 'up' | 'down') => {
        const nextIndex = direction === 'up' ? index - 1 : index + 1;
        if (nextIndex < 0 || nextIndex >= bannersList.length) return;

        const updated = [...bannersList];
        const temp = updated[index];
        updated[index] = updated[nextIndex];
        updated[nextIndex] = temp;
        
        submitBanners(updated);
    };

    const submitBanners = (list: any[]) => {
        setIsSaving(true);
        router.post('/admin/banner', {
            banners: list,
            _method: 'PATCH'
        }, {
            forceFormData: true,
            onSuccess: () => {
                toast.success('Daftar banner berhasil diperbarui');
                setIsSaving(false);
            },
            onError: (err) => {
                const keys = Object.keys(err);
                if (keys.length > 0) {
                    toast.error(err[keys[0]] || 'Gagal menyimpan perubahan.');
                } else {
                    toast.error('Gagal menyimpan perubahan.');
                }
                setIsSaving(false);
            },
            onFinish: () => {
                setIsSaving(false);
            }
        });
    };

    return (
        <>
            <Head title="Admin - Kelola Banner Slider" />
            <div className="px-4 py-6 space-y-6">
                
                {/* Header section with add button */}
                <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
                    <Heading
                        title="Kelola Banner Slider"
                        description="Daftar gambar promo carousel yang tampil di bagian paling atas halaman utama Marketplace."
                    />
                    <Button 
                        type="button" 
                        onClick={openAddModal}
                        disabled={isSaving}
                        className="bg-emerald-600 hover:bg-emerald-700 text-white font-medium gap-2 shrink-0 shadow-sm"
                    >
                        <Plus className="h-4 w-4" /> Tambah Banner
                    </Button>
                </div>

                {/* CRUD Table Card */}
                <Card className="shadow-sm border border-slate-200 dark:border-slate-800">
                    <CardHeader className="py-4 border-b border-slate-100 dark:border-slate-900 bg-slate-50/30 dark:bg-slate-900/10 flex flex-row items-center justify-between">
                        <CardTitle className="text-sm font-semibold flex items-center gap-2">
                            <Globe className="h-4 w-4 text-emerald-600" />
                            Daftar Banner Aktif
                        </CardTitle>
                        {isSaving && (
                            <span className="text-xs text-slate-400 flex items-center gap-1.5">
                                <RefreshCw className="h-3 w-3 animate-spin" /> Menyimpan...
                            </span>
                        )}
                    </CardHeader>
                    
                    <CardContent className="p-0">
                        {bannersList.length === 0 ? (
                            <div className="text-center p-8 text-slate-500 italic text-sm">
                                Belum ada banner promo yang ditambahkan. Klik tombol "Tambah Banner" untuk membuat.
                            </div>
                        ) : (
                            <Table>
                                <TableHeader>
                                    <TableRow className="hover:bg-transparent">
                                        <TableHead className="w-12 text-center">No</TableHead>
                                        <TableHead className="w-24">Preview</TableHead>
                                        <TableHead className="w-24">Tipe</TableHead>
                                        <TableHead>Sumber / Detail</TableHead>
                                        <TableHead className="w-24 text-center">Urutan</TableHead>
                                        <TableHead className="w-24 text-right">Aksi</TableHead>
                                    </TableRow>
                                </TableHeader>
                                <TableBody>
                                    {bannersList.map((item, index) => {
                                        const displayUrl = item.type === 'url' ? item.url : item.file_url;
                                        
                                        return (
                                            <TableRow key={item.id} className="group">
                                                <TableCell className="text-center font-medium text-slate-500 text-xs">
                                                    {index + 1}
                                                </TableCell>
                                                <TableCell>
                                                    {displayUrl ? (
                                                        <img 
                                                            src={displayUrl} 
                                                            alt={`Preview #${index + 1}`} 
                                                            className="h-10 w-20 object-cover rounded border border-slate-100 dark:border-slate-800 shadow-sm animate-fade-in"
                                                        />
                                                    ) : (
                                                        <div className="h-10 w-20 bg-slate-100 dark:bg-slate-800 rounded flex items-center justify-center text-slate-400">
                                                            <ImageIcon className="h-4 w-4" />
                                                        </div>
                                                    )}
                                                </TableCell>
                                                <TableCell>
                                                    {item.type === 'upload' ? (
                                                        <Badge variant="outline" className="border-blue-200 bg-blue-50/50 text-blue-700 dark:border-blue-900/50 dark:bg-blue-950/20 dark:text-blue-400 text-[10px]">
                                                            File Upload
                                                        </Badge>
                                                    ) : (
                                                        <Badge variant="outline" className="border-amber-200 bg-amber-50/50 text-amber-700 dark:border-amber-900/50 dark:bg-amber-950/20 dark:text-amber-400 text-[10px]">
                                                            Link URL
                                                        </Badge>
                                                    )}
                                                </TableCell>
                                                <TableCell className="max-w-[200px] sm:max-w-xs truncate text-xs text-slate-600 dark:text-slate-400 font-mono">
                                                    {item.type === 'upload' 
                                                        ? (item.value ? item.value.replace('banners/', '') : '-') 
                                                        : item.value}
                                                </TableCell>
                                                <TableCell>
                                                    <div className="flex items-center justify-center gap-0.5">
                                                        <Button
                                                            type="button"
                                                            variant="ghost"
                                                            size="icon"
                                                            disabled={index === 0 || isSaving}
                                                            onClick={() => moveBanner(index, 'up')}
                                                            className="h-6 w-6 text-slate-500 hover:bg-slate-100"
                                                        >
                                                            <ArrowUp className="h-3.5 w-3.5" />
                                                        </Button>
                                                        <Button
                                                            type="button"
                                                            variant="ghost"
                                                            size="icon"
                                                            disabled={index === bannersList.length - 1 || isSaving}
                                                            onClick={() => moveBanner(index, 'down')}
                                                            className="h-6 w-6 text-slate-500 hover:bg-slate-100"
                                                        >
                                                            <ArrowDown className="h-3.5 w-3.5" />
                                                        </Button>
                                                    </div>
                                                </TableCell>
                                                <TableCell className="text-right">
                                                    <div className="flex items-center justify-end gap-1">
                                                        <Button
                                                            type="button"
                                                            variant="ghost"
                                                            size="icon"
                                                            disabled={isSaving}
                                                            onClick={() => openEditModal(item)}
                                                            className="h-7 w-7 text-slate-600 hover:bg-slate-100"
                                                            title="Edit"
                                                        >
                                                            <Pencil className="h-3.5 w-3.5" />
                                                        </Button>
                                                        <Button
                                                            type="button"
                                                            variant="ghost"
                                                            size="icon"
                                                            disabled={isSaving}
                                                            onClick={() => deleteBanner(item.id)}
                                                            className="h-7 w-7 text-rose-500 hover:text-rose-600 hover:bg-rose-50"
                                                            title="Hapus"
                                                        >
                                                            <Trash2 className="h-3.5 w-3.5" />
                                                        </Button>
                                                    </div>
                                                </TableCell>
                                            </TableRow>
                                        );
                                    })}
                                </TableBody>
                            </Table>
                        )}
                    </CardContent>
                </Card>

                {/* Specs Card */}
                <Card className="border border-slate-200 dark:border-slate-800 shadow-sm">
                    <CardHeader className="py-3.5">
                        <CardTitle className="text-sm font-semibold flex items-center gap-2">
                            <Sparkles className="h-4 w-4 text-amber-500" />
                            Panduan Carousel Banner
                        </CardTitle>
                    </CardHeader>
                    <CardContent className="text-xs text-slate-600 dark:text-slate-400 space-y-3">
                        <p>
                            Banner promo di atas akan otomatis diubah menjadi slider carousel di beranda marketplace.
                        </p>
                        <ul className="list-disc pl-5 space-y-1">
                            <li><strong>Optimasi Kecepatan:</strong> Setiap file gambar yang diunggah dikompresi ke WebP (lebar maks 1920px) secara otomatis di server.</li>
                            <li><strong>Rekomendasi Dimensi:</strong> Gunakan rasio 3:1 (misal 1920 x 640 piksel) agar tinggi slider seragam dan tidak terpotong.</li>
                        </ul>
                    </CardContent>
                </Card>
            </div>

            {/* CRUD Add/Edit Dialog Modal */}
            <Dialog open={isModalOpen} onOpenChange={setIsModalOpen}>
                <DialogContent className="max-w-md">
                    <DialogHeader>
                        <DialogTitle className="text-base font-bold">
                            {modalMode === 'add' ? 'Tambah Banner Promo' : 'Edit Banner Promo'}
                        </DialogTitle>
                        <DialogDescription className="text-xs">
                            Isi detail banner di bawah ini. File gambar yang diunggah akan otomatis dikompresi.
                        </DialogDescription>
                    </DialogHeader>

                    <div className="space-y-4 py-3">
                        {/* Selector type */}
                        <div className="space-y-1.5">
                            <Label className="text-xs font-semibold">Tipe Sumber Banner</Label>
                            <div className="grid grid-cols-2 gap-2">
                                <button
                                    type="button"
                                    onClick={() => setSingleType('upload')}
                                    className={`flex items-center justify-center gap-2 rounded-lg border p-2.5 text-center cursor-pointer transition-all ${
                                        singleType === 'upload'
                                            ? 'border-emerald-600 bg-emerald-50/10 text-emerald-950 dark:text-emerald-300 dark:border-emerald-500 font-semibold text-xs'
                                            : 'border-slate-200 dark:border-slate-800 bg-transparent hover:bg-slate-50 dark:hover:bg-slate-900 text-slate-700 dark:text-slate-300 text-xs'
                                    }`}
                                >
                                    <UploadCloud className="h-4 w-4" />
                                    <span>Upload File</span>
                                </button>
                                <button
                                    type="button"
                                    onClick={() => setSingleType('url')}
                                    className={`flex items-center justify-center gap-2 rounded-lg border p-2.5 text-center cursor-pointer transition-all ${
                                        singleType === 'url'
                                            ? 'border-emerald-600 bg-emerald-50/10 text-emerald-950 dark:text-emerald-300 dark:border-emerald-500 font-semibold text-xs'
                                            : 'border-slate-200 dark:border-slate-800 bg-transparent hover:bg-slate-50 dark:hover:bg-slate-900 text-slate-700 dark:text-slate-300 text-xs'
                                    }`}
                                >
                                    <Link2 className="h-4 w-4" />
                                    <span>Gunakan URL</span>
                                </button>
                            </div>
                        </div>

                        {/* File Upload UI */}
                        {singleType === 'upload' ? (
                            <div className="space-y-2">
                                <Label className="text-xs font-semibold">Pilih File Gambar</Label>
                                <div 
                                    onClick={() => fileInputRef.current?.click()}
                                    className="border border-dashed border-slate-300 dark:border-slate-800 rounded-lg p-5 text-center hover:bg-slate-50/50 dark:hover:bg-slate-900/50 cursor-pointer transition-all flex flex-col items-center justify-center min-h-[120px]"
                                >
                                    <input 
                                        type="file" 
                                        ref={fileInputRef}
                                        onChange={handleSingleFileChange}
                                        accept="image/*"
                                        className="hidden"
                                    />
                                    
                                    {singleFilePreview ? (
                                        <div className="space-y-2 w-full">
                                            <img 
                                                src={singleFilePreview} 
                                                alt="Preview" 
                                                className="max-h-24 object-cover rounded mx-auto border"
                                            />
                                            <div className="text-[10px] text-emerald-600 dark:text-emerald-400 font-medium truncate max-w-[200px] mx-auto">
                                                {singleFile ? singleFile.name : 'Menggunakan file banner aktif'}
                                            </div>
                                        </div>
                                    ) : (
                                        <>
                                            <UploadCloud className="h-6 w-6 text-slate-400 mb-1" />
                                            <span className="text-xs font-semibold text-slate-700 dark:text-slate-300">Klik untuk mencari file</span>
                                            <span className="text-[10px] text-slate-400 mt-0.5">Maksimal 5MB (PNG, JPG, JPEG, WebP)</span>
                                        </>
                                    )}
                                </div>
                            </div>
                        ) : (
                            // URL input UI
                            <div className="space-y-2">
                                <Label htmlFor="dialog_url" className="text-xs font-semibold">Tautan URL Gambar</Label>
                                <div className="relative">
                                    <Link2 className="absolute left-3 top-3 h-3.5 w-3.5 text-slate-400" />
                                    <Input
                                        id="dialog_url"
                                        placeholder="https://example.com/gambar-promo.jpg"
                                        value={singleUrl}
                                        onChange={(e) => setSingleUrl(e.target.value)}
                                        className="pl-9 text-xs"
                                    />
                                </div>
                                
                                {singleUrl && (
                                    <div className="space-y-1">
                                        <span className="text-[10px] text-slate-400 font-medium">Preview URL:</span>
                                        <img 
                                            src={singleUrl} 
                                            alt="URL Preview" 
                                            className="max-h-24 object-cover rounded border mx-auto"
                                            onError={(e) => {
                                                (e.target as HTMLImageElement).style.display = 'none';
                                              }}
                                        />
                                    </div>
                                )}
                            </div>
                        )}
                    </div>

                    <DialogFooter className="gap-2 sm:gap-0 border-t border-slate-100 dark:border-slate-800 pt-3 mt-2">
                        <Button
                            type="button"
                            variant="outline"
                            onClick={() => setIsModalOpen(false)}
                            className="text-xs h-9"
                        >
                            Batal
                        </Button>
                        <Button
                            type="button"
                            onClick={saveBanner}
                            disabled={isSaving}
                            className="bg-emerald-600 hover:bg-emerald-700 text-white text-xs h-9"
                        >
                            Simpan
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>
        </>
    );
}

BannerManagement.layout = {
    breadcrumbs: [{ title: 'Admin', href: home() }, { title: 'Banner' }],
};

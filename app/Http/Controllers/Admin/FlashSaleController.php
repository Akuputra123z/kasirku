<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\FlashSale;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Inertia\Inertia;
use Inertia\Response;

class FlashSaleController extends Controller
{
    public function index(): Response
    {
        $flashSales = FlashSale::query()
            ->orderBy('starts_at', 'desc')
            ->paginate(10)
            ->through(function ($sale) {
                // Determine status label
                $status = 'ended';
                if ($sale->starts_at->isFuture()) {
                    $status = 'upcoming';
                } elseif ($sale->ends_at->isFuture()) {
                    $status = 'active';
                }

                return [
                    'id' => $sale->id,
                    'name' => $sale->name,
                    'description' => $sale->description,
                    'banner_url' => $sale->banner ? Storage::disk('public')->url($sale->banner) : null,
                    'starts_at' => $sale->starts_at->toIso8601String(),
                    'ends_at' => $sale->ends_at->toIso8601String(),
                    'is_published' => $sale->is_published,
                    'status' => $status,
                    'items_count' => $sale->items()->count(),
                ];
            });

        return Inertia::render('admin/flash-sales/index', [
            'flashSales' => $flashSales,
        ]);
    }

    public function store(Request $request): RedirectResponse
    {
        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'description' => 'nullable|string',
            'starts_at' => 'required|date',
            'ends_at' => 'required|date|after:starts_at',
            'is_published' => 'boolean',
            'banner_file' => 'nullable|image|mimes:jpeg,png,jpg,webp,gif|max:5120',
        ]);

        $data = [
            'tenant_id' => null, // Central event
            'name' => $validated['name'],
            'description' => $validated['description'] ?? null,
            'starts_at' => $validated['starts_at'],
            'ends_at' => $validated['ends_at'],
            'is_published' => $validated['is_published'] ?? true,
        ];

        if ($request->hasFile('banner_file')) {
            $data['banner'] = $this->optimizeAndSaveBanner($request->file('banner_file'));
        }

        FlashSale::create($data);

        return back()->with('success', 'Event Flash Sale berhasil dibuat.');
    }

    public function update(Request $request, int $id): RedirectResponse
    {
        $sale = FlashSale::findOrFail($id);

        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'description' => 'nullable|string',
            'starts_at' => 'required|date',
            'ends_at' => 'required|date|after:starts_at',
            'is_published' => 'boolean',
            'banner_file' => 'nullable|image|mimes:jpeg,png,jpg,webp,gif|max:5120',
        ]);

        $data = [
            'name' => $validated['name'],
            'description' => $validated['description'] ?? null,
            'starts_at' => $validated['starts_at'],
            'ends_at' => $validated['ends_at'],
            'is_published' => $validated['is_published'] ?? true,
        ];

        if ($request->hasFile('banner_file')) {
            if ($sale->banner) {
                Storage::disk('public')->delete($sale->banner);
            }
            $data['banner'] = $this->optimizeAndSaveBanner($request->file('banner_file'));
        }

        $sale->update($data);

        return back()->with('success', 'Event Flash Sale berhasil diperbarui.');
    }

    public function destroy(int $id): RedirectResponse
    {
        $sale = FlashSale::findOrFail($id);

        if ($sale->banner) {
            Storage::disk('public')->delete($sale->banner);
        }

        $sale->delete();

        return back()->with('success', 'Event Flash Sale berhasil dihapus.');
    }

    private function optimizeAndSaveBanner($file): string
    {
        if (!function_exists('imagecreatefromstring') || !function_exists('imagewebp')) {
            return $file->store('flash-sales', 'public');
        }

        $image = @imagecreatefromstring(file_get_contents($file->getRealPath()));
        if (!$image) {
            return $file->store('flash-sales', 'public');
        }

        $width = imagesx($image);
        $height = imagesy($image);
        $maxWidth = 1200;

        if ($width > $maxWidth) {
            $newWidth = $maxWidth;
            $newHeight = (int) (($height / $width) * $maxWidth);
            $resizedImage = imagecreatetruecolor($newWidth, $newHeight);

            imagealphablending($resizedImage, false);
            imagesavealpha($resizedImage, true);

            imagecopyresampled($resizedImage, $image, 0, 0, 0, 0, $newWidth, $newHeight, $width, $height);
            imagedestroy($image);
            $image = $resizedImage;
        }

        $filename = 'flash-sales/' . uniqid() . '.webp';
        $tempPath = tempnam(sys_get_temp_dir(), 'fs_banner');
        
        if (imagewebp($image, $tempPath, 80)) {
            Storage::disk('public')->put($filename, fopen($tempPath, 'r'));
            @unlink($tempPath);
            imagedestroy($image);
            return $filename;
        }

        imagedestroy($image);
        return $file->store('flash-sales', 'public');
    }
}

<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\AppSetting;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Inertia\Inertia;
use Inertia\Response;

class BannerController extends Controller
{
    public function show(): Response
    {
        $rawBanners = AppSetting::get('landing_page_banner');
        $banners = [];

        if ($rawBanners) {
            $decoded = json_decode($rawBanners, true);
            if (json_last_error() === JSON_ERROR_NONE && is_array($decoded)) {
                $banners = $decoded;
            } else {
                // Backward compatibility for old single banner format
                $banners = [
                    [
                        'id' => 'initial-banner',
                        'type' => str_starts_with($rawBanners, 'http') ? 'url' : 'upload',
                        'value' => $rawBanners,
                    ]
                ];
            }
        }

        // Resolve URLs for rendering
        $bannersList = array_map(fn ($item) => [
            'id' => $item['id'] ?? uniqid(),
            'type' => $item['type'] ?? 'none',
            'url' => ($item['type'] ?? '') === 'url' ? ($item['value'] ?? '') : '',
            'file_url' => ($item['type'] ?? '') === 'upload' ? Storage::disk('public')->url($item['value']) : '',
            'value' => $item['value'] ?? '',
        ], $banners);

        return Inertia::render('admin/banner', [
            'banners' => $bannersList
        ]);
    }

    public function update(Request $request): RedirectResponse
    {
        $validated = $request->validate([
            'banners' => 'nullable|array',
            'banners.*.id' => 'required',
            'banners.*.type' => 'required|in:upload,url',
            'banners.*.url' => 'nullable',
            'banners.*.value' => 'nullable',
            'banners.*.file' => 'nullable|image|mimes:jpeg,png,jpg,gif,webp|max:5120', // Max 5MB
        ]);

        $inputBanners = $validated['banners'] ?? [];
        $newBanners = [];
        $newFilesToKeep = [];

        // Fetch old banners to know what files to delete later
        $rawOldBanners = AppSetting::get('landing_page_banner');
        $oldFilePaths = [];
        if ($rawOldBanners) {
            $decodedOld = json_decode($rawOldBanners, true);
            if (json_last_error() === JSON_ERROR_NONE && is_array($decodedOld)) {
                foreach ($decodedOld as $oldItem) {
                    if (($oldItem['type'] ?? '') === 'upload' && !empty($oldItem['value'])) {
                        $oldFilePaths[] = $oldItem['value'];
                    }
                }
            } else {
                if (!str_starts_with($rawOldBanners, 'http')) {
                    $oldFilePaths[] = $rawOldBanners;
                }
            }
        }

        foreach ($inputBanners as $index => $item) {
            $type = $item['type'];
            $id = $item['id'];
            $value = '';

            if ($type === 'url') {
                $url = $item['url'] ?? '';
                if (empty($url) || !filter_var($url, FILTER_VALIDATE_URL)) {
                    return back()->withErrors(["banners.{$index}.url" => 'Format URL tidak valid.']);
                }
                $value = $url;
            } elseif ($type === 'upload') {
                // If a new file is uploaded
                if ($request->hasFile("banners.{$index}.file")) {
                    $value = $this->optimizeAndSaveImage($request->file("banners.{$index}.file"));
                } else {
                    // Keep existing file path
                    $value = $item['value'] ?? '';
                    if (empty($value)) {
                        return back()->withErrors(["banners.{$index}.file" => 'File gambar banner wajib diunggah.']);
                    }
                }
                $newFilesToKeep[] = $value;
            }

            $newBanners[] = [
                'id' => $id,
                'type' => $type,
                'value' => $value,
            ];
        }

        // Clean up deleted files from disk
        foreach ($oldFilePaths as $oldPath) {
            if (!in_array($oldPath, $newFilesToKeep)) {
                Storage::disk('public')->delete($oldPath);
            }
        }

        if (empty($newBanners)) {
            AppSetting::set('landing_page_banner', null);
        } else {
            AppSetting::set('landing_page_banner', json_encode($newBanners));
        }

        return back()->with('success', 'Banner-banner berhasil diperbarui');
    }

    private function optimizeAndSaveImage($file): string
    {
        if (!function_exists('imagecreatefromstring') || !function_exists('imagewebp')) {
            return $file->store('banners', 'public');
        }

        $image = @imagecreatefromstring(file_get_contents($file->getRealPath()));
        if (!$image) {
            return $file->store('banners', 'public');
        }

        $width = imagesx($image);
        $height = imagesy($image);
        $maxWidth = 1920;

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

        $filename = 'banners/' . uniqid() . '.webp';
        $tempPath = tempnam(sys_get_temp_dir(), 'banner');
        
        if (imagewebp($image, $tempPath, 80)) {
            Storage::disk('public')->put($filename, fopen($tempPath, 'r'));
            @unlink($tempPath);
            imagedestroy($image);
            return $filename;
        }

        imagedestroy($image);
        return $file->store('banners', 'public');
    }
}

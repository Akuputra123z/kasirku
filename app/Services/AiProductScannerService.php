<?php

namespace App\Services;

use App\Models\AiUsageLog;
use App\Models\Product;
use App\Models\Tenant;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use RuntimeException;

class AiProductScannerService
{
    private const FEATURE = 'pos_vision_scan';

    private const MAX_CATALOG_ITEMS = 250;

    /**
     * Memindai foto barang menggunakan Gemini Vision dan mencocokkannya
     * secara ketat hanya ke katalog produk aktif milik tenant saat ini.
     *
     * @return array<string, mixed>
     */
    public function scanImage(UploadedFile $image, Tenant $tenant, int $userId): array
    {
        $apiKey = trim((string) config('services.gemini.api_key', ''), " \t\n\r\0\x0B\"'<>");
        if ($apiKey === '') {
            throw new RuntimeException('Fitur AI Kamera belum diaktifkan di server.');
        }

        $dailyLimit = $tenant->isPremium()
            ? (int) config('services.gemini.daily_limit_pro', 500)
            : (int) config('services.gemini.daily_limit_free', 20);

        $usedToday = AiUsageLog::where('feature', self::FEATURE)
            ->where('created_at', '>=', now()->startOfDay())
            ->whereIn('status', ['success', 'empty'])
            ->count();

        if ($usedToday >= $dailyLimit) {
            throw new RuntimeException("Kuota AI Kamera hari ini sudah habis ({$dailyLimit} scan/hari). Coba lagi besok atau upgrade ke MejaKas Pro.");
        }

        $catalog = $this->getCachedCatalog($tenant->id);
        if ($catalog === []) {
            throw new RuntimeException('Katalog produk toko masih kosong. Tambahkan produk terlebih dahulu.');
        }

        $catalogById = [];
        $catalogLines = [];
        foreach ($catalog as $item) {
            $catalogById[(int) $item['id']] = $item;
            $cat = $item['category'] !== '' ? $item['category'] : 'Umum';
            $catalogLines[] = "{$item['id']}|{$item['name']}|{$cat}";
        }

        $mimeType = $image->getMimeType() ?: 'image/jpeg';
        $base64Image = base64_encode((string) file_get_contents($image->getRealPath()));
        $model = (string) config('services.gemini.model', 'gemini-3.5-flash-lite');

        $prompt = implode("\n", [
            'Kamu adalah asisten visual kasir POS UMKM Indonesia.',
            'Analisis foto barang yang dikirim dan cocokkan HANYA dengan daftar katalog toko di bawah ini (format: id|nama_produk|kategori).',
            'Aturan ketat:',
            '1. Hitung jumlah (quantity) tiap produk jika ada beberapa barang yang sama di foto.',
            '2. HANYA kembalikan product_id yang benar-benar ada pada daftar katalog di bawah. JANGAN mengarang ID.',
            '3. Berikan confidence 0.0 sampai 1.0 berdasarkan kecocokan merek, tulisan kemasan, rasa, ukuran, atau wujud fisik.',
            '4. Abaikan benda latar belakang (tangan, meja, struk, HP). Jika ada barang jualan yang jelas terlihat namun tidak ada di katalog, tulis namanya di unmatched_labels.',
            '',
            'KATALOG TOKO:',
            implode("\n", $catalogLines),
        ]);

        $startedAt = microtime(true);
        $endpoint = "https://generativelanguage.googleapis.com/v1beta/models/{$model}:generateContent";

        $response = Http::timeout(20)
            ->withOptions([
                'curl' => [
                    CURLOPT_IPRESOLVE => CURL_IPRESOLVE_V4,
                ],
            ])
            ->withHeaders([
                'x-goog-api-key' => $apiKey,
                'Content-Type' => 'application/json',
            ])
            ->post($endpoint, [
                'contents' => [
                    [
                        'parts' => [
                            ['text' => $prompt],
                            [
                                'inline_data' => [
                                    'mime_type' => $mimeType,
                                    'data' => $base64Image,
                                ],
                            ],
                        ],
                    ],
                ],
                'generationConfig' => [
                    'temperature' => 0.1,
                    'responseMimeType' => 'application/json',
                    'responseSchema' => [
                        'type' => 'OBJECT',
                        'properties' => [
                            'items' => [
                                'type' => 'ARRAY',
                                'items' => [
                                    'type' => 'OBJECT',
                                    'properties' => [
                                        'product_id' => ['type' => 'INTEGER'],
                                        'quantity' => ['type' => 'INTEGER'],
                                        'confidence' => ['type' => 'NUMBER'],
                                        'reason' => ['type' => 'STRING'],
                                    ],
                                    'required' => ['product_id', 'quantity', 'confidence'],
                                ],
                            ],
                            'unmatched_labels' => [
                                'type' => 'ARRAY',
                                'items' => ['type' => 'STRING'],
                            ],
                        ],
                        'required' => ['items', 'unmatched_labels'],
                    ],
                ],
            ]);

        $latencyMs = (int) round((microtime(true) - $startedAt) * 1000);

        if (! $response->ok()) {
            Log::warning('Gemini AI product scan failed', [
                'tenant_id' => $tenant->id,
                'status' => $response->status(),
                'body' => mb_substr($response->body(), 0, 500),
            ]);

            AiUsageLog::create([
                'user_id' => $userId,
                'feature' => self::FEATURE,
                'model' => $model,
                'matched_items' => 0,
                'latency_ms' => $latencyMs,
                'status' => 'failed',
                'created_at' => now(),
            ]);

            if ($response->status() === 429) {
                throw new RuntimeException('Batas permintaan AI sementara tercapai. Tunggu beberapa detik lalu coba lagi.');
            }

            $apiMsg = trim((string) data_get($response->json(), 'error.message', ''));
            $detail = $apiMsg !== '' ? ' — '.mb_substr($apiMsg, 0, 140) : '';

            throw new RuntimeException('Layanan AI Kamera gagal (HTTP '.$response->status().')'.$detail);
        }

        $body = $response->json();
        $usage = $body['usageMetadata'] ?? [];
        $rawText = (string) ($body['candidates'][0]['content']['parts'][0]['text'] ?? '{}');
        $parsed = json_decode($rawText, true);

        if (! is_array($parsed)) {
            $parsed = ['items' => [], 'unmatched_labels' => []];
        }

        // Zero-Trust: validasi product_id terhadap database & gabungkan duplikat
        $merged = [];
        foreach (($parsed['items'] ?? []) as $row) {
            if (! is_array($row)) {
                continue;
            }
            $pid = (int) ($row['product_id'] ?? 0);
            $confidence = (float) ($row['confidence'] ?? 0);
            $qty = max(1, (int) ($row['quantity'] ?? 1));

            if ($confidence < 0.45 || ! isset($catalogById[$pid])) {
                continue;
            }

            if (isset($merged[$pid])) {
                $merged[$pid]['quantity'] += $qty;
                $merged[$pid]['confidence'] = max($merged[$pid]['confidence'], $confidence);
            } else {
                $merged[$pid] = [
                    'product_id' => $pid,
                    'quantity' => $qty,
                    'confidence' => round(min(1.0, $confidence), 2),
                    'reason' => trim((string) ($row['reason'] ?? '')),
                ];
            }
        }

        // Baca stok & harga resmi terbaru dari database untuk produk yang cocok
        $matchedItems = [];
        if ($merged !== []) {
            $freshProducts = Product::whereIn('id', array_keys($merged))
                ->where('status', 'active')
                ->get(['id', 'name', 'sku', 'price', 'stock', 'image'])
                ->keyBy('id');

            foreach ($merged as $pid => $m) {
                $product = $freshProducts->get($pid);
                if (! $product) {
                    continue;
                }
                $maxQty = max(1, (int) $product->stock);
                $matchedItems[] = [
                    'product_id' => $product->id,
                    'name' => $product->name,
                    'sku' => $product->sku ?? '',
                    'price' => (float) $product->price,
                    'stock' => (int) $product->stock,
                    'image_url' => $product->image ? Storage::disk('public')->url($product->image) : null,
                    'quantity' => min($m['quantity'], $maxQty),
                    'confidence' => $m['confidence'],
                    'auto_selected' => $m['confidence'] >= 0.70 && $product->stock > 0,
                    'reason' => $m['reason'],
                ];
            }

            usort($matchedItems, fn ($a, $b) => $b['confidence'] <=> $a['confidence']);
        }

        $unmatchedLabels = array_values(array_unique(array_filter(array_map(
            fn ($v) => trim((string) $v),
            is_array($parsed['unmatched_labels'] ?? null) ? $parsed['unmatched_labels'] : [],
        ))));

        AiUsageLog::create([
            'user_id' => $userId,
            'feature' => self::FEATURE,
            'model' => $model,
            'matched_items' => count($matchedItems),
            'prompt_tokens' => (int) ($usage['promptTokenCount'] ?? 0),
            'output_tokens' => (int) ($usage['candidatesTokenCount'] ?? 0),
            'latency_ms' => $latencyMs,
            'status' => count($matchedItems) > 0 ? 'success' : 'empty',
            'created_at' => now(),
        ]);

        $newUsed = $usedToday + 1;

        return [
            'matched_items' => $matchedItems,
            'unmatched_labels' => array_slice($unmatchedLabels, 0, 5),
            'latency_ms' => $latencyMs,
            'quota' => [
                'used' => $newUsed,
                'limit' => $dailyLimit,
                'remaining' => max(0, $dailyLimit - $newUsed),
            ],
        ];
    }

    /**
     * Ambil katalog ringkas tenant dalam bentuk plain PHP array (aman untuk CACHE_STORE=file).
     *
     * @return list<array{id: int, name: string, category: string}>
     */
    private function getCachedCatalog(int $tenantId): array
    {
        return Cache::remember("ai:catalog:v1:{$tenantId}", 300, function () {
            return Product::with('category:id,name')
                ->where('status', 'active')
                ->orderByRaw('CASE WHEN stock > 0 THEN 0 ELSE 1 END')
                ->latest('updated_at')
                ->limit(self::MAX_CATALOG_ITEMS)
                ->get(['id', 'name', 'category_id'])
                ->map(fn (Product $p) => [
                    'id' => (int) $p->id,
                    'name' => trim((string) $p->name),
                    'category' => trim((string) ($p->category?->name ?? '')),
                ])
                ->values()
                ->all();
        });
    }
}

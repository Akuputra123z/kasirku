<?php

namespace App\Http\Controllers\Webhook;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Services\PpobReconciliationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

/**
 * Webhook resmi Digiflazz (`POST /webhook/digiflazz`).
 *
 * Spesifikasi keamanan Digiflazz:
 * - Header `X-Hub-Signature: sha1=<HMAC-SHA1(rawBody, DIGIFLAZZ_WEBHOOK_SECRET)>`
 * - Fail-closed di produksi jika `DIGIFLAZZ_WEBHOOK_SECRET` belum dikonfigurasi
 *   atau signature tidak cocok (`HTTP 403` / `503`).
 * - Idempotent & atomic melalui `PpobReconciliationService`.
 */
class DigiflazzWebhookController extends Controller
{
    public function __construct(
        private readonly PpobReconciliationService $reconciliation,
    ) {}

    public function handle(Request $request): JsonResponse
    {
        $secret = trim((string) config('digiflazz.webhook_secret', ''));
        $rawBody = $request->getContent();
        $signatureHeader = trim((string) $request->header('X-Hub-Signature', ''));

        if ($secret === '') {
            if (! app()->environment(['local', 'testing'])) {
                Log::error('Digiflazz webhook rejected: DIGIFLAZZ_WEBHOOK_SECRET is not configured.');

                return response()->json([
                    'status' => 'error',
                    'message' => 'Webhook secret not configured.',
                ], 503);
            }
        } else {
            $expected = 'sha1='.hash_hmac('sha1', $rawBody, $secret);
            if ($signatureHeader === '' || ! hash_equals($expected, $signatureHeader)) {
                Log::warning('Digiflazz webhook rejected: invalid X-Hub-Signature.', [
                    'ip' => $request->ip(),
                    'event' => $request->header('X-Digiflazz-Event'),
                ]);

                return response()->json([
                    'status' => 'error',
                    'message' => 'Invalid signature.',
                ], 403);
            }
        }

        $payload = $request->json()->all();
        $data = is_array($payload['data'] ?? null) ? $payload['data'] : $payload;

        if (! is_array($data)) {
            return response()->json([
                'status' => 'ignored',
                'message' => 'Empty payload.',
            ]);
        }

        $refId = trim((string) ($data['ref_id'] ?? ''));
        $status = trim((string) ($data['status'] ?? ''));

        // Event ping / test dari Dashboard Digiflazz
        if ($refId === '' || $status === '') {
            return response()->json([
                'status' => 'ok',
                'message' => 'Webhook ping acknowledged.',
            ]);
        }

        $order = Order::where('type', 'ppob')
            ->where('digiflazz_ref_id', $refId)
            ->first();

        if (! $order) {
            Log::info('Digiflazz webhook ignored: order not found for ref_id', [
                'ref_id' => $refId,
                'status' => $status,
            ]);

            return response()->json([
                'status' => 'ignored',
                'message' => 'Order not found.',
            ]);
        }

        $result = $this->reconciliation->applyStatusUpdate($order, $data, 'webhook');

        return response()->json([
            'status' => 'ok',
            'order_number' => $result['order']->order_number,
            'digiflazz_status' => $result['status'],
            'changed' => $result['changed'],
            'refunded' => $result['refunded'],
        ]);
    }
}

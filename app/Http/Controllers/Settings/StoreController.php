<?php

namespace App\Http\Controllers\Settings;

use App\Http\Controllers\Controller;
use App\Services\QrisDynamicService;
use App\Support\BusinessCategories;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;
use Inertia\Response;
use InvalidArgumentException;

class StoreController extends Controller
{
    public function edit(Request $request, QrisDynamicService $qris): Response
    {
        $tenant = tenant();

        if (! $tenant) {
            abort(404);
        }

        $staticPayload = $tenant->settings['qris_static_payload'] ?? '';
        $previewSvg = null;

        if ($staticPayload !== '') {
            try {
                $dynamicSample = $qris->generateDynamicPayload($staticPayload, 10000);
                $previewSvg = $qris->renderSvg($dynamicSample, 5);
            } catch (InvalidArgumentException) {
                $previewSvg = null;
            }
        }

        return Inertia::render('settings/store', [
            'qrisConfig' => [
                'payload' => $staticPayload,
                'merchant_name' => $tenant->settings['qris_merchant_name'] ?? '',
                'merchant_city' => $tenant->settings['qris_merchant_city'] ?? '',
                'preview_svg' => $previewSvg,
            ],
        ]);
    }

    public function previewQris(Request $request, QrisDynamicService $qris): JsonResponse
    {
        if (! tenant()) {
            abort(404);
        }

        $validated = $request->validate([
            'payload' => ['required', 'string', 'max:1000'],
            'amount' => ['nullable', 'integer', 'min:1', 'max:1000000000'],
        ]);

        try {
            $info = $qris->parseAndValidate($validated['payload']);
            $amount = (int) ($validated['amount'] ?? 10000);
            $dynamicPayload = $qris->generateDynamicPayload($info['payload'], $amount);
            $svg = $qris->renderSvg($dynamicPayload, 5);

            return response()->json([
                'valid' => true,
                'payload' => $info['payload'],
                'merchant_name' => $info['merchant_name'],
                'merchant_city' => $info['merchant_city'],
                'amount' => $amount,
                'svg' => $svg,
            ]);
        } catch (InvalidArgumentException $e) {
            return response()->json([
                'valid' => false,
                'message' => $e->getMessage(),
            ], 422);
        }
    }

    public function update(Request $request, QrisDynamicService $qris): RedirectResponse
    {
        $tenant = tenant();

        if (! $tenant) {
            abort(404);
        }

        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'business_category' => ['nullable', 'string', Rule::in(BusinessCategories::keys())],
            'address' => ['nullable', 'string', 'max:500'],
            'phone' => ['nullable', 'string', 'max:50'],
            'logo' => ['nullable', 'image', 'max:2048'],
            'color_theme' => ['nullable', 'string', 'in:default,emerald,violet,amber,rose,blue,slate'],
            'points_per_currency' => ['nullable', 'integer', 'min:1', 'max:1000000'],
            'point_value' => ['nullable', 'integer', 'min:1', 'max:100000'],
            'min_redeem_points' => ['nullable', 'integer', 'min:1', 'max:100000'],
            'receipt_footer' => ['nullable', 'string', 'max:200'],
            'print_driver' => ['nullable', 'string', 'in:file,usb,bluetooth,network,windows'],
            'print_paper_size' => ['nullable', 'string', 'in:58,80'],
            'print_usb_printer' => ['nullable', 'string', 'max:255'],
            'print_bluetooth_device' => ['nullable', 'string', 'max:255'],
            'print_bluetooth_mac' => ['nullable', 'string', 'max:255'],
            'print_network_host' => ['nullable', 'string', 'max:255'],
            'print_network_port' => ['nullable', 'integer', 'min:1', 'max:65535'],
            'print_windows_printer' => ['nullable', 'string', 'max:255'],
            'city' => ['nullable', 'string', 'max:255'],
            'province' => ['nullable', 'string', 'max:255'],
            'rajaongkir_city_id' => ['nullable', 'string', 'max:10'],
            'shipping_cost' => ['nullable', 'numeric', 'min:0', 'max:999999999'],
            'store_description' => ['nullable', 'string', 'max:1000'],
            'qris_static_payload' => ['nullable', 'string', 'max:1000'],
        ]);

        $qrisPayload = trim((string) ($validated['qris_static_payload'] ?? ''));
        $qrisMerchantName = null;
        $qrisMerchantCity = null;

        if ($qrisPayload !== '') {
            try {
                $parsedQris = $qris->parseAndValidate($qrisPayload);
                $qrisPayload = $parsedQris['payload'];
                $qrisMerchantName = $parsedQris['merchant_name'];
                $qrisMerchantCity = $parsedQris['merchant_city'];
            } catch (InvalidArgumentException $e) {
                throw ValidationException::withMessages([
                    'qris_static_payload' => $e->getMessage(),
                ]);
            }
        }

        $tenant->name = $validated['name'];
        if (array_key_exists('business_category', $validated) && $validated['business_category'] !== null) {
            $tenant->business_category = BusinessCategories::normalize($validated['business_category']);
        }
        $tenant->address = $validated['address'] ?? '';
        $tenant->phone = $validated['phone'] ?? '';
        $tenant->city = $validated['city'] ?? '';
        $tenant->province = $validated['province'] ?? '';
        $tenant->rajaongkir_city_id = $validated['rajaongkir_city_id'] ?? '';
        $tenant->shipping_cost = $validated['shipping_cost'] ?? 0;
        $tenant->store_description = $validated['store_description'] ?? '';

        if ($request->hasFile('logo')) {
            if ($tenant->logo) {
                Storage::disk('public')->delete($tenant->logo);
            }
            $tenant->logo = $request->file('logo')->store('logos/'.$tenant->id, 'public');
        }

        if (isset($validated['color_theme'])) {
            $tenant->color_theme = $validated['color_theme'];
        }

        $settings = array_merge($tenant->settings ?? [], [
            'points_per_currency' => (int) ($validated['points_per_currency'] ?? 10000),
            'point_value' => (int) ($validated['point_value'] ?? 100),
            'min_redeem_points' => (int) ($validated['min_redeem_points'] ?? 100),
            'receipt_footer' => $validated['receipt_footer'] ?? 'TERIMA KASIH',
            'qris_static_payload' => $qrisPayload !== '' ? $qrisPayload : null,
            'qris_merchant_name' => $qrisMerchantName,
            'qris_merchant_city' => $qrisMerchantCity,
            'printing' => [
                'driver' => $validated['print_driver'] ?? 'file',
                'paper_size' => $validated['print_paper_size'] ?? '58',
                'connectors' => [
                    'usb' => [
                        'printer' => $validated['print_usb_printer'] ?? '',
                    ],
                    'bluetooth' => [
                        'device' => $validated['print_bluetooth_device'] ?? '',
                        'mac' => $validated['print_bluetooth_mac'] ?? '',
                    ],
                    'network' => [
                        'host' => $validated['print_network_host'] ?? '127.0.0.1',
                        'port' => (int) ($validated['print_network_port'] ?? 9100),
                    ],
                    'windows' => [
                        'printer' => $validated['print_windows_printer'] ?? '',
                    ],
                ],
            ],
        ]);
        $tenant->settings = $settings;

        $tenant->save();

        Inertia::flash('toast', ['type' => 'success', 'message' => __('Profil toko berhasil diperbarui.')]);

        return to_route('settings.store');
    }
}

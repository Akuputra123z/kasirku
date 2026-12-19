<?php

use App\Models\Tenant;
use App\Models\User;
use App\Services\QrisDynamicService;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\PermissionRegistrar;

function sampleStaticQris(string $merchantName = 'KEDAI KOPI NUSANTARA', string $merchantCity = 'BANDUNG'): string
{
    $service = app(QrisDynamicService::class);
    $merchantAccountValue = '0014ID.CO.QRIS.WWW01189360091430000012340215ID10200123456780303UMI';
    $merchantAccountTag = '26'.str_pad((string) strlen($merchantAccountValue), 2, '0', STR_PAD_LEFT).$merchantAccountValue;
    $merchantTag = '59'.str_pad((string) strlen($merchantName), 2, '0', STR_PAD_LEFT).$merchantName;
    $cityTag = '60'.str_pad((string) strlen($merchantCity), 2, '0', STR_PAD_LEFT).$merchantCity;

    $body = '000201'
        .'010211'
        .$merchantAccountTag
        .'52045812'
        .'5303360'
        .'5802ID'
        .$merchantTag
        .$cityTag
        .'610540111'
        .'6304';

    return $body.$service->crc16($body);
}

beforeEach(function () {
    app(PermissionRegistrar::class)->forgetCachedPermissions();

    $this->tenant = Tenant::factory()->create();
    Permission::firstOrCreate(['name' => 'manage-pos', 'guard_name' => 'web']);

    $this->user = User::factory()->storeOwner($this->tenant)->create();
    $this->user->givePermissionTo('manage-pos');
});

test('CRC-16/CCITT-FALSE cocok dengan vektor uji standar EMVCo', function () {
    $service = app(QrisDynamicService::class);

    expect($service->crc16('123456789'))->toBe('29B1');
});

test('konversi QRIS statis ke dinamis menyisipkan nominal dan menghitung ulang CRC16 dengan benar', function () {
    $service = app(QrisDynamicService::class);
    $staticQris = sampleStaticQris('TOKO ISMAIL PUTRA', 'BANDUNG');

    $parsedStatic = $service->parseAndValidate($staticQris);
    expect($parsedStatic['merchant_name'])->toBe('TOKO ISMAIL PUTRA');
    expect($parsedStatic['merchant_city'])->toBe('BANDUNG');
    expect($parsedStatic['initiation_method'])->toBe('11');

    $dynamicQris = $service->generateDynamicPayload($staticQris, 25000);

    // Payload dinamis harus tetap lolos validasi EMVCo & CRC16
    $parsedDynamic = $service->parseAndValidate($dynamicQris);
    expect($parsedDynamic['initiation_method'])->toBe('12');
    expect($parsedDynamic['merchant_name'])->toBe('TOKO ISMAIL PUTRA');

    $tags = collect($service->parseTlv($dynamicQris))->keyBy('tag');
    expect($tags['01']['value'])->toBe('12');
    expect($tags['54']['value'])->toBe('25000');

    // Render SVG offline
    $svg = $service->renderSvg($dynamicQris);
    expect($svg)->toContain('<svg');
});

test('QRIS dengan checksum rusak ditolak oleh validator', function () {
    $service = app(QrisDynamicService::class);
    $corrupted = substr(sampleStaticQris(), 0, -4).'0000';

    expect(fn () => $service->parseAndValidate($corrupted))
        ->toThrow(InvalidArgumentException::class);
});

test('pengaturan toko menyimpan QRIS statis dan endpoint POS menghasilkan QRIS dinamis', function () {
    $staticQris = sampleStaticQris('WARUNG KOPI DEMO', 'JAKARTA');

    // Sebelum diatur -> 422
    $this->actingAs($this->user)
        ->getJson(route('pos.qris-dynamic', ['amount' => 15000]))
        ->assertStatus(422)
        ->assertJson(['configured' => false]);

    // Simpan QRIS di Pengaturan Toko
    $this->actingAs($this->user)
        ->patch(route('settings.store.update'), [
            'name' => $this->tenant->name,
            'qris_static_payload' => $staticQris,
        ])
        ->assertRedirect(route('settings.store'));

    $this->tenant->refresh();
    expect($this->tenant->settings['qris_static_payload'])->toBe($staticQris);
    expect($this->tenant->settings['qris_merchant_name'])->toBe('WARUNG KOPI DEMO');
    expect($this->tenant->settings['qris_merchant_city'])->toBe('JAKARTA');

    // Preview endpoint
    $this->actingAs($this->user)
        ->postJson(route('settings.store.qris-preview'), [
            'payload' => $staticQris,
            'amount' => 10000,
        ])
        ->assertOk()
        ->assertJson([
            'valid' => true,
            'merchant_name' => 'WARUNG KOPI DEMO',
            'amount' => 10000,
        ]);

    // Endpoint POS QRIS Dinamis
    $res = $this->actingAs($this->user)
        ->getJson(route('pos.qris-dynamic', ['amount' => 37500]))
        ->assertOk()
        ->assertJson([
            'configured' => true,
            'merchant_name' => 'WARUNG KOPI DEMO',
            'merchant_city' => 'JAKARTA',
            'amount' => 37500,
        ]);

    expect($res->json('svg'))->toContain('<svg');
    expect($res->json('payload'))->toContain('540537500');
});

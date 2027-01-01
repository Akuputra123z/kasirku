<?php

return [
    'username' => env('DIGIFLAZZ_USERNAME'),
    'secret_key' => env('DIGIFLAZZ_SECRET_KEY'),
    'is_development' => env('DIGIFLAZZ_DEVELOPMENT', true),

    'production' => [
        'username' => env('DIGIFLAZZ_USERNAME_PRODUCTION', env('DIGIFLAZZ_USERNAME')),
        'secret_key' => env('DIGIFLAZZ_SECRET_KEY_PRODUCTION', env('DIGIFLAZZ_SECRET_KEY')),
    ],

    'base_url' => env('DIGIFLAZZ_BASE_URL', 'https://api.digiflazz.com'),
    'webhook_secret' => env('DIGIFLAZZ_WEBHOOK_SECRET'),
    'pln_inquiry_sku' => env('DIGIFLAZZ_PLN_INQUIRY_SKU'),
    'platform_margin_free' => (int) env('DIGIFLAZZ_PLATFORM_MARGIN_FREE', 400),
    'platform_margin_pro' => (int) env('DIGIFLAZZ_PLATFORM_MARGIN_PRO', 200),
    'buyer_service_fee' => (int) env('DIGIFLAZZ_BUYER_SERVICE_FEE', 1500),
    'buyer_qris_mdr_percent' => (float) env('DIGIFLAZZ_BUYER_QRIS_MDR_PERCENT', 0.7),

    'markup' => [
        'Pulsa' => ['type' => 'percentage', 'value' => 2],
        'Data' => ['type' => 'percentage', 'value' => 3],
        'PLN' => ['type' => 'fixed', 'value' => 1000],
        'BPJS' => ['type' => 'fixed', 'value' => 2500],
        'PDAM' => ['type' => 'fixed', 'value' => 2500],
        'Telkom' => ['type' => 'fixed', 'value' => 2500],
        'E-Money' => ['type' => 'percentage', 'value' => 2],
        'Game' => ['type' => 'percentage', 'value' => 2],
        'Voucher' => ['type' => 'percentage', 'value' => 2],
    ],

    'default_markup' => ['type' => 'percentage', 'value' => 2],
];

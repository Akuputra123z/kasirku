<?php

namespace App\Exports;

use Maatwebsite\Excel\Concerns\FromArray;
use Maatwebsite\Excel\Concerns\WithHeadings;

class ProductTemplateExport implements FromArray, WithHeadings
{
    /**
     * Menentukan judul kolom pada baris pertama Excel.
     */
    public function headings(): array
    {
        return [
            'name',
            'description',
            'price',
            'cost_price',
            'stock',
            'weight',
            'barcode',
            'category',
            'brand',
            'status',
            'visible_online',
            'online_price',
            'stock_online',
        ];
    }

    /**
     * Menyediakan data contoh di dalam template.
     */
    public function array(): array
    {
        return [
            [
                'Teh Botol',
                'Minuman teh botol 350ml',
                5000,
                4000,
                100,
                350,
                '8991234567890',
                'Minuman Ringan',
                '',
                'active',
                'yes', // visible_online
                5000,  // online_price
                50,    // stock_online
            ],
            [
                'Keripik Singkong',
                'Keripik singkong original 200gr',
                3500,
                2500,
                50,
                200,
                '',
                'Makanan Ringan',
                '',
                'active',
                'no',  // visible_online
                '',    // online_price
                '',    // stock_online
            ],
        ];
    }
}

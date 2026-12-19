<?php

namespace App\Services;

use InvalidArgumentException;
use Milon\Barcode\DNS2D;

class QrisDynamicService
{
    /**
     * Hitung checksum CRC-16/CCITT-FALSE sesuai spesifikasi EMVCo QRIS.
     */
    public function crc16(string $payload): string
    {
        $crc = 0xFFFF;
        $length = strlen($payload);

        for ($i = 0; $i < $length; $i++) {
            $crc ^= ord($payload[$i]) << 8;

            for ($bit = 0; $bit < 8; $bit++) {
                if (($crc & 0x8000) !== 0) {
                    $crc = (($crc << 1) ^ 0x1021) & 0xFFFF;
                } else {
                    $crc = ($crc << 1) & 0xFFFF;
                }
            }
        }

        return strtoupper(str_pad(dechex($crc), 4, '0', STR_PAD_LEFT));
    }

    /**
     * Parse top-level EMVCo TLV tags secara ketat.
     *
     * @return list<array{tag: string, value: string}>
     */
    public function parseTlv(string $rawPayload): array
    {
        $payload = trim($rawPayload);
        $length = strlen($payload);
        $offset = 0;
        $tags = [];

        while ($offset < $length) {
            if ($offset + 4 > $length) {
                throw new InvalidArgumentException('Format TLV QRIS tidak lengkap.');
            }

            $tag = substr($payload, $offset, 2);
            $lenStr = substr($payload, $offset + 2, 2);

            if (! ctype_digit($tag) || ! ctype_digit($lenStr)) {
                throw new InvalidArgumentException('Tag atau panjang TLV QRIS tidak valid.');
            }

            $valueLen = (int) $lenStr;
            $offset += 4;

            if ($offset + $valueLen > $length) {
                throw new InvalidArgumentException('Panjang nilai TLV QRIS melebihi isi payload.');
            }

            $value = substr($payload, $offset, $valueLen);
            $offset += $valueLen;

            $tags[] = [
                'tag' => $tag,
                'value' => $value,
            ];
        }

        return $tags;
    }

    /**
     * Validasi payload QRIS statis (EMVCo + CRC16) dan ekstrak metadata merchant.
     *
     * @return array{
     *   payload: string,
     *   merchant_name: string,
     *   merchant_city: string,
     *   initiation_method: string,
     * }
     */
    public function parseAndValidate(string $rawPayload): array
    {
        $payload = preg_replace('/[\r\n]+/', '', trim($rawPayload)) ?? '';

        if (strlen($payload) < 24 || ! str_starts_with($payload, '000201')) {
            throw new InvalidArgumentException('Kode QRIS tidak valid. Pastikan berasal dari QRIS resmi (diawali 000201).');
        }

        $tags = $this->parseTlv($payload);
        $lastTag = end($tags);

        if (! $lastTag || $lastTag['tag'] !== '63' || strlen($lastTag['value']) !== 4) {
            throw new InvalidArgumentException('Kode QRIS tidak memiliki checksum CRC (tag 63) yang valid.');
        }

        $bodyWithoutCrc = substr($payload, 0, -4);
        $expectedCrc = $this->crc16($bodyWithoutCrc);

        if (strtoupper($lastTag['value']) !== $expectedCrc) {
            throw new InvalidArgumentException('Checksum CRC16 QRIS tidak cocok. Pastikan seluruh kode QRIS tersalin dengan benar.');
        }

        $byTag = [];
        $hasMerchantAccount = false;

        foreach ($tags as $entry) {
            $tagNum = (int) $entry['tag'];
            if (($tagNum >= 26 && $tagNum <= 45) || $tagNum === 51) {
                $hasMerchantAccount = true;
            }
            $byTag[$entry['tag']] = $entry['value'];
        }

        if (! $hasMerchantAccount) {
            throw new InvalidArgumentException('Kode QR tidak berisi informasi Merchant Account QRIS.');
        }

        return [
            'payload' => $payload,
            'merchant_name' => $byTag['59'] ?? 'Merchant QRIS',
            'merchant_city' => $byTag['60'] ?? '',
            'initiation_method' => $byTag['01'] ?? '11',
        ];
    }

    /**
     * Konversi QRIS statis menjadi QRIS dinamis dengan nominal IDR tertentu.
     */
    public function generateDynamicPayload(string $staticPayload, int $amount): string
    {
        if ($amount < 1) {
            throw new InvalidArgumentException('Nominal transaksi harus minimal Rp 1.');
        }

        $validated = $this->parseAndValidate($staticPayload);
        $tags = $this->parseTlv($validated['payload']);

        $amountStr = (string) $amount;
        $amountTag = [
            'tag' => '54',
            'value' => $amountStr,
        ];

        $rebuilt = [];
        $hasInitiationMethod = false;
        $amountInserted = false;

        foreach ($tags as $entry) {
            $tag = $entry['tag'];

            // Buang tag amount lama & CRC lama (akan dihitung ulang di akhir).
            if ($tag === '54' || $tag === '63') {
                continue;
            }

            // Ubah Point of Initiation Method menjadi 12 (Dynamic).
            if ($tag === '01') {
                $rebuilt[] = ['tag' => '01', 'value' => '12'];
                $hasInitiationMethod = true;

                continue;
            }

            // Sisipkan Tag 54 tepat sebelum Tag 58 (Country Code) jika belum tersisip setelah Tag 53.
            if (! $amountInserted && (int) $tag >= 55) {
                $rebuilt[] = $amountTag;
                $amountInserted = true;
            }

            $rebuilt[] = $entry;

            if (! $amountInserted && $tag === '53') {
                $rebuilt[] = $amountTag;
                $amountInserted = true;
            }
        }

        if (! $hasInitiationMethod) {
            array_splice($rebuilt, 1, 0, [['tag' => '01', 'value' => '12']]);
        }

        if (! $amountInserted) {
            $rebuilt[] = $amountTag;
        }

        $serialized = '';
        foreach ($rebuilt as $entry) {
            $len = str_pad((string) strlen($entry['value']), 2, '0', STR_PAD_LEFT);
            $serialized .= $entry['tag'].$len.$entry['value'];
        }

        $withCrcPrefix = $serialized.'6304';

        return $withCrcPrefix.$this->crc16($withCrcPrefix);
    }

    /**
     * Render payload QRIS menjadi SVG (tanpa layanan pihak ketiga).
     */
    public function renderSvg(string $payload, int $scale = 6): string
    {
        $dns2d = new DNS2D;

        return $dns2d->getBarcodeSVG($payload, 'QRCODE,M', $scale, $scale, '#000000');
    }
}

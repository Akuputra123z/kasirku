export interface ParsedQrisInfo {
    payload: string;
    merchantName: string;
    merchantCity: string;
    isDynamic: boolean;
}

export function computeQrisCrc16(payload: string): string {
    let crc = 0xffff;

    for (let i = 0; i < payload.length; i++) {
        crc ^= payload.charCodeAt(i) << 8;

        for (let bit = 0; bit < 8; bit++) {
            if ((crc & 0x8000) !== 0) {
                crc = ((crc << 1) ^ 0x1021) & 0xffff;
            } else {
                crc = (crc << 1) & 0xffff;
            }
        }
    }

    return crc.toString(16).toUpperCase().padStart(4, '0');
}

export function parseQrisPayload(raw: string): ParsedQrisInfo {
    const payload = raw.trim().replace(/[\r\n]+/g, '');

    if (payload.length < 24 || !payload.startsWith('000201')) {
        throw new Error('Kode QRIS tidak valid (harus diawali 000201).');
    }

    let offset = 0;
    const tags: Array<{ tag: string; value: string }> = [];

    while (offset < payload.length) {
        if (offset + 4 > payload.length) {
            throw new Error('Format TLV QRIS tidak lengkap.');
        }

        const tag = payload.slice(offset, offset + 2);
        const lenStr = payload.slice(offset + 2, offset + 4);

        if (!/^\d{2}$/.test(tag) || !/^\d{2}$/.test(lenStr)) {
            throw new Error('Format tag QRIS tidak valid.');
        }

        const valueLen = parseInt(lenStr, 10);
        offset += 4;

        if (offset + valueLen > payload.length) {
            throw new Error('Panjang data QRIS tidak sesuai.');
        }

        tags.push({ tag, value: payload.slice(offset, offset + valueLen) });
        offset += valueLen;
    }

    const lastTag = tags[tags.length - 1];
    if (!lastTag || lastTag.tag !== '63' || lastTag.value.length !== 4) {
        throw new Error('Checksum CRC16 (tag 63) tidak ditemukan.');
    }

    const expectedCrc = computeQrisCrc16(payload.slice(0, -4));
    if (lastTag.value.toUpperCase() !== expectedCrc) {
        throw new Error('Checksum CRC16 QRIS tidak valid.');
    }

    const map = new Map<string, string>();
    let hasMerchantAccount = false;

    for (const item of tags) {
        const num = parseInt(item.tag, 10);
        if ((num >= 26 && num <= 45) || num === 51) {
            hasMerchantAccount = true;
        }
        map.set(item.tag, item.value);
    }

    if (!hasMerchantAccount) {
        throw new Error('QR code ini bukan QRIS Merchant.');
    }

    return {
        payload,
        merchantName: map.get('59') ?? 'Merchant QRIS',
        merchantCity: map.get('60') ?? '',
        isDynamic: map.get('01') === '12',
    };
}

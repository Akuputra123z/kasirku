# Kasirku POS — Aplikasi Mobile (Flutter)

Aplikasi kasir mobile (Android & iOS) yang terhubung ke backend Laravel **kasirku** melalui REST API `/api/v1` (Laravel Sanctum).

## Fitur MVP
- **Login Kasir / Owner** (dengan pilihan atur URL server langsung di layar login)
- **Kasir (POS)** — katalog produk, filter kategori, pencarian, pilih varian, keranjang & hitung kembalian
- **Scan Barcode Kamera** — tambah produk otomatis via kamera HP (`mobile_scanner`)
- **QRIS Statis Dinamis** — nominal transaksi otomatis terisi di QRIS milik toko + mode Perbesar QR + scan/atur QRIS statis langsung dari HP
- **Shift Kasir** — buka shift, pantau estimasi kas laci, tutup shift & riwayat shift
- **Riwayat Transaksi & Dashboard Harian** — omzet hari ini, detail struk, alert stok menipis
- **Cetak Struk Bluetooth Thermal (58mm / 80mm)** — pairing printer ESC/POS + cetak & cetak ulang struk

## Cara Menjalankan di Lokal

1. **Install Flutter SDK** (jika belum terpasang):
   - macOS (Homebrew): `brew install --cask flutter`
   - Cek dengan: `flutter doctor`

2. **Generate folder platform Android/iOS & pasang package**:
   ```bash
   cd mobile
   flutter create . --platforms=android,ios --org com.kasirku.pos --project-name kasirku_pos
   flutter pub get
   ```

3. **Tambahkan izin Kamera & Bluetooth di `android/app/src/main/AndroidManifest.xml`** (di dalam tag `<manifest>`):
   ```xml
   <uses-permission android:name="android.permission.INTERNET" />
   <uses-permission android:name="android.permission.CAMERA" />
   <uses-permission android:name="android.permission.BLUETOOTH" />
   <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" />
   <uses-permission android:name="android.permission.BLUETOOTH_SCAN" />
   <uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
   ```
   Dan di `ios/Runner/Info.plist` (jika build iOS):
   - `NSCameraUsageDescription`
   - `NSBluetoothAlwaysUsageDescription`

4. **Jalankan backend Laravel agar bisa diakses HP / Emulator**:
   ```bash
   # Di root folder kasirku
   php artisan serve --host=0.0.0.0 --port=8000
   ```
   - Jika pakai **Android Emulator**, URL Server di layar login: `http://10.0.2.2:8000`
   - Jika pakai **HP Android fisik (Wi-Fi yang sama)**, pakai IP lokal Mac Anda, misal: `http://192.168.1.10:8000`

5. **Jalankan atau Build APK**:
   ```bash
   flutter run
   # atau build APK rilis:
   flutter build apk --release
   ```

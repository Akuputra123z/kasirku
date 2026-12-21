<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Kebijakan Privasi — Mejakas</title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <style>
        :root {
            --navy: #1B1F3B;
            --ink: #1E1B4B;
            --amber: #F5B83D;
            --paper: #FBFAF7;
            --border: #EAEAEA;
            --muted: #64748B;
            --text: #334155;
        }
        * { box-sizing: border-box; }
        body {
            margin: 0;
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
            background: var(--paper);
            color: var(--text);
            line-height: 1.7;
        }
        header {
            background: #fff;
            border-bottom: 1px solid var(--border);
            padding: 16px 20px;
        }
        .header-inner {
            max-width: 780px;
            margin: 0 auto;
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 12px;
        }
        .brand {
            display: inline-flex;
            align-items: center;
            gap: 10px;
            text-decoration: none;
            color: var(--ink);
            font-weight: 800;
            font-size: 18px;
        }
        .brand-mark {
            width: 34px;
            height: 34px;
            border-radius: 10px;
            background: var(--navy);
            color: #fff;
            display: grid;
            place-items: center;
            font-weight: 800;
            position: relative;
        }
        .brand-mark::after {
            content: '';
            position: absolute;
            bottom: 5px;
            width: 14px;
            height: 2.5px;
            border-radius: 99px;
            background: var(--amber);
        }
        nav a {
            color: var(--navy);
            text-decoration: none;
            font-size: 13.5px;
            font-weight: 600;
            margin-left: 16px;
        }
        main {
            max-width: 780px;
            margin: 32px auto 64px;
            padding: 0 20px;
        }
        .card {
            background: #fff;
            border: 1px solid var(--border);
            border-radius: 20px;
            padding: 32px;
        }
        h1 {
            margin: 0 0 6px;
            font-size: 28px;
            font-weight: 800;
            color: var(--ink);
            letter-spacing: -0.02em;
        }
        .updated {
            font-size: 13px;
            color: var(--muted);
            margin-bottom: 24px;
        }
        h2 {
            margin: 28px 0 10px;
            font-size: 17px;
            font-weight: 800;
            color: var(--ink);
        }
        p, li {
            font-size: 14.5px;
            color: var(--text);
        }
        ul { padding-left: 20px; }
        li { margin-bottom: 6px; }
        .badge {
            display: inline-block;
            background: #FFF8E7;
            color: #B45309;
            border: 1px solid #F5D88E;
            padding: 3px 10px;
            border-radius: 999px;
            font-size: 12px;
            font-weight: 700;
            margin-bottom: 12px;
        }
        .cta-box {
            margin-top: 28px;
            padding: 18px 20px;
            background: var(--paper);
            border: 1px solid var(--border);
            border-radius: 14px;
            display: flex;
            flex-wrap: wrap;
            align-items: center;
            justify-content: space-between;
            gap: 12px;
        }
        .btn {
            display: inline-block;
            background: var(--navy);
            color: #fff;
            text-decoration: none;
            font-size: 13.5px;
            font-weight: 700;
            padding: 10px 18px;
            border-radius: 10px;
        }
        @media (max-width: 600px) {
            .card { padding: 22px 18px; }
            h1 { font-size: 23px; }
        }
    </style>
</head>
<body>
    <header>
        <div class="header-inner">
            <a href="{{ url('/') }}" class="brand">
                <span class="brand-mark">M</span>
                <span>Mejakas</span>
            </a>
            <nav>
                <a href="{{ url('/delete-account') }}">Hapus Akun</a>
                <a href="{{ url('/login') }}">Masuk</a>
            </nav>
        </div>
    </header>

    <main>
        <div class="card">
            <span class="badge">Aplikasi Web &amp; Mobile (com.mejakas.pos)</span>
            <h1>Kebijakan Privasi</h1>
            <p class="updated">Terakhir diperbarui: {{ now()->format('d F Y') }}</p>

            <p>
                <strong>Mejakas</strong> menghormati dan melindungi privasi setiap pengguna aplikasi web (<code>https://mejakas.com</code>) dan aplikasi mobile Android/iOS (<code>com.mejakas.pos</code>). Kebijakan Privasi ini menjelaskan data apa yang kami kumpulkan, bagaimana kami menggunakannya, dan hak Anda atas data tersebut.
            </p>

            <h2>1. Data yang Kami Kumpulkan</h2>
            <ul>
                <li><strong>Informasi Akun:</strong> nama lengkap, alamat email, kata sandi terenkripsi, peran pengguna (Pemilik/Admin/Kasir), serta informasi profil dasar apabila Anda masuk menggunakan <em>Google Sign-In</em>.</li>
                <li><strong>Informasi Toko &amp; Operasional POS:</strong> nama toko, alamat, nomor telepon, logo toko, katalog produk beserta foto produk, data pelanggan toko, promo/voucher, catatan shift kasir, dan riwayat transaksi penjualan.</li>
                <li><strong>Informasi Pembayaran QRIS:</strong> kode QRIS statis milik toko yang Anda masukkan secara sukarela untuk menghasilkan QRIS nominal dinamis di kasir. Mejakas tidak menyimpan nomor kartu kredit atau PIN perbankan Anda.</li>
                <li><strong>Data Teknis &amp; Diagnostik:</strong> token autentikasi perangkat dan log kesalahan server untuk menjaga kestabilan dan keamanan sistem.</li>
            </ul>

            <h2>2. Penggunaan Izin Perangkat (Mobile)</h2>
            <ul>
                <li><strong>Kamera (<code>CAMERA</code>):</strong> digunakan semata-mata atas tindakan pengguna untuk memindai barcode produk, memindai QRIS statis toko, dan mengambil foto produk. Aplikasi tidak pernah merekam kamera di latar belakang.</li>
                <li><strong>Galeri / Foto:</strong> digunakan hanya ketika pengguna memilih gambar untuk foto produk atau logo toko.</li>
                <li><strong>Bluetooth (<code>BLUETOOTH_SCAN</code> / <code>BLUETOOTH_CONNECT</code>):</strong> digunakan untuk menemukan dan menghubungkan perangkat dengan printer struk thermal Bluetooth (ESC/POS).</li>
                <li><strong>Internet:</strong> digunakan untuk menyinkronkan data kasir secara aman dengan server Mejakas melalui protokol terenkripsi HTTPS/TLS.</li>
            </ul>

            <h2>3. Tujuan Penggunaan Data</h2>
            <ul>
                <li>Menyediakan layanan kasir (POS), sinkronisasi data real-time antara aplikasi mobile dan web, serta pembuatan laporan penjualan.</li>
                <li>Mengirim kode verifikasi OTP (pendaftaran dan reset kata sandi) serta pemberitahuan akun ke email terdaftar.</li>
                <li>Mencegah penyalahgunaan, akses tidak sah, dan menjaga isolasi data antar-toko (<em>multi-tenant</em>).</li>
            </ul>

            <h2>4. Penyimpanan &amp; Keamanan Data</h2>
            <p>
                Seluruh komunikasi antara aplikasi mobile dan server Mejakas dilindungi enkripsi <strong>HTTPS/TLS</strong>. Kata sandi disimpan dalam bentuk <em>hash</em> satu arah (bcrypt), token sesi disimpan pada penyimpanan aman perangkat (<em>Keystore/Keychain</em>), dan data setiap toko terisolasi ketat sesuai hak akses pengguna. Kami <strong>tidak pernah menjual</strong> data pribadi atau data penjualan Anda kepada pihak ketiga.
            </p>

            <h2>5. Hak Pengguna &amp; Penghapusan Akun</h2>
            <p>
                Anda berhak mengakses, memperbarui, atau meminta penghapusan akun dan data pribadi Anda kapan saja. Anda dapat mengubah profil langsung di menu <strong>Pengaturan → Profil</strong> pada aplikasi, atau mengajukan penghapusan akun permanen melalui halaman Penghapusan Akun kami.
            </p>

            <h2>6. Hubungi Kami</h2>
            <p>
                Jika Anda memiliki pertanyaan terkait Kebijakan Privasi ini, silakan hubungi tim dukungan kami melalui email: <strong>support@mejakas.com</strong>.
            </p>

            <div class="cta-box">
                <div>
                    <strong style="color: var(--ink); font-size: 14px;">Ingin menghapus akun &amp; data Anda?</strong><br>
                    <span style="font-size: 12.5px; color: var(--muted);">Ajukan permintaan penghapusan akun secara langsung.</span>
                </div>
                <a href="{{ url('/delete-account') }}" class="btn">Halaman Hapus Akun</a>
            </div>
        </div>
    </main>
</body>
</html>

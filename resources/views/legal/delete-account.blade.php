<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Penghapusan Akun &amp; Data — Mejakas</title>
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
            --danger: #DC2626;
            --green: #059669;
        }
        * { box-sizing: border-box; }
        body {
            margin: 0;
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, sans-serif;
            background: var(--paper);
            color: var(--text);
            line-height: 1.65;
        }
        header {
            background: #fff;
            border-bottom: 1px solid var(--border);
            padding: 16px 20px;
        }
        .header-inner {
            max-width: 720px;
            margin: 0 auto;
            display: flex;
            align-items: center;
            justify-content: space-between;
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
        }
        main {
            max-width: 720px;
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
            margin: 0 0 8px;
            font-size: 26px;
            font-weight: 800;
            color: var(--ink);
            letter-spacing: -0.02em;
        }
        h2 {
            margin: 24px 0 8px;
            font-size: 16px;
            font-weight: 800;
            color: var(--ink);
        }
        p, li { font-size: 14.5px; }
        ul { padding-left: 20px; }
        li { margin-bottom: 6px; }
        .alert-success {
            background: #E8F8EE;
            border: 1px solid #A7F3D0;
            color: var(--green);
            padding: 14px 16px;
            border-radius: 12px;
            font-size: 14px;
            font-weight: 600;
            margin-bottom: 20px;
        }
        .alert-error {
            background: #FEF2F2;
            border: 1px solid #FECACA;
            color: var(--danger);
            padding: 12px 16px;
            border-radius: 12px;
            font-size: 13.5px;
            margin-bottom: 18px;
        }
        form { margin-top: 20px; }
        .field { margin-bottom: 14px; }
        label {
            display: block;
            font-size: 13px;
            font-weight: 700;
            color: var(--ink);
            margin-bottom: 6px;
        }
        input, textarea {
            width: 100%;
            font-family: inherit;
            font-size: 14px;
            padding: 12px 14px;
            border-radius: 12px;
            border: 1px solid var(--border);
            background: var(--paper);
            color: var(--ink);
        }
        input:focus, textarea:focus {
            outline: none;
            border-color: var(--navy);
            background: #fff;
        }
        button {
            width: 100%;
            height: 48px;
            border: none;
            border-radius: 12px;
            background: var(--danger);
            color: #fff;
            font-family: inherit;
            font-size: 14.5px;
            font-weight: 700;
            cursor: pointer;
            margin-top: 6px;
        }
        button:hover { opacity: 0.94; }
        .note {
            margin-top: 16px;
            font-size: 12.5px;
            color: var(--muted);
        }
        @media (max-width: 600px) {
            .card { padding: 22px 18px; }
            h1 { font-size: 22px; }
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
                <a href="{{ url('/privacy-policy') }}">Kebijakan Privasi</a>
            </nav>
        </div>
    </header>

    <main>
        <div class="card">
            <h1>Permintaan Penghapusan Akun &amp; Data</h1>
            <p style="color: var(--muted); margin-top: 0;">
                Halaman resmi untuk mengajukan penghapusan akun pada aplikasi web dan mobile <strong>Mejakas</strong> (<code>com.mejakas.pos</code>).
            </p>

            @if (session('status'))
                <div class="alert-success">{{ session('status') }}</div>
            @endif

            @if ($errors->any())
                <div class="alert-error">
                    {{ $errors->first() }}
                </div>
            @endif

            <h2>Data yang Akan Dihapus</h2>
            <ul>
                <li>Data profil pengguna (nama, email, kata sandi, dan token akses perangkat).</li>
                <li>Keanggotaan toko dan hak akses login pada aplikasi Mejakas.</li>
                <li>Apabila Anda adalah Pemilik Toko (Owner) tunggal dan meminta penghapusan toko, seluruh data produk, foto, pelanggan, dan pengaturan toko akan dihapus secara permanen.</li>
            </ul>

            <h2>Estimasi Proses &amp; Retensi</h2>
            <p>
                Tim Mejakas akan memverifikasi kepemilikan email dan memproses penghapusan akun maksimal dalam <strong>7 hari kerja</strong>. Catatan transaksi tertentu dapat disimpan secara terbatas jika diwajibkan oleh peraturan perpajakan/hukum yang berlaku, tanpa dapat diakses kembali oleh akun yang dihapus.
            </p>

            <h2>Formulir Permintaan Penghapusan Akun</h2>
            <form method="POST" action="{{ url('/delete-account') }}">
                @csrf
                <div class="field">
                    <label for="email">Email Akun Mejakas Terdaftar</label>
                    <input type="email" id="email" name="email" value="{{ old('email') }}" placeholder="nama@email.com" required>
                </div>
                <div class="field">
                    <label for="store_name">Nama Toko (Opsional)</label>
                    <input type="text" id="store_name" name="store_name" value="{{ old('store_name') }}" placeholder="Contoh: Mejakas Coffee">
                </div>
                <div class="field">
                    <label for="reason">Alasan / Catatan Tambahan (Opsional)</label>
                    <textarea id="reason" name="reason" rows="3" placeholder="Tuliskan catatan jika ingin menghapus seluruh data toko juga...">{{ old('reason') }}</textarea>
                </div>
                <button type="submit">Ajukan Penghapusan Akun</button>
            </form>

            <p class="note">
                Anda juga dapat mengajukan penghapusan akun melalui email ke <strong>support@mejakas.com</strong> dari alamat email terdaftar Anda dengan subjek <em>"Permintaan Hapus Akun Mejakas"</em>.
            </p>
        </div>
    </main>
</body>
</html>

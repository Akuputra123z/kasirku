import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../services/receipt_printer_service.dart';
import '../theme/app_theme.dart';
import 'settings_subpages.dart';
import 'settings_support_about_pages.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _printer = ReceiptPrinterService();
  String? _savedPrinterName;
  bool _notifTx = true;
  bool _notifLowStock = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final printerName = await _printer.getSavedPrinterName();
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedPrinterName = printerName;
      _notifTx = prefs.getBool(kNotifTxKey) ?? true;
      _notifLowStock = prefs.getBool(kNotifLowStockKey) ?? true;
    });
  }

  Future<void> _openPage(Widget page) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (mounted) {
      await _loadPrefs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final pos = context.watch<PosProvider>();
    final user = auth.user;
    final store = pos.store ?? auth.store;

    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        title: const Text(
          'Pengaturan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Menu 1: Akun & Keamanan ────────────────────────────────
                  const _SettingsSectionLabel('AKUN & KEAMANAN'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.person_outline_rounded,
                        title: 'Profil',
                        subtitle: user != null
                            ? '${user.name} · ${user.email}'
                            : 'Ubah nama & email akun',
                        onTap: () => _openPage(const ProfileSettingsPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.lock_outline_rounded,
                        title: 'Ubah Kata Sandi',
                        subtitle: 'Perbarui kata sandi keamanan akun',
                        onTap: () => _openPage(const PasswordSettingsPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.delete_forever_outlined,
                        title: 'Hapus Akun',
                        subtitle: 'Hapus akun & data Anda secara permanen',
                        isDanger: true,
                        onTap: () => _openPage(const DeleteAccountPage()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── Menu 2: Toko & Struk ───────────────────────────────────
                  const _SettingsSectionLabel('TOKO & STRUK'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.storefront_outlined,
                        title: 'Profil Toko',
                        subtitle: store != null
                            ? '${store.name}${store.logoUrl != null ? ' · Logo Aktif' : ''}${store.qrisConfigured ? ' · QRIS' : ''}'
                            : 'Logo, nama toko, alamat, telepon & QRIS',
                        onTap: () =>
                            _openPage(const StoreProfileSettingsPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.receipt_long_outlined,
                        title: 'Struk',
                        subtitle:
                            '${store?.paperSize ?? 58}mm · ${_savedPrinterName ?? 'Printer belum dipilih'}',
                        onTap: () => _openPage(const ReceiptSettingsPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.pin_outlined,
                        title: 'PIN Keamanan Owner',
                        subtitle: 'Otorisasi pembatalan & retur transaksi kasir',
                        onTap: () => _openPage(const OwnerPinSettingsPage()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── Menu 3: Preferensi ─────────────────────────────────────
                  const _SettingsSectionLabel('PREFERENSI'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.notifications_none_rounded,
                        title: 'Notifikasi',
                        subtitle: _notifTx || _notifLowStock
                            ? 'Aktif · Transaksi & peringatan stok'
                            : 'Semua notifikasi dimatikan',
                        onTap: () =>
                            _openPage(const NotificationSettingsPage()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── Menu 4: Dukungan ───────────────────────────────────────
                  const _SettingsSectionLabel('DUKUNGAN'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.support_agent_rounded,
                        title: 'Chat dengan Tim MejaKas',
                        subtitle: 'Konsultasi langsung kendala kasir & toko',
                        onTap: () => _openPage(const SupportChatPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.history_rounded,
                        title: 'Riwayat Bantuan',
                        subtitle: 'Lihat status tiket & masukan yang terkirim',
                        onTap: () => _openPage(const SupportHistoryPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.rate_review_outlined,
                        title: 'Kirim Masukan',
                        subtitle: 'Bagikan saran fitur atau laporan kendala',
                        onTap: () => _openPage(const SendFeedbackPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.help_outline_rounded,
                        title: 'Pusat Bantuan',
                        subtitle: 'Panduan cepat kasir, printer, QRIS & HPP',
                        onTap: () => _openPage(const HelpCenterPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.chat_outlined,
                        title: 'WhatsApp',
                        subtitle: 'Hubungi tim dukungan MejaKas via WhatsApp',
                        accentColor: AppColors.green,
                        onTap: () => launchMejakasWhatsApp(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ── Menu 5: Tentang ────────────────────────────────────────
                  const _SettingsSectionLabel('TENTANG'),
                  const SizedBox(height: 8),
                  _SettingsGroup(
                    children: [
                      _SettingsItem(
                        icon: Icons.star_outline_rounded,
                        title: 'Beri Rating Aplikasi',
                        subtitle: 'Bantu kami berkembang dengan ulasan Anda',
                        accentColor: AppColors.orange,
                        onTap: () => showAppRatingSheet(context),
                      ),
                      _SettingsItem(
                        icon: Icons.info_outline_rounded,
                        title: 'Informasi Versi Terbaru',
                        subtitle:
                            'v$kMejakasAppVersion (Build $kMejakasAppBuild) · Versi terbaru',
                        onTap: () => _openPage(const AppVersionPage()),
                      ),
                      _SettingsItem(
                        icon: Icons.description_outlined,
                        title: 'Ketentuan Layanan',
                        subtitle: 'Aturan penggunaan layanan Web & Mobile',
                        onTap: () => _openPage(const TermsOfServicePage()),
                      ),
                      _SettingsItem(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Kebijakan Privasi',
                        subtitle: 'Perlindungan data & izin perangkat MejaKas',
                        onTap: () => _openPage(const PrivacyPolicyPage()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSectionLabel extends StatelessWidget {
  final String text;
  const _SettingsSectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          color: AppColors.slate500,
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 58,
                endIndent: 16,
                color: AppColors.border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDanger;
  final Color? accentColor;
  final VoidCallback onTap;

  const _SettingsItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isDanger = false,
    this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isDanger ? AppColors.danger : (accentColor ?? AppColors.navy);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDanger ? const Color(0xFFFEF2F2) : AppColors.paper,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDanger
                      ? AppColors.danger.withValues(alpha: 0.2)
                      : AppColors.border,
                ),
              ),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: isDanger ? AppColors.danger : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.slate400,
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_provider.dart';
import '../providers/pos_provider.dart';
import '../theme/app_theme.dart';

/// Konstanta terpusat Dukungan & Tentang MejaKas (mudah diubah di satu tempat).
const String kMejakasAppVersion = '1.1.5';
const String kMejakasAppBuild = '9';
const String kMejakasSupportEmail = 'support@mejakas.com';
const String kMejakasSupportWhatsApp = '6281234567890';
const String kMejakasWebBaseUrl = 'https://mejakas.com';
const String kMejakasPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=com.mejakas.pos';
const String kMejakasAppStoreUrl = 'https://apps.apple.com/search?term=MejaKas';

const String _kSupportHistoryKey = 'mejakas_support_history_v1';

// ─────────────────────────────────────────────────────────────────────────────
// Helpers & Local Persistence Model (Load-Optimized, Zero Extra Network Calls)
// ─────────────────────────────────────────────────────────────────────────────

void _showSupportToast(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: isError ? AppColors.danger : AppColors.navy,
      ),
    );
}

/// Membuka WhatsApp Tim MejaKas dengan pesan konteks toko otomatis.
Future<void> launchMejakasWhatsApp(
  BuildContext context, {
  String? customMessage,
}) async {
  final auth = context.read<AuthProvider>();
  final pos = context.read<PosProvider>();
  final userName = auth.user?.name ?? 'Pengguna';
  final userEmail = auth.user?.email ?? '-';
  final storeName = (pos.store ?? auth.store)?.name ?? 'Toko MejaKas';

  final text = customMessage ??
      'Halo Tim MejaKas, saya $userName dari toko "$storeName" ($userEmail). '
          'Saya membutuhkan bantuan terkait aplikasi MejaKas v$kMejakasAppVersion.';

  final uri = Uri.parse(
    'https://wa.me/$kMejakasSupportWhatsApp?text=${Uri.encodeComponent(text)}',
  );

  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      await Clipboard.setData(
        const ClipboardData(text: '+$kMejakasSupportWhatsApp'),
      );
      if (context.mounted) {
        _showSupportToast(
          context,
          'WhatsApp tidak tersedia. Nomor +$kMejakasSupportWhatsApp disalin.',
          isError: true,
        );
      }
    }
  } catch (_) {
    if (context.mounted) {
      await Clipboard.setData(
        const ClipboardData(text: '+$kMejakasSupportWhatsApp'),
      );
      if (context.mounted) {
        _showSupportToast(
          context,
          'Gagal membuka WhatsApp. Nomor dukungan disalin ke clipboard.',
          isError: true,
        );
      }
    }
  }
}

/// Membuka email dukungan dengan subjek & isi siap kirim.
Future<void> _launchSupportEmail(
  BuildContext context, {
  required String subject,
  required String body,
}) async {
  final uri = Uri(
    scheme: 'mailto',
    path: kMejakasSupportEmail,
    query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}',
  );
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      await Clipboard.setData(const ClipboardData(text: kMejakasSupportEmail));
      if (context.mounted) {
        _showSupportToast(
          context,
          'Aplikasi email tidak ditemukan. $kMejakasSupportEmail disalin.',
        );
      }
    }
  } catch (_) {
    if (context.mounted) {
      _showSupportToast(
        context,
        'Gagal membuka email. Hubungi $kMejakasSupportEmail',
        isError: true,
      );
    }
  }
}

/// Menampilkan bottom sheet interaktif "Beri Rating Aplikasi".
void showAppRatingSheet(BuildContext context) {
  var selectedStars = 0;

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final isHighRating = selectedStars >= 4;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.orangeSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    size: 32,
                    color: AppColors.orange,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Beri Rating MejaKas',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Bagaimana pengalaman Anda mengelola kasir & toko dengan MejaKas?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.slate600,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final star = index + 1;
                    final active = star <= selectedStars;
                    return IconButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setSheetState(() => selectedStars = star);
                      },
                      iconSize: 38,
                      icon: Icon(
                        active
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: active ? AppColors.amber : AppColors.slate300,
                      ),
                    );
                  }),
                ),
                if (selectedStars > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    isHighRating
                        ? 'Terima kasih! Ulasan Anda sangat berarti bagi kami.'
                        : 'Maaf jika belum maksimal. Bantu kami perbaiki lewat Kirim Masukan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isHighRating ? AppColors.green : AppColors.orange,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: selectedStars == 0
                        ? null
                        : () async {
                            Navigator.pop(ctx);
                            if (isHighRating) {
                              final storeUrl = (!kIsWeb && Platform.isIOS)
                                  ? kMejakasAppStoreUrl
                                  : kMejakasPlayStoreUrl;
                              final uri = Uri.parse(storeUrl);
                              try {
                                await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              } catch (_) {}
                              if (context.mounted) {
                                _showSupportToast(
                                  context,
                                  'Terima kasih atas rating $selectedStars bintang untuk MejaKas!',
                                );
                              }
                            } else {
                              Navigator.of(context).push<void>(
                                MaterialPageRoute<void>(
                                  builder: (_) => SendFeedbackPage(
                                    initialRating: selectedStars,
                                  ),
                                ),
                              );
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      selectedStars == 0
                          ? 'Pilih Bintang'
                          : (isHighRating
                              ? 'Beri Ulasan di Toko Aplikasi'
                              : 'Kirim Masukan ke Tim'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _SupportRecord {
  final String id;
  final String kind; // 'chat' | 'feedback'
  final String category;
  final String message;
  final String status;
  final int? rating;
  final DateTime createdAt;

  const _SupportRecord({
    required this.id,
    required this.kind,
    required this.category,
    required this.message,
    required this.status,
    this.rating,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'category': category,
        'message': message,
        'status': status,
        if (rating != null) 'rating': rating,
        'created_at': createdAt.toIso8601String(),
      };

  factory _SupportRecord.fromJson(Map<String, dynamic> j) => _SupportRecord(
        id: (j['id'] ?? '') as String,
        kind: (j['kind'] ?? 'chat') as String,
        category: (j['category'] ?? 'Umum') as String,
        message: (j['message'] ?? '') as String,
        status: (j['status'] ?? 'Terkirim') as String,
        rating: (j['rating'] as num?)?.toInt(),
        createdAt: DateTime.tryParse((j['created_at'] ?? '') as String) ??
            DateTime.now(),
      );
}

class _SupportHistoryStore {
  static Future<List<_SupportRecord>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSupportHistoryKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(_SupportRecord.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> add(_SupportRecord record) async {
    final current = await loadAll();
    final updated = [record, ...current].take(50).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kSupportHistoryKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  static String generateTicketId(String prefix) {
    final now = DateTime.now();
    final tail = (now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    return '$prefix-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-$tail';
  }
}

String _formatShortDateTime(DateTime dt) {
  final d = dt.day.toString().padLeft(2, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final h = dt.hour.toString().padLeft(2, '0');
  final min = dt.minute.toString().padLeft(2, '0');
  return '$d/$m/${dt.year} • $h:$min';
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared Scaffold Shell
// ─────────────────────────────────────────────────────────────────────────────

class _SupportPageScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget>? actions;

  const _SupportPageScaffold({
    required this.title,
    required this.body,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.ink,
        actions: actions,
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: SafeArea(child: body),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 1. CHAT DENGAN TIM MEJAKAS
// ═════════════════════════════════════════════════════════════════════════════

class SupportChatPage extends StatefulWidget {
  const SupportChatPage({super.key});

  @override
  State<SupportChatPage> createState() => _SupportChatPageState();
}

class _SupportChatPageState extends State<SupportChatPage> {
  static const _topics = [
    'Kendala Kasir',
    'Printer & Struk',
    'Produk & Varian',
    'PPOB & Saldo',
    'Akun & Langganan',
  ];

  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  String _selectedTopic = _topics.first;
  bool _sending = false;
  final List<({bool isUser, String text, String time})> _messages = [
    (
      isUser: false,
      text:
          'Halo! Saya Asisten Tim MejaKas. Pilih topik di bawah atau langsung tulis kendala Anda, pesan akan tercatat di Riwayat Bantuan.',
      time: 'Sekarang',
    ),
  ];

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final ticketId = _SupportHistoryStore.generateTicketId('MK');

    await _SupportHistoryStore.add(
      _SupportRecord(
        id: ticketId,
        kind: 'chat',
        category: _selectedTopic,
        message: text,
        status: 'Menunggu Balasan',
        createdAt: now,
      ),
    );

    if (!mounted) return;
    _msgCtrl.clear();
    setState(() {
      _messages.add((isUser: true, text: '[$_selectedTopic] $text', time: timeStr));
      _messages.add((
        isUser: false,
        text:
            'Pesan Anda tercatat dengan nomor tiket $ticketId. Untuk respon lebih cepat dari tim kami, tekan tombol WhatsApp di kanan atas.',
        time: timeStr,
      ));
      _sending = false;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _SupportPageScaffold(
      title: 'Chat dengan Tim MejaKas',
      actions: [
        IconButton(
          tooltip: 'Lanjut via WhatsApp',
          onPressed: () => launchMejakasWhatsApp(
            context,
            customMessage:
                'Halo Tim MejaKas, saya ingin konsultasi terkait topik: $_selectedTopic.',
          ),
          icon: const Icon(Icons.chat_outlined, color: AppColors.green),
        ),
      ],
      body: Column(
        children: [
          // Topic chips
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _topics.map((topic) {
                  final active = topic == _selectedTopic;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        topic,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: active ? Colors.white : AppColors.navy,
                        ),
                      ),
                      selected: active,
                      selectedColor: AppColors.navy,
                      backgroundColor: AppColors.paper,
                      side: BorderSide(
                        color: active ? AppColors.navy : AppColors.border,
                      ),
                      onSelected: (_) => setState(() => _selectedTopic = topic),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1, color: AppColors.border),

          // Chat list
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              itemCount: _messages.length,
              itemBuilder: (_, idx) {
                final m = _messages[idx];
                return Align(
                  alignment:
                      m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                    ),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: m.isUser ? AppColors.navy : Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(m.isUser ? 16 : 4),
                        bottomRight: Radius.circular(m.isUser ? 4 : 16),
                      ),
                      border: m.isUser
                          ? null
                          : Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.text,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: m.isUser ? Colors.white : AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          m.time,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: m.isUser
                                ? Colors.white70
                                : AppColors.slate400,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Input Bar
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: 'Tulis pertanyaan atau kendala Anda...',
                      hintStyle: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.slate400,
                      ),
                      filled: true,
                      fillColor: AppColors.paper,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.navy),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _sendMessage,
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.send_rounded,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 2. RIWAYAT BANTUAN
// ═════════════════════════════════════════════════════════════════════════════

class SupportHistoryPage extends StatefulWidget {
  const SupportHistoryPage({super.key});

  @override
  State<SupportHistoryPage> createState() => _SupportHistoryPageState();
}

class _SupportHistoryPageState extends State<SupportHistoryPage> {
  List<_SupportRecord> _records = const [];
  bool _loading = true;
  String _filter = 'all'; // 'all' | 'chat' | 'feedback'

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _SupportHistoryStore.loadAll();
    if (!mounted) return;
    setState(() {
      _records = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filter == 'all'
        ? _records
        : _records.where((r) => r.kind == _filter).toList();

    return _SupportPageScaffold(
      title: 'Riwayat Bantuan',
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                _FilterChipBtn(
                  label: 'Semua',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: 'Chat Bantuan',
                  selected: _filter == 'chat',
                  onTap: () => setState(() => _filter = 'chat'),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: 'Masukan',
                  selected: _filter == 'feedback',
                  onTap: () => setState(() => _filter = 'feedback'),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: const Icon(
                                  Icons.history_rounded,
                                  size: 32,
                                  color: AppColors.slate400,
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Belum Ada Riwayat Bantuan',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.navy,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Pesan bantuan dan masukan yang Anda kirim akan muncul di sini.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.slate500,
                                ),
                              ),
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                onPressed: () async {
                                  await Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const SupportChatPage(),
                                    ),
                                  );
                                  _load();
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.navy,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(Icons.support_agent_rounded,
                                    size: 18),
                                label: const Text('Chat dengan Tim MejaKas'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final item = filtered[idx];
                          final isChat = item.kind == 'chat';
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isChat
                                            ? AppColors.orangeSoft
                                            : AppColors.greenSoft,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${item.id} · ${item.category}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isChat
                                              ? AppColors.orange
                                              : AppColors.green,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      item.status,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  item.message,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.45,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Text(
                                      _formatShortDateTime(item.createdAt),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.slate400,
                                      ),
                                    ),
                                    const Spacer(),
                                    TextButton(
                                      onPressed: () => launchMejakasWhatsApp(
                                        context,
                                        customMessage:
                                            'Halo Tim MejaKas, follow-up tiket ${item.id} (${item.category}): ${item.message}',
                                      ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.green,
                                        minimumSize: const Size(0, 30),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                      ),
                                      child: const Text(
                                        'Follow-up WA',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : AppColors.navy,
        ),
      ),
      selected: selected,
      selectedColor: AppColors.navy,
      backgroundColor: AppColors.paper,
      side: BorderSide(color: selected ? AppColors.navy : AppColors.border),
      onSelected: (_) => onTap(),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 3. KIRIM MASUKAN
// ═════════════════════════════════════════════════════════════════════════════

class SendFeedbackPage extends StatefulWidget {
  final int initialRating;

  const SendFeedbackPage({super.key, this.initialRating = 5});

  @override
  State<SendFeedbackPage> createState() => _SendFeedbackPageState();
}

class _SendFeedbackPageState extends State<SendFeedbackPage> {
  static const _categories = [
    'Saran Fitur',
    'Laporan Bug',
    'Tampilan UI/UX',
    'Performa Aplikasi',
  ];

  final _ctrl = TextEditingController();
  late int _rating;
  String _category = _categories.first;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _rating = widget.initialRating.clamp(1, 5);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit({bool viaEmail = false}) async {
    final msg = _ctrl.text.trim();
    if (msg.length < 6) {
      _showSupportToast(
        context,
        'Tuliskan masukan minimal 6 karakter agar tim kami bisa memahami.',
        isError: true,
      );
      return;
    }

    setState(() => _submitting = true);
    final ticketId = _SupportHistoryStore.generateTicketId('FB');
    await _SupportHistoryStore.add(
      _SupportRecord(
        id: ticketId,
        kind: 'feedback',
        category: _category,
        message: msg,
        status: 'Tercatat',
        rating: _rating,
        createdAt: DateTime.now(),
      ),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (viaEmail) {
      await _launchSupportEmail(
        context,
        subject: '[$ticketId] Masukan $_category — MejaKas v$kMejakasAppVersion',
        body: 'Rating: $_rating/5\nKategori: $_category\n\nMasukan:\n$msg',
      );
    }

    if (!mounted) return;
    _showSupportToast(
      context,
      'Terima kasih! Masukan Anda tersimpan ($ticketId).',
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return _SupportPageScaffold(
      title: 'Kirim Masukan',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Bantu Kami Membuat MejaKas Lebih Baik',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Setiap saran fitur atau laporan kendala langsung dibaca oleh tim produk kami.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.slate500),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Kategori Masukan',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((cat) {
                      final active = cat == _category;
                      return ChoiceChip(
                        label: Text(
                          cat,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: active ? Colors.white : AppColors.navy,
                          ),
                        ),
                        selected: active,
                        selectedColor: AppColors.navy,
                        backgroundColor: AppColors.paper,
                        side: BorderSide(
                          color: active ? AppColors.navy : AppColors.border,
                        ),
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Kepuasan Anda',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: List.generate(5, (index) {
                      final star = index + 1;
                      final active = star <= _rating;
                      return IconButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _rating = star);
                        },
                        icon: Icon(
                          active
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 32,
                          color: active ? AppColors.amber : AppColors.slate300,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ctrl,
                    minLines: 4,
                    maxLines: 7,
                    decoration: InputDecoration(
                      hintText:
                          'Ceritakan ide fitur atau kendala yang Anda alami...',
                      hintStyle: const TextStyle(
                        fontSize: 13.5,
                        color: AppColors.slate400,
                      ),
                      filled: true,
                      fillColor: AppColors.paper,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.navy),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _submitting ? null : () => _submit(),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _submitting ? 'Mengirim...' : 'Kirim Masukan',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed:
                        _submitting ? null : () => _submit(viaEmail: true),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      side: const BorderSide(color: AppColors.border),
                      minimumSize: const Size.fromHeight(44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.email_outlined, size: 18),
                    label: const Text(
                      'Kirim Sekaligus via Email Support',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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

// ═════════════════════════════════════════════════════════════════════════════
// 4. PUSAT BANTUAN (FAQ SEARCHABLE)
// ═════════════════════════════════════════════════════════════════════════════

class HelpCenterPage extends StatefulWidget {
  const HelpCenterPage({super.key});

  @override
  State<HelpCenterPage> createState() => _HelpCenterPageState();
}

class _HelpCenterPageState extends State<HelpCenterPage> {
  static const _faqs = [
    (
      category: 'Kasir & Varian',
      q: 'Bagaimana cara memilih banyak varian produk saat checkout?',
      a: 'Ketuk produk yang memiliki varian di halaman Kasir, lalu gunakan tombol + / − pada masing-masing varian di dalam popup. Anda bisa memilih beberapa varian sekaligus dalam 1× buka sheet, lalu tekan Simpan.',
    ),
    (
      category: 'Produk & HPP',
      q: 'Bagaimana cara menghitung HPP & margin keuntungan produk?',
      a: 'Masukkan Harga Modal (HPP) saat menambah/mengedit produk atau saat menerima Purchase Order (PO). Sistem otomatis menghitung HPP rata-rata tertimbang (Moving Weighted Average) dan menampilkan margin keuntungan khusus untuk Owner/Admin.',
    ),
    (
      category: 'Printer & Struk',
      q: 'Printer thermal Bluetooth tidak terdeteksi, apa solusinya?',
      a: 'Pastikan Bluetooth HP aktif, printer menyala, dan sudah di-pair melalui Pengaturan Bluetooth perangkat. Lalu buka Pengaturan → Struk → Pilih Printer dan lakukan uji cetak.',
    ),
    (
      category: 'QRIS & Pembayaran',
      q: 'Bagaimana cara mengaktifkan QRIS Dinamis otomatis?',
      a: 'Buka Pengaturan → Profil Toko, lalu scan atau unggah gambar QRIS statis toko Anda. Setelah tersimpan, setiap transaksi QRIS di kasir otomatis mengisi nominal pembayaran.',
    ),
    (
      category: 'Mode Offline',
      q: 'Apakah kasir tetap bisa bertransaksi saat internet mati?',
      a: 'Ya. Transaksi tunai saat offline akan masuk ke antrean sinkronisasi lokal dan otomatis terkirim ke server begitu koneksi internet kembali aktif.',
    ),
    (
      category: 'Akun & Keamanan',
      q: 'Bagaimana cara mengamankan pembatalan transaksi kasir?',
      a: 'Aktifkan PIN Keamanan Owner di menu Pengaturan → PIN Keamanan Owner agar setiap pembatalan atau retur transaksi membutuhkan otorisasi Owner.',
    ),
  ];

  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _faqs
        : _faqs
            .where((f) =>
                f.q.toLowerCase().contains(q) ||
                f.a.toLowerCase().contains(q) ||
                f.category.toLowerCase().contains(q))
            .toList();

    return _SupportPageScaffold(
      title: 'Pusat Bantuan',
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari panduan (varian, printer, QRIS, HPP)...',
                hintStyle: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.slate400,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppColors.slate500,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: AppColors.paper,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: Text(
                        'Panduan tidak ditemukan. Coba kata kunci lain atau hubungi tim kami.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.slate500,
                        ),
                      ),
                    ),
                  )
                else
                  ...filtered.map(
                    (f) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              f.category.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                                color: AppColors.orange,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              f.q,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ],
                        ),
                        children: [
                          Text(
                            f.a,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.55,
                              color: AppColors.slate600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.navy,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Masih butuh bantuan?',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tim MejaKas siap membantu operasional toko Anda.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: () => launchMejakasWhatsApp(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'WhatsApp',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 5. INFORMASI VERSI TERBARU
// ═════════════════════════════════════════════════════════════════════════════

class AppVersionPage extends StatelessWidget {
  const AppVersionPage({super.key});

  String get _platformLabel {
    if (kIsWeb) return 'Web';
    if (Platform.isIOS) return 'iOS';
    if (Platform.isAndroid) return 'Android';
    return 'Desktop';
  }

  @override
  Widget build(BuildContext context) {
    final diagText =
        'MejaKas POS v$kMejakasAppVersion (Build $kMejakasAppBuild) • $_platformLabel';

    return _SupportPageScaffold(
      title: 'Informasi Versi',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Center(
                          child: Text(
                            'M',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'MejaKas POS',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Versi $kMejakasAppVersion (Build $kMejakasAppBuild) · $_platformLabel',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.slate600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.greenSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              size: 15,
                              color: AppColors.green,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'Anda menggunakan versi terbaru',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pembaruan Terbaru (v$kMejakasAppVersion)',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      SizedBox(height: 10),
                      _ChangelogRow(
                        'Fast Multi-Variant Picker di Kasir — pilih banyak varian dalam 1× buka sheet.',
                      ),
                      _ChangelogRow(
                        'Detail Produk lengkap, dukungan Varian Produk, dan Satuan Dasar per kategori usaha.',
                      ),
                      _ChangelogRow(
                        'Perhitungan HPP Rata-Rata Tertimbang & Snapshot margin transaksi otomatis.',
                      ),
                      _ChangelogRow(
                        'Dukungan 6 kategori usaha + Mode Gelap Navy untuk tampilan autentikasi & onboarding.',
                      ),
                      _ChangelogRow(
                        'Verifikasi OTP untuk keamanan penghapusan akun permanen.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: diagText));
                    if (context.mounted) {
                      _showSupportToast(
                        context,
                        'Info versi disalin: $diagText',
                      );
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    side: const BorderSide(color: AppColors.border),
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text(
                    'Salin Informasi Versi',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChangelogRow extends StatelessWidget {
  final String text;
  const _ChangelogRow(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(Icons.circle, size: 6, color: AppColors.orange),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppColors.slate600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 6. KETENTUAN LAYANAN
// ═════════════════════════════════════════════════════════════════════════════

class TermsOfServicePage extends StatelessWidget {
  const TermsOfServicePage({super.key});

  static const _webUrl = '$kMejakasWebBaseUrl/terms';

  @override
  Widget build(BuildContext context) {
    return _SupportPageScaffold(
      title: 'Ketentuan Layanan',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ketentuan Layanan MejaKas',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Berlaku untuk seluruh pengguna aplikasi Web & Mobile MejaKas',
                    style: TextStyle(fontSize: 12, color: AppColors.slate500),
                  ),
                  const SizedBox(height: 14),
                  const _LegalBlock(
                    heading: '1. Penggunaan Layanan',
                    body:
                        'MejaKas menyediakan layanan aplikasi kasir (Point of Sale), manajemen stok, laporan keuangan, serta layanan PPOB untuk membantu operasional usaha Anda secara sah dan sesuai hukum yang berlaku di Indonesia.',
                  ),
                  const _LegalBlock(
                    heading: '2. Akun & Keamanan',
                    body:
                        'Pemilik toko bertanggung jawab menjaga kerahasiaan kata sandi, PIN Owner, serta akses staf/kasir yang didaftarkan pada toko. Segala aktivitas yang dilakukan melalui akun Anda merupakan tanggung jawab pemilik akun.',
                  ),
                  const _LegalBlock(
                    heading: '3. Kepemilikan Data Usaha',
                    body:
                        'Seluruh data produk, transaksi, pelanggan, dan laporan yang Anda masukkan tetap menjadi milik Anda sepenuhnya. MejaKas hanya memproses data tersebut untuk menjalankan layanan dan sinkronisasi.',
                  ),
                  const _LegalBlock(
                    heading: '4. Langganan & Transaksi PPOB',
                    body:
                        'Paket langganan dan saldo PPOB mengikuti ketentuan tarif yang tampil di aplikasi. Jika terjadi kegagalan transaksi PPOB dari sisi penyedia, saldo akan dikembalikan otomatis sesuai status rekonsiliasi sistem.',
                  ),
                  const _LegalBlock(
                    heading: '5. Perubahan & Kontak',
                    body:
                        'MejaKas dapat memperbarui ketentuan ini sewaktu-waktu demi peningkatan kualitas layanan. Pertanyaan terkait ketentuan layanan dapat dikirim ke $kMejakasSupportEmail.',
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: _webUrl),
                      );
                      if (context.mounted) {
                        _showSupportToast(
                          context,
                          'Tautan $_webUrl disalin ke clipboard.',
                        );
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text(
                      'Salin Tautan Ketentuan Layanan',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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

class _LegalBlock extends StatelessWidget {
  final String heading;
  final String body;

  const _LegalBlock({required this.heading, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13,
              height: 1.55,
              color: AppColors.slate600,
            ),
          ),
        ],
      ),
    );
  }
}

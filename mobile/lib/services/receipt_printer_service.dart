import 'package:dio/dio.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/business_category.dart';
import '../models/models.dart';
import '../utils/currency.dart';

class PrinterException implements Exception {
  final String message;

  const PrinterException(this.message);

  @override
  String toString() => message;
}

class ReceiptPrinterService {
  static const _printerMacKey = 'kasirku_bt_printer_mac';
  static const _printerNameKey = 'kasirku_bt_printer_name';

  Future<void> _ensureBluetoothReady() async {
    if (kIsWeb) {
      throw const PrinterException(
        'Cetak printer thermal Bluetooth hanya tersedia di aplikasi Android/iOS.',
      );
    }

    try {
      final granted = await PrintBluetoothThermal.isPermissionBluetoothGranted;
      if (!granted) {
        throw const PrinterException(
          'Izin Bluetooth belum diberikan. Izinkan akses "Perangkat Terdekat / Bluetooth" di pengaturan aplikasi HP Anda.',
        );
      }

      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        throw const PrinterException(
          'Bluetooth HP belum aktif. Silakan nyalakan Bluetooth terlebih dahulu.',
        );
      }
    } on PrinterException {
      rethrow;
    } on PlatformException catch (e) {
      throw PrinterException(_mapPlatformError(e));
    }
  }

  String _mapPlatformError(PlatformException e) {
    if (e.code == 'PERMISSION_DENIED') {
      return 'Izin Bluetooth belum diberikan. Izinkan akses Bluetooth di pengaturan aplikasi HP Anda.';
    }
    return e.message?.isNotEmpty == true
        ? e.message!
        : 'Terjadi gangguan koneksi Bluetooth (${e.code}).';
  }

  Future<List<BluetoothInfo>> getPairedPrinters() async {
    await _ensureBluetoothReady();
    try {
      return await PrintBluetoothThermal.pairedBluetooths;
    } on PlatformException catch (e) {
      throw PrinterException(_mapPlatformError(e));
    }
  }

  Future<String?> getSavedPrinterMac() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_printerMacKey);
  }

  Future<String?> getSavedPrinterName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_printerNameKey);
  }

  Future<bool> connectAndSave(BluetoothInfo device) async {
    await _ensureBluetoothReady();
    try {
      final alreadyConnected = await PrintBluetoothThermal.connectionStatus;
      if (alreadyConnected) {
        await PrintBluetoothThermal.disconnect;
      }

      final connected = await PrintBluetoothThermal.connect(
        macPrinterAddress: device.macAdress,
      );
      if (connected) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_printerMacKey, device.macAdress);
        await prefs.setString(_printerNameKey, device.name);
      }
      return connected;
    } on PlatformException catch (e) {
      throw PrinterException(_mapPlatformError(e));
    }
  }

  Future<void> disconnectAndForget() async {
    if (!kIsWeb) {
      try {
        final granted =
            await PrintBluetoothThermal.isPermissionBluetoothGranted;
        if (granted) {
          final isConnected = await PrintBluetoothThermal.connectionStatus;
          if (isConnected) {
            await PrintBluetoothThermal.disconnect;
          }
        }
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_printerMacKey);
    await prefs.remove(_printerNameKey);
  }

  Future<bool> ensureConnected() async {
    await _ensureBluetoothReady();

    try {
      final isConnected = await PrintBluetoothThermal.connectionStatus;
      if (isConnected) return true;

      final savedMac = await getSavedPrinterMac();
      if (savedMac == null || savedMac.isEmpty) {
        throw const PrinterException(
          'Printer Bluetooth belum dipilih. Pilih printer di menu Toko & Pengaturan terlebih dahulu.',
        );
      }

      final connected = await PrintBluetoothThermal.connect(
        macPrinterAddress: savedMac,
      );
      if (!connected) {
        final savedName = await getSavedPrinterName();
        final label = savedName != null && savedName.isNotEmpty
            ? ' ($savedName)'
            : '';
        throw PrinterException(
          'Gagal terhubung ke printer$label. Pastikan printer menyala, sudah di-pair, dan dekat dengan HP.',
        );
      }
      return true;
    } on PrinterException {
      rethrow;
    } on PlatformException catch (e) {
      throw PrinterException(_mapPlatformError(e));
    }
  }

  Future<List<int>> _buildLogoBytes(
    Generator generator,
    StoreInfo store,
  ) async {
    final url = store.logoUrl;
    if (url == null || url.isEmpty) return const <int>[];

    try {
      final res = await Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          responseType: ResponseType.bytes,
        ),
      ).get<List<int>>(url);

      final raw = res.data;
      if (raw == null || raw.isEmpty) return const <int>[];

      final decoded = img.decodeImage(Uint8List.fromList(raw));
      if (decoded == null) return const <int>[];

      final targetWidth = store.paperSize >= 80 ? 220 : 160;
      final resized = decoded.width > targetWidth
          ? img.copyResize(decoded, width: targetWidth)
          : decoded;

      // Composite onto white background so transparent PNGs print cleanly.
      final flattened = img.Image(
        width: resized.width,
        height: resized.height,
      );
      img.fill(flattened, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(flattened, resized);

      return <int>[
        ...generator.imageRaster(flattened, align: PosAlign.center),
        ...generator.feed(1),
      ];
    } catch (_) {
      return const <int>[];
    }
  }

  Future<void> printReceipt({
    required StoreInfo store,
    required TransactionItem transaction,
  }) async {
    await ensureConnected();

    final profile = await CapabilityProfile.load();
    final paperSize =
        store.paperSize >= 80 ? PaperSize.mm80 : PaperSize.mm58;
    final generator = Generator(paperSize, profile);
    final bytes = <int>[];

    bytes.addAll(generator.reset());
    bytes.addAll(await _buildLogoBytes(generator, store));
    bytes.addAll(
      generator.text(
        store.name.toUpperCase(),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size1,
        ),
      ),
    );

    if (store.address.isNotEmpty) {
      bytes.addAll(
        generator.text(
          store.address,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }
    if (store.phone.isNotEmpty) {
      bytes.addAll(
        generator.text(
          'Telp: ${store.phone}',
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    final bizCat = BusinessCategories.byKey(store.businessCategory);
    bytes.addAll(generator.hr());
    bytes.addAll(generator.text('No   : ${transaction.transactionCode}'));
    bytes.addAll(
      generator.text('Tgl  : ${formatDateTime(transaction.createdAt)}'),
    );
    bytes.addAll(generator.text('Kasir: ${transaction.cashierName}'));
    if (transaction.customerName != null &&
        transaction.customerName!.trim().isNotEmpty) {
      bytes.addAll(
        generator.text(
          '${bizCat.receiptCustomerLabel}: ${transaction.customerName!.trim()}',
        ),
      );
    }
    bytes.addAll(generator.text('Bayar: ${transaction.paymentMethodName}'));
    bytes.addAll(generator.hr());

    for (final item in transaction.items) {
      final label = item.variantName != null && item.variantName!.isNotEmpty
          ? '${item.productName} (${item.variantName})'
          : item.productName;
      bytes.addAll(generator.text(label));
      bytes.addAll(
        generator.row([
          PosColumn(
            text: '${item.quantity}x ${formatRupiah(item.price)}',
            width: 7,
          ),
          PosColumn(
            text: formatRupiah(item.subtotal),
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]),
      );
    }

    bytes.addAll(generator.hr());
    bytes.addAll(
      generator.row([
        PosColumn(text: 'Subtotal', width: 6),
        PosColumn(
          text: formatRupiah(transaction.subtotalAmount),
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );

    if (transaction.discountAmount > 0) {
      bytes.addAll(
        generator.row([
          PosColumn(text: 'Diskon', width: 6),
          PosColumn(
            text: '-${formatRupiah(transaction.discountAmount)}',
            width: 6,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]),
      );
    }

    if (transaction.taxAmount > 0) {
      bytes.addAll(
        generator.row([
          PosColumn(text: 'Pajak', width: 6),
          PosColumn(
            text: formatRupiah(transaction.taxAmount),
            width: 6,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]),
      );
    }

    bytes.addAll(
      generator.row([
        PosColumn(
          text: 'TOTAL',
          width: 6,
          styles: const PosStyles(bold: true),
        ),
        PosColumn(
          text: formatRupiah(transaction.totalAmount),
          width: 6,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );
    bytes.addAll(
      generator.row([
        PosColumn(text: 'Bayar', width: 6),
        PosColumn(
          text: formatRupiah(transaction.paidAmount),
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );
    bytes.addAll(
      generator.row([
        PosColumn(text: 'Kembali', width: 6),
        PosColumn(
          text: formatRupiah(transaction.changeAmount),
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );

    bytes.addAll(generator.hr());
    bytes.addAll(
      generator.text(
        store.receiptFooter,
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ),
    );
    if (store.receiptFooter.trim().toUpperCase() == 'TERIMA KASIH') {
      bytes.addAll(
        generator.text(
          bizCat.defaultReceiptNote,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }
    bytes.addAll(generator.feed(3));

    try {
      final ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (!ok) {
        throw const PrinterException(
          'Gagal mengirim data struk ke printer Bluetooth.',
        );
      }
    } on PrinterException {
      rethrow;
    } on PlatformException catch (e) {
      throw PrinterException(_mapPlatformError(e));
    }
  }

  Future<void> printTest(StoreInfo store) async {
    await ensureConnected();

    final profile = await CapabilityProfile.load();
    final paperSize =
        store.paperSize >= 80 ? PaperSize.mm80 : PaperSize.mm58;
    final generator = Generator(paperSize, profile);
    final logoBytes = await _buildLogoBytes(generator, store);
    final bytes = <int>[
      ...generator.reset(),
      ...logoBytes,
      ...generator.text(
        store.name.toUpperCase(),
        styles: const PosStyles(align: PosAlign.center, bold: true),
      ),
      ...generator.text(
        'TES CETAK PRINTER MEJAKAS',
        styles: const PosStyles(align: PosAlign.center),
      ),
      ...generator.hr(),
      ...generator.text(
        'Koneksi Bluetooth berhasil!',
        styles: const PosStyles(align: PosAlign.center),
      ),
      ...generator.feed(3),
    ];

    try {
      final ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (!ok) {
        throw const PrinterException('Gagal mencetak struk tes.');
      }
    } on PrinterException {
      rethrow;
    } on PlatformException catch (e) {
      throw PrinterException(_mapPlatformError(e));
    }
  }
}

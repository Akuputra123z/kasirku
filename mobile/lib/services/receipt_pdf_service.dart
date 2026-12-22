import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../utils/currency.dart';

class ReceiptPdfService {
  static Future<Uint8List> buildReceiptPdf({
    required TransactionItem transaction,
    StoreInfo? store,
  }) async {
    final doc = pw.Document(
      title: 'Struk #${transaction.transactionCode}',
      author: store?.name ?? 'MejaKas',
    );

    pw.MemoryImage? logoImage;
    final logoUrl = store?.logoUrl;
    if (logoUrl != null && logoUrl.isNotEmpty) {
      logoImage = await _fetchLogoAsPng(logoUrl);
    }

    final storeName = (store?.name.trim().isNotEmpty == true)
        ? store!.name.trim()
        : 'MejaKas';
    final storeAddress = store?.address.trim() ?? '';
    final storePhone = store?.phone.trim() ?? '';
    final footerText = (store?.receiptFooter.trim().isNotEmpty == true)
        ? store!.receiptFooter.trim()
        : 'TERIMA KASIH';

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80.copyWith(
          marginTop: 12,
          marginBottom: 16,
          marginLeft: 12,
          marginRight: 12,
        ),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              if (logoImage != null) ...[
                pw.Center(
                  child: pw.Container(
                    width: 44,
                    height: 44,
                    child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                  ),
                ),
                pw.SizedBox(height: 6),
              ],
              pw.Text(
                storeName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (storeAddress.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  storeAddress,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
              if (storePhone.isNotEmpty) ...[
                pw.SizedBox(height: 1),
                pw.Text(
                  storePhone,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(
                    fontSize: 8.5,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
              pw.SizedBox(height: 8),
              _dashedDivider(),
              pw.SizedBox(height: 6),
              _metaRow('No. Struk', '#${transaction.transactionCode}'),
              _metaRow('Tanggal', formatDateTime(transaction.createdAt)),
              _metaRow('Kasir', transaction.cashierName),
              _metaRow('Pembayaran', transaction.paymentMethodName),
              pw.SizedBox(height: 6),
              _dashedDivider(),
              pw.SizedBox(height: 6),
              ...transaction.items.map((item) {
                final title = (item.variantName != null &&
                        item.variantName!.trim().isNotEmpty)
                    ? '${item.productName} (${item.variantName})'
                    : item.productName;
                return pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 5),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        title,
                        style: pw.TextStyle(
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 1),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '${item.quantity} x ${formatRupiah(item.price)}',
                            style: const pw.TextStyle(
                              fontSize: 8.5,
                              color: PdfColors.grey700,
                            ),
                          ),
                          pw.Text(
                            formatRupiah(item.subtotal),
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
              pw.SizedBox(height: 2),
              _dashedDivider(),
              pw.SizedBox(height: 6),
              _summaryRow('Subtotal', formatRupiah(transaction.subtotalAmount)),
              if (transaction.discountAmount > 0)
                _summaryRow(
                  'Diskon',
                  '-${formatRupiah(transaction.discountAmount)}',
                ),
              if (transaction.taxAmount > 0)
                _summaryRow('Pajak / Biaya', formatRupiah(transaction.taxAmount)),
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'TOTAL',
                      style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      formatRupiah(transaction.totalAmount),
                      style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 5),
              _summaryRow('Dibayar', formatRupiah(transaction.paidAmount)),
              if (transaction.changeAmount > 0)
                _summaryRow('Kembalian', formatRupiah(transaction.changeAmount)),
              pw.SizedBox(height: 8),
              _dashedDivider(),
              pw.SizedBox(height: 8),
              pw.Text(
                footerText,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                'Struk Digital · MejaKas',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  /// Generate PDF Struk dan buka Share Sheet sistem (siap kirim langsung ke WhatsApp).
  static Future<void> shareReceiptPdf({
    required TransactionItem transaction,
    StoreInfo? store,
  }) async {
    final pdfBytes = await buildReceiptPdf(
      transaction: transaction,
      store: store,
    );

    final safeCode = transaction.transactionCode
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = 'Struk-$safeCode.pdf';
    final storeName = store?.name ?? 'MejaKas';
    final caption =
        'Struk Pembelian $storeName (#${transaction.transactionCode}) - Total ${formatRupiah(transaction.totalAmount)}';

    if (kIsWeb) {
      await Share.shareXFiles(
        [XFile.fromData(pdfBytes, name: fileName, mimeType: 'application/pdf')],
        subject: 'Struk #$safeCode',
        text: caption,
      );
      return;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(pdfBytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, name: fileName, mimeType: 'application/pdf')],
      subject: 'Struk #$safeCode - $storeName',
      text: caption,
    );
  }

  static Future<pw.MemoryImage?> _fetchLogoAsPng(String url) async {
    try {
      final res = await Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
          responseType: ResponseType.bytes,
        ),
      ).get<List<int>>(url);

      final raw = res.data;
      if (raw == null || raw.isEmpty) return null;
      final decoded = img.decodeImage(Uint8List.fromList(raw));
      if (decoded == null) return null;
      final resized = img.copyResize(decoded, width: 160);
      final pngBytes = Uint8List.fromList(img.encodePng(resized));
      return pw.MemoryImage(pngBytes);
    } catch (_) {
      return null;
    }
  }

  static pw.Widget _dashedDivider() {
    return pw.Divider(
      height: 1,
      thickness: 0.6,
      color: PdfColors.grey500,
      borderStyle: pw.BorderStyle.dashed,
    );
  }

  static pw.Widget _metaRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Text(
              value,
              textAlign: pw.TextAlign.right,
              style: const pw.TextStyle(fontSize: 8.5),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _summaryRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
          ),
          pw.Text(
            value,
            style: const pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
  }
}

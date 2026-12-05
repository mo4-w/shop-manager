import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/app_database.dart';

/// Builds an Arabic invoice PDF using a bundled, offline-capable Amiri font.
class InvoicePdfService {
  static Future<Uint8List> build(
      {required int invoiceId, required bool sale}) async {
    final db = await AppDatabase.instance.db;
    final header = await db.query(sale ? 'sale_invoices' : 'purchase_invoices',
        where: 'id=?', whereArgs: [invoiceId]);
    if (header.isEmpty) throw StateError('الفاتورة غير موجودة');
    final invoice = header.first;
    final lineRows = await db.query(sale ? 'sale_lines' : 'purchase_lines',
        where: 'invoice_id=?', whereArgs: [invoiceId]);
    final prefs = await SharedPreferences.getInstance();
    final fontData = await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
    final font = pw.Font.ttf(fontData);
    final pdf =
        pw.Document(theme: pw.ThemeData.withFont(base: font, bold: font));
    final products = <List<String>>[];
    for (final line in lineRows) {
      final item =
          await db.query('items', where: 'id=?', whereArgs: [line['item_id']]);
      products.add([
        item.isEmpty ? 'صنف' : '${item.first['name']}',
        '${line['qty']}',
        '${line['unit_factor']} حبة/وحدة',
        '${line['price']}',
        ((line['qty'] as num) * (line['price'] as num)).toStringAsFixed(2),
      ]);
    }
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (context) => pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(prefs.getString('store_name') ?? 'إدارة المتجر',
                  style: pw.TextStyle(font: font, fontSize: 24)),
              pw.Text(prefs.getString('store_address') ?? '',
                  style: pw.TextStyle(font: font, fontSize: 11)),
              pw.Text(prefs.getString('store_phone') ?? '',
                  style: pw.TextStyle(font: font, fontSize: 11)),
              pw.Divider(),
              pw.Text(
                  sale
                      ? 'فاتورة مبيعات رقم $invoiceId'
                      : 'فاتورة مشتريات رقم $invoiceId',
                  style: pw.TextStyle(font: font, fontSize: 18)),
              pw.Text(
                  'الطرف: ${invoice['party'] ?? '—'}   •   ${invoice['date']}'),
              pw.Text('نوع الفاتورة: ${invoice['kind']}'),
              pw.SizedBox(height: 18),
              pw.TableHelper.fromTextArray(
                headers: const [
                  'الصنف',
                  'الكمية',
                  'الوحدة',
                  'السعر',
                  'الإجمالي'
                ],
                data: products,
                headerStyle: pw.TextStyle(font: font, fontSize: 10),
                cellStyle: pw.TextStyle(font: font, fontSize: 10),
                headerDecoration:
                    const pw.BoxDecoration(color: PdfColor.fromInt(0xFFE8EEF4)),
                cellAlignment: pw.Alignment.center,
              ),
              pw.SizedBox(height: 14),
              pw.Text('الإجمالي: ${invoice['total']}'),
              pw.Text('المدفوع: ${invoice['paid']}'),
              pw.Text(
                  'المتبقي: ${((invoice['total'] as num) - (invoice['paid'] as num)).toStringAsFixed(2)}'),
              pw.Spacer(),
              pw.Center(
                  child: pw.Text('شكراً لتعاملكم معنا',
                      style: pw.TextStyle(font: font))),
            ]),
      ),
    ));
    return pdf.save();
  }

  static Future<void> share(
      {required int invoiceId, required bool sale}) async {
    final bytes = await build(invoiceId: invoiceId, sale: sale);
    await Printing.sharePdf(bytes: bytes, filename: 'invoice_$invoiceId.pdf');
  }
}

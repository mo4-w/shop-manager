import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../services/app_preferences.dart';
import '../services/invoice_pdf_service.dart';
import '../widgets/shared.dart';

/// Invoice history with optional edit/delete tools controlled in settings.
class InvoiceHistory extends StatefulWidget {
  final bool sale;
  const InvoiceHistory({super.key, required this.sale});

  @override
  State<InvoiceHistory> createState() => _InvoiceHistoryState();
}

class _InvoiceHistoryState extends State<InvoiceHistory> {
  List<Map<String, Object?>> rows = [];
  bool _canEditDelete = false;

  String get _invoiceTable =>
      widget.sale ? 'sale_invoices' : 'purchase_invoices';
  String get _lineTable => widget.sale ? 'sale_lines' : 'purchase_lines';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await AppDatabase.instance.rows(_invoiceTable);
    final permission = await AppPreferences.editDeleteEnabled;
    if (mounted) {
      setState(() {
        rows = records;
        _canEditDelete = permission;
      });
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _editInvoice(Map<String, Object?> invoice) async {
    if (!_canEditDelete) return;
    final database = await AppDatabase.instance.db;
    final lines = await database
        .query(_lineTable, where: 'invoice_id=?', whereArgs: [invoice['id']]);
    if (lines.isEmpty) {
      _message('لا يمكن تعديل فاتورة لا تحتوي على بنود');
      return;
    }
    if (!mounted) return;

    final party = TextEditingController(text: '${invoice['party'] ?? ''}');
    final quantity = TextEditingController(text: '${lines.first['qty']}');
    final price = TextEditingController(text: '${lines.first['price']}');
    final paid = TextEditingController(text: '${invoice['paid']}');
    final formKey = GlobalKey<FormState>();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(widget.sale ? 'تعديل فاتورة البيع' : 'تعديل فاتورة الشراء'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: party,
                decoration: const InputDecoration(labelText: 'اسم الطرف'),
              ),
              TextFormField(
                controller: quantity,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'الكمية'),
                validator: (value) {
                  final number = double.tryParse(value ?? '');
                  return number == null || number <= 0
                      ? 'أدخل كمية أكبر من صفر'
                      : null;
                },
              ),
              TextFormField(
                controller: price,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'السعر للوحدة'),
                validator: (value) {
                  final number = double.tryParse(value ?? '');
                  return number == null || number < 0
                      ? 'أدخل سعراً صحيحاً'
                      : null;
                },
              ),
              TextFormField(
                controller: paid,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'المبلغ المدفوع'),
                validator: (value) {
                  final number = double.tryParse(value ?? '');
                  final total = (double.tryParse(quantity.text) ?? 0) *
                      (double.tryParse(price.text) ?? 0);
                  return number == null || number < 0 || number > total
                      ? 'يجب أن يكون المدفوع بين صفر وإجمالي الفاتورة'
                      : null;
                },
              ),
              const SizedBox(height: 8),
              const Text(
                  'سيعاد احتساب المخزون قبل تطبيق التعديل. تاريخ ونوع الفاتورة محفوظان.'),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('حفظ التعديل'),
          ),
        ],
      ),
    );

    if (accepted == true) {
      final updatedLines =
          lines.map((line) => Map<String, Object?>.from(line)).toList();
      updatedLines[0]['qty'] = double.parse(quantity.text);
      updatedLines[0]['price'] = double.parse(price.text);
      final total = updatedLines.fold<double>(
          0,
          (sum, line) =>
              sum +
              (line['qty'] as num).toDouble() *
                  (line['price'] as num).toDouble());
      try {
        await AppDatabase.instance.updateInvoice(
          sale: widget.sale,
          invoiceId: invoice['id'] as int,
          party: party.text.trim().isEmpty ? null : party.text.trim(),
          kind: '${invoice['kind']}',
          total: total,
          paid: double.parse(paid.text),
          lines: updatedLines,
        );
        await _load();
        _message('تم تعديل الفاتورة وتحديث المخزون والرصيد');
      } catch (error) {
        _message('تعذر تعديل الفاتورة: $error');
      }
    }
    party.dispose();
    quantity.dispose();
    price.dispose();
    paid.dispose();
  }

  Future<void> _deleteInvoice(Map<String, Object?> invoice) async {
    if (!_canEditDelete) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد حذف الفاتورة'),
        content: Text(
            'سيتم حذف فاتورة ${invoice['id']} وعكس أثرها على المخزون والرصيد. هل تريد المتابعة؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('حذف الفاتورة')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AppDatabase.instance
          .deleteInvoice(sale: widget.sale, invoiceId: invoice['id'] as int);
      await _load();
      _message('تم حذف الفاتورة وعكس أثرها');
    } catch (error) {
      _message('تعذر حذف الفاتورة: $error');
    }
  }

  Future<void> _sharePdf(Map<String, Object?> invoice) async {
    try {
      await InvoicePdfService.share(
          invoiceId: invoice['id'] as int, sale: widget.sale);
    } catch (error) {
      _message('تعذر إنشاء PDF: $error');
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text(widget.sale ? 'فواتير المبيعات' : 'فواتير المشتريات',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 18, color: ink)),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: Text('لا توجد فواتير مسجلة')),
              ),
            ...rows.map((invoice) {
              final total = (invoice['total'] as num).toDouble();
              final paid = (invoice['paid'] as num).toDouble();
              final remaining = (total - paid).clamp(0, double.infinity);
              return Card(
                child: ListTile(
                  leading: Icon(
                      widget.sale
                          ? Icons.receipt_long
                          : Icons.shopping_bag_outlined,
                      color: ink),
                  title: Text(
                      '${invoice['party'] ?? 'بدون اسم'} • ${invoice['kind']}'),
                  subtitle: Text(
                      '${invoice['date']}\nالإجمالي ${total.toStringAsFixed(2)} | المدفوع ${paid.toStringAsFixed(2)} | المتبقي ${remaining.toStringAsFixed(2)}'),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'مشاركة PDF',
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        onPressed: () => _sharePdf(invoice),
                      ),
                      if (_canEditDelete)
                        PopupMenuButton<String>(
                          tooltip: 'إجراءات الفاتورة',
                          onSelected: (value) {
                            if (value == 'edit') _editInvoice(invoice);
                            if (value == 'delete') _deleteInvoice(invoice);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('تعديل')),
                            PopupMenuItem(value: 'delete', child: Text('حذف')),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      );
}

/// Balances from invoices; cash settlement or goods return adjusts stock/debt.
class DebtLedger extends StatefulWidget {
  final bool customer;
  const DebtLedger({super.key, required this.customer});
  @override
  State<DebtLedger> createState() => _DebtLedgerState();
}

class _DebtLedgerState extends State<DebtLedger> {
  List<Map<String, Object?>> rows = [];
  String get invoiceTable =>
      widget.customer ? 'sale_invoices' : 'purchase_invoices';
  String get lineTable => widget.customer ? 'sale_lines' : 'purchase_lines';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all =
        await AppDatabase.instance.rows(invoiceTable, orderBy: 'id DESC');
    rows = all
        .where((row) => (row['total'] as num) > (row['paid'] as num))
        .toList();
    if (mounted) setState(() {});
  }

  Future<void> _settle(Map<String, Object?> invoice) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (dialogContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.payments),
              title: const Text('سداد نقدي'),
              onTap: () => Navigator.pop(dialogContext, 'cash')),
          ListTile(
              leading: const Icon(Icons.assignment_return),
              title: const Text('مرتجع بضاعة'),
              onTap: () => Navigator.pop(dialogContext, 'return')),
        ]),
      ),
    );
    if (choice == 'cash') {
      final controller = TextEditingController();
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('سداد نقدي'),
          content: TextField(
              controller: controller,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'مبلغ السداد')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('تسجيل')),
          ],
        ),
      );
      if (accepted == true) {
        final value = double.tryParse(controller.text) ?? 0;
        final updated = (invoice['paid'] as num).toDouble() + value;
        if (value > 0 && updated <= (invoice['total'] as num)) {
          await AppDatabase.instance
              .update(invoiceTable, invoice['id'] as int, {'paid': updated});
        }
      }
      controller.dispose();
    } else if (choice == 'return') {
      final database = await AppDatabase.instance.db;
      final invoiceLines = await database
          .query(lineTable, where: 'invoice_id=?', whereArgs: [invoice['id']]);
      if (invoiceLines.isEmpty) return;
      final line = invoiceLines.first;
      final itemRows = await database
          .query('items', where: 'id=?', whereArgs: [line['item_id']]);
      if (itemRows.isEmpty) return;
      final item = itemRows.first;
      final maxQty = (line['qty'] as num).toDouble();
      final quantity = TextEditingController(text: '1');
      if (!mounted) return;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('مرتجع: ${item['name']}'),
          content: TextField(
              controller: quantity,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  InputDecoration(labelText: 'الكمية (حد أقصى $maxQty)')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('تأكيد')),
          ],
        ),
      );
      if (accepted == true) {
        final qty = double.tryParse(quantity.text) ?? 0;
        if (qty <= 0 || qty > maxQty) return;
        final credit = qty * (line['price'] as num).toDouble();
        await database.transaction((txn) async {
          final direction = widget.customer ? 1 : -1;
          await txn.rawUpdate('UPDATE items SET stock=stock+? WHERE id=?', [
            qty * (line['unit_factor'] as num).toDouble() * direction,
            line['item_id'],
          ]);
          final adjusted = ((invoice['paid'] as num).toDouble() + credit)
              .clamp(0, (invoice['total'] as num).toDouble());
          await txn.update(invoiceTable, {'paid': adjusted},
              where: 'id=?', whereArgs: [invoice['id']]);
        });
      }
      quantity.dispose();
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text(widget.customer ? 'آجل العملاء' : 'آجل التجار',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: ink)),
            ...rows.map((invoice) {
              final remaining =
                  (invoice['total'] as num) - (invoice['paid'] as num);
              return Card(
                child: ListTile(
                  title: Text('${invoice['party'] ?? 'بدون اسم'}'),
                  subtitle: Text(
                      '${invoice['date']} • المتبقي ${remaining.toStringAsFixed(2)}'),
                  trailing: IconButton(
                    tooltip: 'تسوية',
                    icon: const Icon(Icons.handshake_outlined, color: emerald),
                    onPressed: () => _settle(invoice),
                  ),
                ),
              );
            }),
          ],
        ),
      );
}

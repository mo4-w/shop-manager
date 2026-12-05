import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../widgets/shared.dart';
import '../services/invoice_pdf_service.dart';

/// Read-only invoice history with a manual refresh for locally stored records.
class InvoiceHistory extends StatefulWidget {
  final bool sale;
  const InvoiceHistory({super.key, required this.sale});
  @override
  State<InvoiceHistory> createState() => _InvoiceHistoryState();
}

class _InvoiceHistoryState extends State<InvoiceHistory> {
  List<Map<String, Object?>> rows = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    rows = await AppDatabase.instance
        .rows(widget.sale ? 'sale_invoices' : 'purchase_invoices');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Text(widget.sale ? 'فواتير المبيعات' : 'فواتير المشتريات',
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 18, color: ink)),
          ...rows.map((r) => Card(
                  child: ListTile(
                leading: Icon(
                    widget.sale
                        ? Icons.receipt_long
                        : Icons.shopping_bag_outlined,
                    color: ink),
                title: Text('${r['party'] ?? 'بدون اسم'} • ${r['kind']}'),
                subtitle: Text(
                    '${r['date']}\nالإجمالي ${r['total']} | المدفوع ${r['paid']}'),
                isThreeLine: true,
                trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                          'متبقٍ ${((r['total'] as num) - (r['paid'] as num)).toStringAsFixed(2)}',
                          style: const TextStyle(
                              color: Colors.red, fontWeight: FontWeight.bold)),
                      IconButton(
                          tooltip: 'مشاركة PDF',
                          icon: const Icon(Icons.picture_as_pdf_outlined),
                          onPressed: () async {
                            try {
                              await InvoicePdfService.share(
                                  invoiceId: r['id'] as int, sale: widget.sale);
                            } catch (e) {
                              if (context.mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text('تعذر إنشاء PDF: $e')));
                            }
                          }),
                    ]),
              ))),
        ]),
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
    rows = all.where((r) => (r['total'] as num) > (r['paid'] as num)).toList();
    if (mounted) setState(() {});
  }

  Future<void> _settle(Map<String, Object?> invoice) async {
    final choice = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  leading: const Icon(Icons.payments),
                  title: const Text('سداد نقدي'),
                  onTap: () => Navigator.pop(ctx, 'cash')),
              ListTile(
                  leading: const Icon(Icons.assignment_return),
                  title: const Text('مرتجع بضاعة'),
                  onTap: () => Navigator.pop(ctx, 'return')),
            ])));
    if (choice == 'cash') {
      final c = TextEditingController();
      if (!mounted) return;
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                title: const Text('سداد نقدي'),
                content: TextField(
                    controller: c,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'مبلغ السداد')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('تسجيل'))
                ],
              ));
      if (ok == true) {
        final value = double.tryParse(c.text) ?? 0;
        final updated = (invoice['paid'] as num).toDouble() + value;
        if (value > 0 && updated <= (invoice['total'] as num))
          await AppDatabase.instance
              .update(invoiceTable, invoice['id'] as int, {'paid': updated});
      }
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
      final qty = TextEditingController(text: '1');
      if (!mounted) return;
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                title: Text('مرتجع: ${item['name']}'),
                content: TextField(
                    controller: qty,
                    keyboardType: TextInputType.number,
                    decoration:
                        InputDecoration(labelText: 'الكمية (حد أقصى $maxQty)')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('تأكيد'))
                ],
              ));
      if (ok == true) {
        final q = double.tryParse(qty.text) ?? 0;
        if (q <= 0 || q > maxQty) return;
        final credit = q * (line['price'] as num).toDouble();
        await database.transaction((txn) async {
          final direction = widget.customer ? 1 : -1;
          await txn.rawUpdate('UPDATE items SET stock=stock+? WHERE id=?', [
            q * (line['unit_factor'] as num).toDouble() * direction,
            line['item_id']
          ]);
          final adjusted = ((invoice['paid'] as num).toDouble() + credit)
              .clamp(0, (invoice['total'] as num).toDouble());
          await txn.update(invoiceTable, {'paid': adjusted},
              where: 'id=?', whereArgs: [invoice['id']]);
        });
      }
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Text(widget.customer ? 'آجل العملاء' : 'آجل التجار',
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: ink)),
          ...rows.map((r) {
            final remaining = (r['total'] as num) - (r['paid'] as num);
            return Card(
                child: ListTile(
              title: Text('${r['party'] ?? 'بدون اسم'}'),
              subtitle: Text(
                  '${r['date']} • المتبقي ${remaining.toStringAsFixed(2)}'),
              trailing: IconButton(
                  tooltip: 'تسوية',
                  icon: const Icon(Icons.handshake_outlined, color: emerald),
                  onPressed: () => _settle(r)),
            ));
          }),
        ]),
      );
}

import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../widgets/shared.dart';

/// A focused single/multi-line invoice composer. Stock is stored and moved in pieces.
class InvoiceEntryScreen extends StatefulWidget {
  final bool sale;
  const InvoiceEntryScreen({super.key, required this.sale});
  @override
  State<InvoiceEntryScreen> createState() => _InvoiceEntryScreenState();
}

class _InvoiceEntryScreenState extends State<InvoiceEntryScreen> {
  List<Map<String, Object?>> items = [], parties = [], units = [];
  int? itemId;
  String? party;
  int? unitId;
  String kind = 'نقدي';
  final qty = TextEditingController(text: '1'),
      price = TextEditingController(text: '0'),
      paid = TextEditingController(text: '0');
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = AppDatabase.instance;
    items = await d.rows('items');
    parties = await d.rows(widget.sale ? 'customers' : 'suppliers');
    units = await d.rows('units', orderBy: 'pieces ASC');
    if (units.isEmpty)
      units = [
        {'id': 0, 'name': 'حبة', 'pieces': 1}
      ];
    if (mounted) setState(() => loading = false);
  }

  double get _factor => (units.firstWhere((u) => u['id'] == unitId,
          orElse: () => units.first)['pieces'] as num)
      .toDouble();
  double get _total =>
      (double.tryParse(qty.text) ?? 0) * (double.tryParse(price.text) ?? 0);
  Future<void> _save() async {
    if (itemId == null || items.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('أضف صنفاً أولاً')));
      return;
    }
    final q = double.tryParse(qty.text) ?? 0,
        p = double.tryParse(price.text) ?? 0;
    if (q <= 0 || p < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أدخل كمية وسعراً صحيحين')));
      return;
    }
    try {
      final id = await AppDatabase.instance.saveInvoice(
          sale: widget.sale,
          party: party,
          kind: kind,
          total: q * p,
          paid: double.tryParse(paid.text) ?? 0,
          lines: [
            {'item_id': itemId!, 'qty': q, 'unit_factor': _factor, 'price': p}
          ]);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text('تم حفظ الفاتورة رقم $id وتحديث المخزون بوحدة الحبة')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.sale ? 'فاتورة بيع جديدة' : 'فاتورة شراء جديدة',
          style: const TextStyle(
              fontSize: 20, fontWeight: FontWeight.bold, color: ink)),
      const SizedBox(height: 16),
      DropdownButtonFormField<String>(
          value: party,
          decoration: InputDecoration(
              labelText: widget.sale ? 'العميل' : 'التاجر / المورد',
              border: const OutlineInputBorder()),
          items: parties
              .map((p) => DropdownMenuItem(
                  value: '${p['name']}', child: Text('${p['name']}')))
              .toList(),
          onChanged: (v) => setState(() => party = v)),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
          value: itemId,
          decoration: const InputDecoration(
              labelText: 'الصنف', border: OutlineInputBorder()),
          items: items
              .map((i) => DropdownMenuItem(
                  value: i['id'] as int,
                  child: Text('${i['name']}  •  المتوفر ${i['stock'] ?? 0}')))
              .toList(),
          onChanged: (v) {
            setState(() => itemId = v);
            if (v != null) {
              final i = items.firstWhere((x) => x['id'] == v);
              price.text = '${widget.sale ? i['sell_price'] : i['buy_price']}';
            }
          }),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
          value: unitId,
          decoration: const InputDecoration(
              labelText: 'وحدة الكمية', border: OutlineInputBorder()),
          items: units
              .map((u) => DropdownMenuItem(
                  value: u['id'] as int,
                  child: Text('${u['name']}  =  ${u['pieces']} حبة')))
              .toList(),
          onChanged: (v) => setState(() => unitId = v)),
      const SizedBox(height: 12),
      TextField(
          controller: qty,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
              labelText: 'الكمية', border: OutlineInputBorder()),
          onChanged: (_) => setState(() {})),
      const SizedBox(height: 12),
      TextField(
          controller: price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: 'السعر لكل ${widget.sale ? 'وحدة بيع' : 'وحدة شراء'}',
              border: const OutlineInputBorder())),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
          value: kind,
          decoration: const InputDecoration(
              labelText: 'نوع الفاتورة', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'نقدي', child: Text('نقدي')),
            DropdownMenuItem(value: 'آجل', child: Text('آجل'))
          ],
          onChanged: (v) => setState(() => kind = v ?? 'نقدي')),
      const SizedBox(height: 12),
      TextField(
          controller: paid,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              labelText: 'المبلغ المدفوع الآن', border: OutlineInputBorder())),
      const SizedBox(height: 14),
      Card(
          child: ListTile(
              title: const Text('الإجمالي'),
              trailing: Text(_total.toStringAsFixed(2),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)))),
      FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: const Text('حفظ الفاتورة')),
      if (widget.sale)
        const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('تنبيه: لا يمكن البيع بكمية أكبر من الرصيد المتاح.',
                style: TextStyle(color: Colors.redAccent)))
    ]);
  }
}

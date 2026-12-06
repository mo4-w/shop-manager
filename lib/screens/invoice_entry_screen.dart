import 'package:flutter/material.dart';

import '../database/app_database.dart';
import '../widgets/shared.dart';

/// A focused invoice composer. Stock is stored and moved in base units (pieces).
class InvoiceEntryScreen extends StatefulWidget {
  final bool sale;
  const InvoiceEntryScreen({super.key, required this.sale});

  @override
  State<InvoiceEntryScreen> createState() => _InvoiceEntryScreenState();
}

class _InvoiceEntryScreenState extends State<InvoiceEntryScreen> {
  List<Map<String, Object?>> items = [];
  List<Map<String, Object?>> parties = [];
  List<Map<String, Object?>> units = [];
  int? itemId;
  String? party;
  int? unitId;
  String kind = 'نقدي';
  final qty = TextEditingController(text: '1');
  final price = TextEditingController(text: '0');
  final paid = TextEditingController(text: '0');
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    qty.dispose();
    price.dispose();
    paid.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final database = AppDatabase.instance;
    final loadedItems = await database.rows('items');
    final loadedParties =
        await database.rows(widget.sale ? 'customers' : 'suppliers');
    var loadedUnits = await database.rows('units', orderBy: 'pieces ASC');
    if (loadedUnits.isEmpty) {
      loadedUnits = [
        {'id': 0, 'name': 'حبة', 'pieces': 1}
      ];
    }
    if (mounted) {
      setState(() {
        items = loadedItems;
        parties = loadedParties;
        units = loadedUnits;
        loading = false;
      });
    }
  }

  double get _factor => (units.firstWhere((unit) => unit['id'] == unitId,
          orElse: () => units.first)['pieces'] as num)
      .toDouble();
  double get _quantity => double.tryParse(qty.text) ?? 0;
  double get _price => double.tryParse(price.text) ?? 0;
  double get _total => _quantity * _price;

  Future<void> _save() async {
    if (saving) return;
    if (itemId == null || items.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('أضف صنفاً أولاً')));
      return;
    }
    final quantity = _quantity;
    final unitPrice = _price;
    final paidNow = double.tryParse(paid.text) ?? 0;
    final total = quantity * unitPrice;
    if (quantity <= 0 || unitPrice < 0 || paidNow < 0 || paidNow > total) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تحقق من الكمية والسعر والمبلغ المدفوع')));
      return;
    }

    setState(() => saving = true);
    try {
      final invoiceId = await AppDatabase.instance.saveInvoice(
        sale: widget.sale,
        party: party,
        kind: kind,
        total: total,
        paid: paidNow,
        lines: [
          {
            'item_id': itemId!,
            'qty': quantity,
            'unit_factor': _factor,
            'price': unitPrice,
          }
        ],
      );
      if (!mounted) return;
      setState(() {
        itemId = null;
        party = null;
        unitId = null;
        kind = 'نقدي';
        qty.text = '1';
        price.text = '0';
        paid.text = '0';
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'تم حفظ الفاتورة رقم $invoiceId وتحديث المخزون؛ أُفرغت الحقول')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذر الحفظ: $error')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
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
              .map((value) => DropdownMenuItem(
                  value: '${value['name']}', child: Text('${value['name']}')))
              .toList(),
          onChanged: saving ? null : (value) => setState(() => party = value),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: itemId,
          decoration: const InputDecoration(
              labelText: 'الصنف', border: OutlineInputBorder()),
          items: items
              .map((item) => DropdownMenuItem(
                  value: item['id'] as int,
                  child: Text(
                      '${item['name']}  •  المتوفر ${item['stock'] ?? 0}')))
              .toList(),
          onChanged: saving
              ? null
              : (value) {
                  setState(() => itemId = value);
                  if (value != null) {
                    final item = items.firstWhere((row) => row['id'] == value);
                    price.text =
                        '${widget.sale ? item['sell_price'] : item['buy_price']}';
                  }
                },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: unitId,
          decoration: const InputDecoration(
              labelText: 'وحدة الكمية', border: OutlineInputBorder()),
          items: units
              .map((unit) => DropdownMenuItem(
                  value: unit['id'] as int,
                  child: Text('${unit['name']}  =  ${unit['pieces']} حبة')))
              .toList(),
          onChanged: saving ? null : (value) => setState(() => unitId = value),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: qty,
          enabled: !saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              labelText: 'الكمية', border: OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: price,
          enabled: !saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: 'السعر لكل ${widget.sale ? 'وحدة بيع' : 'وحدة شراء'}',
              border: const OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: kind,
          decoration: const InputDecoration(
              labelText: 'نوع الفاتورة', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'نقدي', child: Text('نقدي')),
            DropdownMenuItem(value: 'آجل', child: Text('آجل')),
          ],
          onChanged:
              saving ? null : (value) => setState(() => kind = value ?? 'نقدي'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: paid,
          enabled: !saving,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
              labelText: 'المبلغ المدفوع الآن', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            title: const Text('الإجمالي'),
            trailing: Text(_total.toStringAsFixed(2),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
        ),
        FilledButton.icon(
          onPressed: saving ? null : _save,
          icon: saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.save),
          label: Text(saving ? 'جارٍ الحفظ…' : 'حفظ الفاتورة'),
        ),
        if (widget.sale)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('تنبيه: لا يمكن البيع بكمية أكبر من الرصيد المتاح.',
                style: TextStyle(color: Colors.redAccent)),
          ),
      ],
    );
  }
}

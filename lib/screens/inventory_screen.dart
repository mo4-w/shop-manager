import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../widgets/shared.dart';

/// المخزون الرئيسي؛ الأرصدة الأساسية بوحدة الحبة.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  List<Map<String, Object?>> rows = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    rows = await AppDatabase.instance.rows('items', orderBy: 'name ASC');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const Padding(
              padding: EdgeInsets.all(8),
              child: Text('المخزون الرئيسي (الوحدة الأساسية: حبة)',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18, color: ink))),
          ...rows.map((r) {
            final low = ((r['stock'] as num?)?.toDouble() ?? 0) <=
                ((r['min_stock'] as num?)?.toDouble() ?? 0);
            return Card(
                child: ListTile(
              leading: Icon(low ? Icons.warning_amber : Icons.inventory_2,
                  color: low ? Colors.red : emerald),
              title: Text('${r['name']}'),
              subtitle: Text(
                  'تكلفة: ${r['buy_price']} • حد التنبيه: ${r['min_stock']}'),
              trailing: Text('${r['stock']} حبة',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: low ? Colors.red : ink)),
            ));
          }),
        ]),
      );
}

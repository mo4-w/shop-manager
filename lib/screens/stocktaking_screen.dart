import 'package:flutter/material.dart';
import '../database/app_database.dart';
import '../widgets/shared.dart';

/// إدخال الجرد الفعلي ومقارنته بالرصيد المسجل.
class StocktakingScreen extends StatefulWidget {
  const StocktakingScreen({super.key});
  @override
  State<StocktakingScreen> createState() => _StocktakingScreenState();
}

class _StocktakingScreenState extends State<StocktakingScreen> {
  List<Map<String, Object?>> items = [];
  final Map<int, TextEditingController> c = {};
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    items = await AppDatabase.instance.rows('items');
    for (final i in items) {
      c[i['id'] as int] = TextEditingController(text: '${i['stock']}');
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(12), children: [
        const Text('الجرد الفعلي — أدخل الرصيد الموجود بوحدة الحبة',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: ink)),
        ...items.map((i) {
          final id = i['id'] as int;
          final actual = double.tryParse(c[id]?.text ?? '') ?? 0;
          final recorded = (i['stock'] as num).toDouble();
          final diff = actual - recorded;
          return Card(
              child: ListTile(
                  title: Text('${i['name']}'),
                  subtitle: Text(
                      'المسجل ${recorded.toStringAsFixed(2)} | الفارق ${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(2)}'),
                  trailing: SizedBox(
                      width: 100,
                      child: TextField(
                          controller: c[id],
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration:
                              const InputDecoration(labelText: 'الفعلي')))));
        }),
        FilledButton(
            onPressed: () async {
              for (final i in items) {
                await AppDatabase.instance.update('items', i['id'] as int,
                    {'stock': double.tryParse(c[i['id']]!.text) ?? 0});
              }
              if (context.mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم اعتماد كميات الجرد')));
              _load();
            },
            child: const Text('اعتماد الجرد'))
      ]);
}

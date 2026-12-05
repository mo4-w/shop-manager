import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/app_database.dart';
import '../widgets/shared.dart';

/// Date-filtered margin estimate from invoice lines and recorded expenses.
class ProfitsScreen extends StatefulWidget {
  const ProfitsScreen({super.key});
  @override
  State<ProfitsScreen> createState() => _ProfitsScreenState();
}

class _ProfitsScreenState extends State<ProfitsScreen> {
  DateTimeRange? range;
  double sales = 0, costOfSold = 0, expenses = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<double> _sum(String query, List<Object?> args) async {
    final db = await AppDatabase.instance.db;
    final rows = await db.rawQuery(query, args);
    return ((rows.first.values.first as num?) ?? 0).toDouble();
  }

  Future<void> _load() async {
    final from =
        range == null ? null : DateFormat('yyyy-MM-dd').format(range!.start);
    final to =
        range == null ? null : DateFormat('yyyy-MM-dd').format(range!.end);
    final filter =
        from == null ? '' : ' WHERE substr(date,1,10) BETWEEN ? AND ?';
    final args = from == null ? <Object?>[] : <Object?>[from, to];
    final nextSales = await _sum(
        'SELECT COALESCE(SUM(total),0) FROM sale_invoices$filter', args);
    final nextExpenses =
        await _sum('SELECT COALESCE(SUM(amount),0) FROM expenses$filter', args);
    final lineFilter =
        from == null ? '' : ' AND substr(si.date,1,10) BETWEEN ? AND ?';
    final cogs = await _sum(
        '''SELECT COALESCE(SUM(sl.qty*sl.unit_factor*COALESCE(
      (SELECT SUM(pl.price*pl.qty)/NULLIF(SUM(pl.qty*pl.unit_factor),0) FROM purchase_lines pl WHERE pl.item_id=sl.item_id), i.buy_price)),0)
      FROM sale_lines sl JOIN sale_invoices si ON si.id=sl.invoice_id JOIN items i ON i.id=sl.item_id WHERE 1=1$lineFilter''',
        args);
    if (mounted)
      setState(() {
        sales = nextSales;
        expenses = nextExpenses;
        costOfSold = cogs;
      });
  }

  Future<void> _chooseRange() async {
    final selected = await showDateRangePicker(
        context: context, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (selected != null) {
      setState(() => range = selected);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(16), children: [
        const Text('حساب الأرباح',
            style: TextStyle(
                fontSize: 20, fontWeight: FontWeight.bold, color: ink)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            onPressed: _chooseRange,
            icon: const Icon(Icons.date_range),
            label: Text(range == null
                ? 'كل الفترات • اختر فترة'
                : '${DateFormat.yMd('ar').format(range!.start)} — ${DateFormat.yMd('ar').format(range!.end)}')),
        SummaryCard(
            title: 'إجمالي المبيعات',
            value: sales.toStringAsFixed(2),
            icon: Icons.trending_up,
            color: emerald),
        SummaryCard(
            title: 'تكلفة البضاعة المباعة (تقديرية)',
            value: costOfSold.toStringAsFixed(2),
            icon: Icons.inventory_2_outlined),
        SummaryCard(
            title: 'إجمالي المصروفات',
            value: expenses.toStringAsFixed(2),
            icon: Icons.money_off,
            color: Colors.redAccent),
        SummaryCard(
            title: 'صافي الربح التقديري',
            value: (sales - costOfSold - expenses).toStringAsFixed(2),
            icon: Icons.calculate),
        const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
                'التكلفة التقديرية تعتمد على متوسط تكلفة الشراء المسجلة لكل صنف.',
                style: TextStyle(color: Colors.black54))),
      ]);
}

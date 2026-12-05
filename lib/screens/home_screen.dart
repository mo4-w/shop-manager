import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database/app_database.dart';
import '../widgets/shared.dart';

/// Home overview: live totals are calculated from the local SQLite database.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, double> totals = {};
  bool busy = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await AppDatabase.instance.totals();
    if (mounted)
      setState(() {
        totals = v;
        busy = false;
      });
  }

  String money(String k) => busy
      ? '…'
      : '${NumberFormat('#,##0.##', 'ar').format(totals[k] ?? 0)} د.ع';
  @override
  Widget build(BuildContext context) => RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('أهلاً بك في إدارة متجرك',
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 22, color: ink)),
        const SizedBox(height: 6),
        const Text('ملخص أعمالك — محفوظ محلياً على جهازك',
            style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 16),
        SummaryCard(
            title: 'قيمة المخزون الرئيسي',
            value: money('stock'),
            icon: Icons.inventory_2_outlined),
        SummaryCard(
            title: 'قيمة مخزون الادخار',
            value: money('savings'),
            icon: Icons.savings_outlined,
            color: emerald),
        SummaryCard(
            title: 'ديون العملاء لي',
            value: money('customerDebt'),
            icon: Icons.call_received,
            color: emerald),
        SummaryCard(
            title: 'ديون الموردين عليّ',
            value: money('supplierDebt'),
            icon: Icons.call_made,
            color: Colors.redAccent),
        SummaryCard(
            title: 'صافي رأس المال التقديري',
            value: money('capital'),
            icon: Icons.account_balance_wallet_outlined,
            color: ink),
        const SizedBox(height: 8),
        const Card(
            child: Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                    'ابدأ من القائمة الجانبية لإضافة الأصناف والعملاء والموردين، ثم سجّل فواتيرك.')))
      ]));
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../database/app_database.dart';
import '../widgets/shared.dart';
import '../widgets/store_identity.dart';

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
    final values = await AppDatabase.instance.totals();
    if (mounted) {
      setState(() {
        totals = values;
        busy = false;
      });
    }
  }

  String money(String key) => busy
      ? '…'
      : '${NumberFormat('#,##0.##', 'ar').format(totals[key] ?? 0)} د.ع';

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: StoreIdentityHeader(),
              ),
            ),
            const SizedBox(height: 8),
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
                    'ابدأ من القائمة الجانبية لإضافة الأصناف والعملاء والموردين، ثم سجّل فواتيرك.'),
              ),
            ),
            const DeveloperFooter(),
          ],
        ),
      );
}

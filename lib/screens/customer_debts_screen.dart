import 'package:flutter/material.dart';
import 'ledger_screens.dart';

/// أرصدة العملاء مع تسجيل التحصيل أو مرتجع المبيعات.
class CustomerDebtsScreen extends StatelessWidget {
  const CustomerDebtsScreen({super.key});
  @override
  Widget build(BuildContext context) => const DebtLedger(customer: true);
}

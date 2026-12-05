import 'package:flutter/material.dart';
import 'ledger_screens.dart';

/// أرصدة الموردين مع تسجيل السداد أو مرتجع البضاعة.
class SupplierDebtsScreen extends StatelessWidget {
  const SupplierDebtsScreen({super.key});
  @override
  Widget build(BuildContext context) => const DebtLedger(customer: false);
}
